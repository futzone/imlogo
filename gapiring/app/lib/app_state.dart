import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'server/local_server.dart';
import 'ui/i18n.dart';
import 'ui/theme.dart';
import 'package:gapiring_core/native.dart';

class StorageInfo {
  final int audio, partial, app;
  final Map<String, int> models;
  StorageInfo({required this.audio, required this.partial, required this.app, required this.models});
  int get modelsTotal => models.values.fold(0, (a, b) => a + b);
}

class HistoryItem {
  final String path;
  final String text;
  final double seconds;
  final DateTime at;
  final String voice, role, manner, model;
  HistoryItem(this.path, this.text, this.seconds, this.at, this.voice, this.role, this.manner, this.model);

  Map<String, dynamic> toJson() => {
        'path': path,
        'text': text,
        'seconds': seconds,
        'at': at.toIso8601String(),
        'voice': voice,
        'role': role,
        'manner': manner,
        'model': model,
      };
  factory HistoryItem.fromJson(Map<String, dynamic> j) => HistoryItem(
        j['path'] as String,
        j['text'] as String,
        (j['seconds'] as num).toDouble(),
        DateTime.parse(j['at'] as String),
        j['voice'] as String? ?? 'f1',
        j['role'] as String? ?? 'assistant',
        j['manner'] as String? ?? 'neutral',
        j['model'] as String? ?? '',
      );
}

class DownloadState {
  DownloadProgress? progress;
  String? error;
  Completer<void>? cancel;
  bool get active => cancel != null && !cancel!.isCompleted && error == null;
}

class AppState extends ChangeNotifier implements TtsBackend {
  late final SharedPreferences prefs;
  late final String dataDir;
  late final String outputDir;
  late final ModelStore store;
  DeviceSpec? device;
  Recommendation? rec;

  String? activeModelId;
  TtsWorker? _worker;
  bool loadingModel = false;
  String? modelError;

  final Map<String, DownloadState> downloads = {};
  final List<HistoryItem> history = [];

  late final LocalServer server = LocalServer(this);
  int serverPort = 8765;
  String? serverError;
  final List<String> serverLog = [];

  final AudioPlayer player = AudioPlayer();

  /// File loaded in the player (playing or paused); null when stopped.
  String? playingPath;
  bool paused = false;

  /// Playback position (own notifier: only the waveform of the playing file rebuilds).
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);
  DateTime positionAt = DateTime.now();
  final ValueNotifier<Duration> duration = ValueNotifier(Duration.zero);
  final Map<String, Future<List<double>>> _peaks = {};
  bool generating = false;
  final List<double> liveLevels = [];
  int? lastFirstMs;
  double? lastRtf;

  Future<void> init() async {
    prefs = await SharedPreferences.getInstance();
    G.dark = prefs.getString('theme') != 'light';
    await I18n.load();
    I18n.setCyrillic(prefs.getString('script') == 'kirill');
    final support = await getApplicationSupportDirectory();
    dataDir = support.path;
    store = ModelStore('$dataDir/models');
    Directory? docs;
    try {
      docs = await getApplicationDocumentsDirectory();
    } catch (_) {}
    outputDir = '${(Platform.isAndroid || docs == null) ? dataDir : docs.path}/Gapiring';
    await Directory(outputDir).create(recursive: true);
    _loadHistory();
    player.onPlayerComplete.listen((_) {
      playingPath = null;
      paused = false;
      position.value = Duration.zero;
      notifyListeners();
    });
    player.onPositionChanged.listen((p) {
      position.value = p;
      positionAt = DateTime.now();
    });
    player.onDurationChanged.listen((d) => duration.value = d);
    serverPort = prefs.getInt('serverPort') ?? 8765;
    server.log.listen((l) {
      serverLog.insert(0, '${_hhmm(DateTime.now())}  $l');
      if (serverLog.length > 100) serverLog.removeLast();
      notifyListeners();
    });
    activeModelId = prefs.getString('activeModel');
    if (activeModelId != null && !store.isInstalled(variantById(activeModelId!))) activeModelId = null;
    activeModelId ??= store.installed().firstOrNull?.id;
    unawaited(_detect());
    if (activeModelId != null) unawaited(loadModel(activeModelId!));
    if (!Platform.isAndroid && (prefs.getBool('serverEnabled') ?? true)) unawaited(startServer());
  }

  static String _hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';

  Future<void> _detect() async {
    device = await detectDevice(dataDir);
    rec = recommend(device!);
    notifyListeners();
  }

  // ---------- settings ----------
  bool get cyrillicUi => I18n.cyrillic;
  set cyrillicUi(bool v) {
    I18n.setCyrillic(v);
    prefs.setString('script', v ? 'kirill' : 'lotin');
    notifyListeners();
  }

  bool get darkTheme => G.dark;
  set darkTheme(bool v) {
    G.dark = v;
    prefs.setString('theme', v ? 'dark' : 'light');
    notifyListeners();
  }

  bool get onboarded => prefs.getBool('onboarded') ?? false;
  set onboarded(bool v) {
    prefs.setBool('onboarded', v);
    notifyListeners();
  }

  ModelVariant? get activeModel => activeModelId == null ? null : variantById(activeModelId!);

  // ---------- models ----------
  Future<void> download(ModelVariant v) async {
    final st = downloads[v.id] = DownloadState()..cancel = Completer<void>();
    notifyListeners();
    try {
      await for (final p in store.download(v, cancel: st.cancel)) {
        st.progress = p;
        notifyListeners();
      }
      st.cancel = null;
      downloads.remove(v.id);
      notifyListeners();
      if (activeModelId == null || _worker == null) await loadModel(v.id);
    } catch (e) {
      st.error = e.toString();
      st.cancel = null;
      notifyListeners();
    }
  }

  void cancelDownload(ModelVariant v) {
    downloads[v.id]?.cancel?.complete();
    downloads.remove(v.id);
    notifyListeners();
  }

  Future<void> deleteModel(ModelVariant v) async {
    if (activeModelId == v.id) {
      await _worker?.dispose();
      _worker = null;
      activeModelId = null;
    }
    await store.remove(v);
    final next = store.installed().firstOrNull;
    if (next != null) await loadModel(next.id);
    notifyListeners();
  }

  Future<void> loadModel(String id) async {
    final v = variantById(id);
    loadingModel = true;
    modelError = null;
    notifyListeners();
    try {
      await _worker?.dispose();
      _worker = null;
      final threads = (Platform.numberOfProcessors ~/ 2).clamp(1, 4);
      _worker = await TtsWorker.start(store.dirOf(v), suffix: v.suffix, threads: threads);
      activeModelId = id;
      await prefs.setString('activeModel', id);
    } catch (e) {
      modelError = e.toString();
    }
    loadingModel = false;
    notifyListeners();
  }

  // ---------- synthesis ----------
  @override
  bool get ready => _worker != null && !loadingModel;
  @override
  String get modelTitle => activeModel?.title ?? 'yo\'q';
  @override
  List<String> get voices => _worker?.voices ?? const ['f1', 'm1'];

  StreamSubscription<TtsEvent>? _current;

  /// Generates speech; [onLevel] receives per-chunk loudness for the live waveform.
  Future<SynthResult> generate(String text, SpeakOptions o, {bool fromUi = false}) async {
    final w = _worker;
    if (w == null) throw StateError('Model yuklanmagan');
    final chunks = <Float32List>[];
    final done = Completer<SynthResult>();
    if (fromUi) {
      generating = true;
      liveLevels.clear();
      notifyListeners();
    }
    final sw = Stopwatch()..start();
    final sub = w.speak(text, o).listen((e) async {
      switch (e) {
        case TtsChunk(:final audio):
          chunks.add(audio);
          if (fromUi) {
            for (var i = 0; i < audio.length; i += 1920) {
              var peak = 0.0;
              for (var j = i; j < i + 1920 && j < audio.length; j++) {
                final a = audio[j].abs();
                if (a > peak) peak = a;
              }
              liveLevels.add(peak);
            }
            notifyListeners();
          }
        case TtsDone(:final firstMs):
          final samples = chunks.fold<int>(0, (a, c) => a + c.length);
          final secs = samples / w.sampleRate;
          final ts = DateTime.now();
          final name = 'gapiring_${ts.millisecondsSinceEpoch}.wav';
          final path = '$outputDir/$name';
          final wav = encodeWav(chunks, w.sampleRate);
          await File(path).writeAsBytes(wav);
          if (fromUi) {
            lastFirstMs = firstMs;
            lastRtf = secs > 0 ? sw.elapsedMilliseconds / 1000 / secs : null;
          }
          final item = HistoryItem(path, text, secs, ts, o.voice, o.role, o.manner ?? 'neutral', modelTitle);
          history.insert(0, item);
          _saveHistory();
          done.complete(SynthResult(path, secs, wav));
        case TtsError(:final message):
          done.completeError(StateError(message));
      }
    });
    if (fromUi) _current = sub;
    try {
      return await done.future;
    } finally {
      if (fromUi) {
        generating = false;
        _current = null;
        notifyListeners();
      }
    }
  }

  void stopGeneration() {
    _current?.cancel();
    _current = null;
    generating = false;
    notifyListeners();
  }

  @override
  Future<SynthResult> synthesize(String text, Map<String, dynamic> style) => generate(
      text,
      SpeakOptions(
        voice: style['voice'] as String? ?? 'f1',
        role: style['role'] as String? ?? 'assistant',
        manner: style['manner'] as String?,
        pace: style['pace'] as String?,
        serious: style['serious'] as bool? ?? false,
        hesitant: style['hesitant'] as bool? ?? false,
      ));

  @override
  Future<void> play(SynthResult r) async {
    await playFile(r.path);
    final c = Completer<void>();
    late StreamSubscription s;
    s = player.onPlayerComplete.listen((_) {
      s.cancel();
      if (!c.isCompleted) c.complete();
    });
    await c.future.timeout(Duration(milliseconds: (r.seconds * 1000).round() + 3000), onTimeout: () {});
  }

  Future<void> playFile(String path, {Duration from = Duration.zero}) async {
    await player.stop();
    playingPath = path;
    paused = false;
    position.value = from;
    positionAt = DateTime.now();
    notifyListeners();
    await player.play(DeviceFileSource(path), position: from > Duration.zero ? from : null);
  }

  /// Play/pause toggle used by the waveform players.
  Future<void> togglePlay(String path) async {
    if (playingPath != path) return playFile(path);
    if (paused) {
      paused = false;
      positionAt = DateTime.now();
      notifyListeners();
      await player.resume();
    } else {
      paused = true;
      notifyListeners();
      await player.pause();
    }
  }

  /// Seek inside [path] (starts it if another file or nothing is loaded).
  Future<void> seekTo(String path, Duration to) async {
    if (playingPath != path) return playFile(path, from: to);
    position.value = to;
    positionAt = DateTime.now();
    await player.seek(to);
  }

  Future<void> stopPlayback() async {
    await player.stop();
    playingPath = null;
    paused = false;
    position.value = Duration.zero;
    notifyListeners();
  }

  /// Normalised peak levels (0..1) of a 16-bit mono WAV, [bins] values; cached per file.
  Future<List<double>> peaksOf(String path, {int bins = 160}) => _peaks.putIfAbsent('$path#$bins', () async {
        try {
          final bytes = await File(path).readAsBytes();
          final data = ByteData.sublistView(bytes, 44);
          final n = data.lengthInBytes ~/ 2;
          if (n == 0) return List.filled(bins, 0.0);
          final out = List<double>.filled(bins, 0);
          for (var b = 0; b < bins; b++) {
            final start = b * n ~/ bins, end = (b + 1) * n ~/ bins;
            var sum = 0.0;
            for (var i = start; i < end; i++) {
              final v = data.getInt16(i * 2, Endian.little) / 32768.0;
              sum += v * v;
            }
            out[b] = end > start ? sqrt(sum / (end - start)) : 0;
          }
          final mx = out.fold<double>(0, max);
          return mx == 0 ? out : [for (final v in out) v / mx];
        } catch (_) {
          return List.filled(bins, 0.0);
        }
      });

  // ---------- history ----------
  File get _historyFile => File('$dataDir/history.json');
  void _loadHistory() {
    try {
      final list = jsonDecode(_historyFile.readAsStringSync()) as List;
      history.addAll(list.map((j) => HistoryItem.fromJson((j as Map).cast())).where((h) => File(h.path).existsSync()));
    } catch (_) {}
  }

  void _saveHistory() {
    if (history.length > 300) history.removeRange(300, history.length);
    _historyFile.writeAsStringSync(jsonEncode(history.map((h) => h.toJson()).toList()));
  }

  Future<void> deleteHistory(HistoryItem h) async {
    if (playingPath == h.path) await stopPlayback();
    history.remove(h);
    try {
      await File(h.path).delete();
    } catch (_) {}
    _saveHistory();
    notifyListeners();
  }

  Future<void> clearHistory() async {
    await stopPlayback();
    for (final h in List.of(history)) {
      try {
        await File(h.path).delete();
      } catch (_) {}
    }
    history.clear();
    _peaks.clear();
    _saveHistory();
    notifyListeners();
  }

  // ---------- storage ----------
  static Future<int> _dirSize(String path, {bool Function(String)? where}) async {
    final d = Directory(path);
    if (!d.existsSync()) return 0;
    var total = 0;
    await for (final e in d.list(recursive: true, followLinks: false)) {
      if (e is File && (where == null || where(e.path))) total += await e.length();
    }
    return total;
  }

  Future<StorageInfo> storage() async {
    final models = <String, int>{};
    for (final v in store.installed()) {
      models[v.id] = await _dirSize(store.dirOf(v));
    }
    return StorageInfo(
      audio: await _dirSize(outputDir, where: (p) => p.endsWith('.wav')),
      partial: await _dirSize(store.root, where: (p) => p.endsWith('.part')),
      models: models,
      app: await _dirSize(dataDir, where: (p) => !p.contains('/models/') && !p.contains('\\models\\')),
    );
  }

  /// Deletes unfinished downloads (*.part) and models that are installed but not active.
  Future<void> clearCache({bool partial = true, bool unusedModels = false}) async {
    if (partial) {
      final root = Directory(store.root);
      if (root.existsSync()) {
        await for (final e in root.list(recursive: true)) {
          if (e is File && e.path.endsWith('.part')) await e.delete();
        }
      }
    }
    if (unusedModels) {
      for (final v in store.installed()) {
        if (v.id != activeModelId) await store.remove(v);
      }
    }
    _peaks.clear();
    notifyListeners();
  }

  // ---------- server ----------
  Future<void> startServer() async {
    serverError = null;
    try {
      await server.start(serverPort);
      await prefs.setBool('serverEnabled', true);
    } catch (e) {
      serverError = 'Port $serverPort band: boshqa port tanlang';
    }
    notifyListeners();
  }

  Future<void> stopServer() async {
    await server.stop();
    await prefs.setBool('serverEnabled', false);
    notifyListeners();
  }

  Future<void> setPort(int p) async {
    serverPort = p;
    await prefs.setInt('serverPort', p);
    if (server.running) await startServer();
    notifyListeners();
  }
}
