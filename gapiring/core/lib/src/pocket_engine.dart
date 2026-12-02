// Gapiring v2 inference loop (port of PocketONNX.stream / speak in runtime/pocket_onnx.py).
// Synchronous: run it inside a background isolate (see tts_worker.dart).
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'normalizer.dart';
import 'ort_raw.dart';
import 'pocket_text.dart';
import 'speak_options.dart';

export 'speak_options.dart';


class _Manifest {
  final String input, output, dtype, fill;
  final List<int> shape;
  _Manifest(Map<String, dynamic> m)
      : input = m['input_name'] as String,
        output = m['output_name'] as String,
        dtype = m['dtype'] as String,
        fill = m['fill'] as String,
        shape = (m['shape'] as List).cast<int>();
}

class PocketEngine {
  final String dir;
  final Map<String, dynamic> meta;
  final Session textCond, main, flow, dec;
  final UnigramTokenizer tok;
  final List<_Manifest> _lmManifest, _mimiManifest;
  final Map<String, Float32List> _voiceEmb = {};
  final Map<String, List<Tensor>> _voiceState = {};
  final int ldim, dim, sampleRate;

  PocketEngine._(this.dir, this.meta, this.textCond, this.main, this.flow, this.dec, this.tok)
      : _lmManifest = [for (final m in meta['flow_lm_state_manifest'] as List) _Manifest(m as Map<String, dynamic>)],
        _mimiManifest = [for (final m in meta['mimi_state_manifest'] as List) _Manifest(m as Map<String, dynamic>)],
        ldim = meta['latent_dim'] as int,
        dim = meta['conditioning_dim'] as int,
        sampleRate = meta['sample_rate'] as int;

  List<String> get voices => (meta['voice_shapes'] as Map).keys.cast<String>().toList();

  /// [suffix]: "_int8" or "" (full precision); falls back like the Python runtime.
  static PocketEngine load(String dir, {String suffix = '_int8', int threads = 2}) {
    final meta = jsonDecode(File('$dir/bundle.json').readAsStringSync()) as Map<String, dynamic>;
    Session open(String name) {
      for (final s in [suffix, '', '_int8']) {
        final p = '$dir/$name$s.onnx';
        if (File(p).existsSync()) return Session.open(p, threads: threads);
      }
      throw FileSystemException('$name*.onnx topilmadi', dir);
    }

    final tok = UnigramTokenizer.fromString(File('$dir/tokenizer.json').readAsStringSync());
    return PocketEngine._(dir, meta, open('text_conditioner'), open('flow_lm_main'), open('flow_lm_flow'),
        open('mimi_decoder'), tok);
  }

  List<Tensor> _init(List<_Manifest> manifest) => [
        for (final m in manifest)
          Tensor.zeros(
              switch (m.dtype) { 'int64' => ElemType.int64, 'bool' => ElemType.bool_, _ => ElemType.float },
              m.shape,
              ones: m.fill == 'ones')
      ];

  /// Runs flow_lm_main; returns (conditioning, eos, newStates). Caller owns everything returned.
  (Tensor, double, List<Tensor>) _main(Tensor seq, Tensor textEmb, List<Tensor> states) {
    final feed = {'sequence': seq, 'text_embeddings': textEmb};
    for (var i = 0; i < _lmManifest.length; i++) {
      feed[_lmManifest[i].input] = states[i];
    }
    final out = main.run(feed);
    final eosT = out['eos_logit']!;
    final eos = eosT.asFloat32()[0].toDouble();
    eosT.release();
    return (out['conditioning']!, eos, [for (final m in _lmManifest) out[m.output]!]);
  }

  List<Tensor> _voice(String voice) {
    final cached = _voiceState[voice];
    if (cached != null) return cached;
    final shape = ((meta['voice_shapes'] as Map)[voice] as List?)?.cast<int>();
    if (shape == null) throw ArgumentError('Ovoz topilmadi: $voice');
    final emb = _voiceEmb[voice] ??= File('$dir/voices/$voice.bin').readAsBytesSync().buffer.asFloat32List();
    final embT = Tensor.float32(emb, shape);
    final empty = Tensor.create(ElemType.float, [1, 0, ldim]);
    final init = _init(_lmManifest);
    final (cond, _, st) = _main(empty, embT, init);
    cond.release();
    embT.release();
    empty.release();
    for (final t in init) {
      t.release();
    }
    return _voiceState[voice] = st;
  }

  String prepare(String text, bool normalize) =>
      normalize ? normalizeUzbek(text) : toLatin(text);

  /// A text of any length: yields 24 kHz float32 chunks, pieces separated by [SpeakOptions.pause] seconds.
  Iterable<Float32List> speak(String text, SpeakOptions o, {bool Function()? shouldStop}) sync* {
    final tags = tagsFor(o.role, o.manner, pace: o.pace, serious: o.serious, hesitant: o.hesitant);
    final lim = pieceLimits[o.role] ?? const [150, 240];
    final pieces = splitText(prepare(text, o.normalize), lim[0], lim[1]);
    final gap = Float32List((o.pause * sampleRate).round());
    for (var i = 0; i < pieces.length; i++) {
      if (shouldStop?.call() ?? false) return;
      if (i > 0 && gap.isNotEmpty) yield gap;
      yield* stream(pieces[i], tags, o.voice, seed: o.seed + i, shouldStop: shouldStop);
    }
  }

  Iterable<Float32List> stream(String text, String tags, String voice,
      {int seed = 0, int chunkFrames = 3, bool Function()? shouldStop}) sync* {
    final rng = Random(seed);
    final std = sqrt((meta['temperature'] as num).toDouble());
    var t = pocketText(text, tags);
    if (!'.!?…'.contains(t[t.length - 1])) t += '.';
    final ids = tok.encode(t);

    final idsT = Tensor.int64(ids, [1, ids.length]);
    final embOut = textCond.run({'token_ids': idsT});
    idsT.release();
    final emb = embOut.values.first;
    final empty = Tensor.create(ElemType.float, [1, 0, ldim]);
    var (c0, _, st) = _main(empty, emb, _voice(voice));
    c0.release();
    emb.release();
    empty.release();

    final maxGen = ((ids.length / (meta['tokens_per_second_estimate'] as num) +
                (meta['gen_seconds_padding'] as num)) *
            (meta['frame_rate'] as num))
        .floor();
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    final after = (words <= 4 ? 3 : 1) + 2;
    var dstate = _init(_mimiManifest);
    var seq = Tensor.float32(Float32List(ldim)..fillRange(0, ldim, double.nan), [1, 1, ldim]);
    final emptyTxt = Tensor.create(ElemType.float, [1, 0, dim]);
    final s0 = Tensor.float32(Float32List.fromList([0]), [1, 1]);
    final s1 = Tensor.float32(Float32List.fromList([1]), [1, 1]);
    final pending = <Float32List>[];
    int? eosStep;
    var first = true;
    final fade = meta['fade_in_samples'] as int;
    final eosThr = (meta['eos_threshold'] as num).toDouble();
    final minFrames = meta['min_frames_before_eos'] as int;

    Float32List decode() {
      final data = Float32List(pending.length * ldim);
      for (var i = 0; i < pending.length; i++) {
        data.setAll(i * ldim, pending[i]);
      }
      final lat = Tensor.float32(data, [1, pending.length, ldim]);
      final feed = {'latent': lat};
      for (var i = 0; i < _mimiManifest.length; i++) {
        feed[_mimiManifest[i].input] = dstate[i];
      }
      final out = dec.run(feed);
      lat.release();
      for (final d in dstate) {
        d.release();
      }
      dstate = [for (final m in _mimiManifest) out[m.output]!];
      final a = out['audio']!;
      final audio = a.copyFloat32();
      a.release();
      pending.clear();
      return audio;
    }

    final voiceSt = _voiceState[voice]!;
    try {
      for (var step = 0; step < maxGen; step++) {
        if (shouldStop?.call() ?? false) break;
        final (cond, eos, ns) = _main(seq, emptyTxt, st);
        if (!identical(st, voiceSt)) {
          for (final x in st) {
            x.release();
          }
        }
        st = ns;
        if (eos > eosThr && eosStep == null && step >= minFrames) eosStep = step;
        if (eosStep != null && step >= eosStep + after) {
          cond.release();
          break;
        }
        final noise = Float32List(ldim);
        for (var i = 0; i < ldim; i += 2) {
          final u = max(rng.nextDouble(), 1e-12), v = rng.nextDouble();
          final r = sqrt(-2 * log(u)) * std;
          noise[i] = r * cos(2 * pi * v);
          if (i + 1 < ldim) noise[i + 1] = r * sin(2 * pi * v);
        }
        final x = Tensor.float32(noise, [1, ldim]);
        final fo = flow.run({'c': cond, 's': s0, 't': s1, 'x': x});
        x.release();
        cond.release();
        final f = fo.values.first;
        final fd = f.asFloat32();
        final latent = Float32List(ldim);
        for (var i = 0; i < ldim; i++) {
          latent[i] = noise[i] + fd[i];
        }
        f.release();
        seq.release();
        seq = Tensor.float32(latent, [1, 1, ldim]);
        pending.add(latent);
        if (first || pending.length >= chunkFrames) {
          final audio = decode();
          if (first) {
            final n = min(fade, audio.length);
            for (var i = 0; i < n; i++) {
              audio[i] *= i / fade;
            }
            first = false;
          }
          yield audio;
        }
      }
      if (pending.isNotEmpty) yield decode();
    } finally {
      if (!identical(st, voiceSt)) {
        for (final x in st) {
          x.release();
        }
      }
      for (final d in dstate) {
        d.release();
      }
      seq.release();
      emptyTxt.release();
      s0.release();
      s1.release();
    }
  }

  Future<void> dispose() async {
    for (final st in _voiceState.values) {
      for (final t in st) {
        t.release();
      }
    }
    _voiceState.clear();
    for (final s in [textCond, main, flow, dec]) {
      await s.release();
    }
  }
}
