// Runs the PocketEngine in a long-lived background isolate so the UI never blocks.
import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'pocket_engine.dart';

sealed class TtsEvent {}

class TtsChunk extends TtsEvent {
  final Float32List audio;
  TtsChunk(this.audio);
}

class TtsDone extends TtsEvent {
  final int firstMs;
  final int totalMs;
  TtsDone(this.firstMs, this.totalMs);
}

class TtsError extends TtsEvent {
  final String message;
  TtsError(this.message);
}

class TtsWorker {
  final Isolate _isolate;
  final SendPort _send;
  final ReceivePort _recv;
  final Map<int, StreamController<TtsEvent>> _jobs = {};
  final Map<int, Completer<Object?>> _calls = {};
  int _next = 0;
  final int sampleRate;
  final List<String> voices;

  static Future<TtsWorker> start(String modelDir, {String suffix = '_int8', int threads = 2}) async {
    final recv = ReceivePort();
    final iso = await Isolate.spawn(_entry, [recv.sendPort, modelDir, suffix, threads]);
    final c = Completer<List<dynamic>>();
    late StreamSubscription sub;
    final broadcast = recv.asBroadcastStream();
    sub = broadcast.listen((m) {
      if (m is List && m.first == 'ready') {
        c.complete(m);
        sub.cancel();
      } else if (m is List && m.first == 'fatal') {
        c.completeError(StateError(m[1] as String));
        sub.cancel();
      }
    });
    final ready = await c.future;
    final w = TtsWorker._fromBroadcast(iso, ready[1] as SendPort, recv, broadcast, ready[2] as int,
        (ready[3] as List).cast<String>());
    return w;
  }

  TtsWorker._fromBroadcast(this._isolate, this._send, this._recv, Stream<dynamic> stream, this.sampleRate, this.voices) {
    stream.listen(_onMessage);
  }

  void _onMessage(dynamic m) {
    if (m is! List) return;
    final id = m[1] as int;
    switch (m[0]) {
      case 'chunk':
        _jobs[id]?.add(TtsChunk((m[2] as TransferableTypedData).materialize().asFloat32List()));
      case 'done':
        _jobs[id]?.add(TtsDone(m[2] as int, m[3] as int));
        _jobs.remove(id)?.close();
      case 'error':
        _jobs[id]?.add(TtsError(m[2] as String));
        _jobs.remove(id)?.close();
      case 'result':
        _calls.remove(id)?.complete(m[2]);
    }
  }

  /// Streams audio chunks; cancel the subscription to stop generation.
  Stream<TtsEvent> speak(String text, SpeakOptions o) {
    final id = _next++;
    late StreamController<TtsEvent> c;
    c = StreamController<TtsEvent>(onCancel: () {
      _send.send(['stop', id]);
      _jobs.remove(id);
    });
    _jobs[id] = c;
    _send.send(['speak', id, text, o.toJson()]);
    return c.stream;
  }

  Future<String> prepare(String text) async {
    final id = _next++;
    final c = Completer<Object?>();
    _calls[id] = c;
    _send.send(['prepare', id, text]);
    return (await c.future) as String;
  }

  Future<void> dispose() async {
    _send.send(['exit', -1]);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    _isolate.kill(priority: Isolate.beforeNextEvent);
    _recv.close();
  }
}

Future<void> _entry(List<dynamic> args) async {
  final out = args[0] as SendPort;
  final inbox = ReceivePort();
  PocketEngine engine;
  try {
    engine = PocketEngine.load(args[1] as String, suffix: args[2] as String, threads: args[3] as int);
  } catch (e) {
    out.send(['fatal', e.toString()]);
    return;
  }
  out.send(['ready', inbox.sendPort, engine.sampleRate, engine.voices]);

  final queue = <List<dynamic>>[];
  final stopped = <int>{};
  var busy = false;

  Future<void> pump() async {
    if (busy) return;
    busy = true;
    while (queue.isNotEmpty) {
      final job = queue.removeAt(0);
      final id = job[1] as int;
      if (stopped.contains(id)) continue;
      final sw = Stopwatch()..start();
      int? first;
      try {
        final it = engine.speak(job[2] as String, SpeakOptions.fromJson((job[3] as Map).cast<String, dynamic>()),
            shouldStop: () => stopped.contains(id)).iterator;
        while (it.moveNext()) {
          first ??= sw.elapsedMilliseconds;
          out.send(['chunk', id, TransferableTypedData.fromList([it.current])]);
          // let 'stop' messages arrive between chunks
          await Future<void>.delayed(Duration.zero);
          if (stopped.contains(id)) break;
        }
        out.send(['done', id, first ?? 0, sw.elapsedMilliseconds]);
      } catch (e) {
        out.send(['error', id, e.toString()]);
      }
      stopped.remove(id);
    }
    busy = false;
  }

  await for (final m in inbox) {
    final msg = m as List;
    switch (msg[0]) {
      case 'speak':
        queue.add(msg);
        unawaited(pump());
      case 'stop':
        stopped.add(msg[1] as int);
      case 'prepare':
        out.send(['result', msg[1], engine.prepare(msg[2] as String, true)]);
      case 'exit':
        await engine.dispose();
        inbox.close();
    }
  }
}
