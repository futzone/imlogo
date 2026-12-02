import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:gapiring_core/native.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';

import 'gapiring_service_base.dart';

export 'gapiring_service_base.dart';

/// Qurilmadagi Gapiring: modelni yuklab oliş, fon isolate'ida ovoz yaratiş.
class GapiringService extends GapiringServiceBase {
  GapiringService._();
  static final instance = GapiringService._();

  static const _box = 'gapiring';

  @override
  bool get supported => true;

  late ModelStore _store;
  late String _outDir;
  DeviceSpec? _device;
  Recommendation? _rec;
  TtsWorker? _worker;
  ModelVariant? _active;
  String? _error;
  bool _inited = false, _loading = false, _generating = false;
  String? _downloadingId;
  double? _progress;
  double _speed = 0;
  Completer<void>? _cancel;
  int _job = 0;
  final List<GapiringClip> _clips = [];

  @override
  bool get ready => _worker != null;
  @override
  String? get error => _error;
  @override
  Recommendation? get recommendation => _rec;
  @override
  List<ModelVariant> get installed => _inited ? _store.installed() : const [];
  @override
  ModelVariant? get active => _active;
  @override
  double? get downloadProgress => _progress;
  @override
  String? get downloadingId => _downloadingId;
  @override
  double get downloadSpeed => _speed;
  @override
  bool get loadingModel => _loading;
  @override
  bool get generating => _generating;
  @override
  List<GapiringClip> get clips => List.unmodifiable(_clips);

  @override
  Future<void> init() async {
    if (_inited) return;
    try {
      await _init();
    } catch (e) {
      _error = 'Gapiring işga tuşmadi: $e';
      notifyListeners();
    }
  }

  Future<void> _init() async {
    final support = await getApplicationSupportDirectory();
    _store = ModelStore('${support.path}/gapiring/models');
    _outDir = '${support.path}/gapiring/audio';
    await Directory(_outDir).create(recursive: true);
    _inited = true;
    try {
      _device = await detectDevice(support.path);
      _rec = recommend(_device!);
    } catch (_) {
      _rec = recommend(DeviceSpec(
          os: Platform.operatingSystem, arch: '', ramGb: 4, cores: Platform.numberOfProcessors, freeDiskGb: 10, cpu: ''));
    }
    notifyListeners();
    // Avval tanlangan (yoki birinçi o'rnatilgan) modelni işga tuşiramiz.
    final box = await Hive.openBox(_box);
    final saved = catalog.where((v) => v.id == box.get('model')).firstOrNull;
    final pick = (saved != null && _store.isInstalled(saved)) ? saved : installed.firstOrNull;
    if (pick != null) await use(pick);
  }

  @override
  Future<void> use(ModelVariant v) async {
    if (!_store.isInstalled(v)) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      await _worker?.dispose();
      _worker = null;
      final threads = (Platform.numberOfProcessors ~/ 2).clamp(1, 4);
      _worker = await TtsWorker.start(_store.dirOf(v), suffix: v.suffix, threads: threads);
      _active = v;
      (await Hive.openBox(_box)).put('model', v.id);
    } catch (e) {
      _error = 'Modelni işga tuşirib bölmadi: $e';
    }
    _loading = false;
    notifyListeners();
  }

  @override
  Future<void> download(ModelVariant v) async {
    if (_downloadingId != null) return;
    _downloadingId = v.id;
    _progress = 0;
    _error = null;
    _cancel = Completer<void>();
    notifyListeners();
    try {
      await for (final p in _store.download(v, cancel: _cancel)) {
        _progress = p.total == 0 ? 0 : p.received / p.total;
        _speed = p.bytesPerSec;
        notifyListeners();
      }
      _downloadingId = null;
      _progress = null;
      notifyListeners();
      await use(v);
    } catch (e) {
      _error = (_cancel?.isCompleted ?? false) ? null : 'Yuklab oliş töxtadi: $e';
      _downloadingId = null;
      _progress = null;
      notifyListeners();
    }
  }

  @override
  void cancelDownload() {
    if (!(_cancel?.isCompleted ?? true)) _cancel!.complete();
  }

  @override
  Future<void> remove(ModelVariant v) async {
    if (_active?.id == v.id) {
      await _worker?.dispose();
      _worker = null;
      _active = null;
    }
    await _store.remove(v);
    notifyListeners();
  }

  @override
  Future<GapiringClip?> speak(String text, SpeakOptions o) async {
    final w = _worker;
    if (w == null || text.trim().isEmpty) return null;
    final job = ++_job;
    _generating = true;
    _error = null;
    notifyListeners();
    final chunks = <Float32List>[];
    try {
      await for (final e in w.speak(text, o)) {
        if (job != _job) return null; // to'xtatildi
        switch (e) {
          case TtsChunk(:final audio):
            chunks.add(audio);
          case TtsError(:final message):
            throw StateError(message);
          default:
        }
      }
      if (job != _job || chunks.isEmpty) return null;
      final wav = encodeWav(chunks, w.sampleRate);
      final samples = chunks.fold<int>(0, (a, c) => a + c.length);
      final path = '$_outDir/gapiring_${DateTime.now().millisecondsSinceEpoch}.wav';
      await File(path).writeAsBytes(wav);
      final clip = GapiringClip(text: text, path: path, wav: wav, seconds: samples / w.sampleRate, at: DateTime.now());
      _clips.insert(0, clip);
      if (_clips.length > 20) {
        final old = _clips.removeLast();
        if (old.path != null) File(old.path!).delete().ignore();
      }
      return clip;
    } catch (e) {
      _error = '$e'.replaceFirst('Bad state: ', '');
      return null;
    } finally {
      if (job == _job) {
        _generating = false;
        notifyListeners();
      }
    }
  }

  @override
  void stop() {
    _job++;
    _generating = false;
    notifyListeners();
  }

  @override
  void removeClip(GapiringClip c) {
    _clips.remove(c);
    if (c.path != null) File(c.path!).delete().ignore();
    notifyListeners();
  }
}
