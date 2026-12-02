// Thin, zero-copy helpers over the ONNX Runtime C API exposed by onnxruntime_v2.
// The high-level package API converts tensors to Dart lists; the TTS loop feeds KV caches back every step,
// so we keep outputs as native OrtValues and only read the small tensors we need.
// ignore_for_file: implementation_imports
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:onnxruntime_v2/onnxruntime_v2.dart';
import 'package:onnxruntime_v2/src/bindings/onnxruntime_bindings_generated.dart' as bg;

typedef _CreateTensor = bg.OrtStatusPtr Function(ffi.Pointer<bg.OrtAllocator>, ffi.Pointer<ffi.Int64>, int, int,
    ffi.Pointer<ffi.Pointer<bg.OrtValue>>);
typedef _MutableData = bg.OrtStatusPtr Function(ffi.Pointer<bg.OrtValue>, ffi.Pointer<ffi.Pointer<ffi.Void>>);

class ElemType {
  static const float = 1;
  static const bool_ = 9;
  static const int64 = 7;
}

bool _envReady = false;

void ensureOrtEnv() {
  if (_envReady) return;
  OrtEnv.instance.init(level: OrtLoggingLevel.error, logId: 'gapiring');
  _envReady = true;
}

ffi.Pointer<bg.OrtApi> get _api => OrtEnv.instance.ortApiPtr;

/// A tensor owned by ORT's default allocator; [release] frees it.
class Tensor {
  final ffi.Pointer<bg.OrtValue> ptr;
  final List<int> shape;
  final int type;
  Tensor._(this.ptr, this.shape, this.type);

  static Tensor create(int type, List<int> shape) {
    final dims = calloc<ffi.Int64>(shape.isEmpty ? 1 : shape.length);
    for (var i = 0; i < shape.length; i++) {
      dims[i] = shape[i];
    }
    final out = calloc<ffi.Pointer<bg.OrtValue>>();
    final st = _api.ref.CreateTensorAsOrtValue.asFunction<_CreateTensor>()(
        OrtAllocator.instance.ptr, dims, shape.length, type, out);
    OrtStatus.checkOrtStatus(st);
    final t = Tensor._(out.value, List.of(shape), type);
    calloc.free(dims);
    calloc.free(out);
    return t;
  }

  static Tensor float32(Float32List data, List<int> shape) {
    final t = create(ElemType.float, shape);
    if (data.isNotEmpty) t.asFloat32().setAll(0, data);
    return t;
  }

  static Tensor zeros(int type, List<int> shape, {bool ones = false}) {
    final t = create(type, shape);
    final n = shape.fold<int>(1, (a, b) => a * b);
    if (n == 0) return t;
    final p = t._data();
    switch (type) {
      case ElemType.float:
        p.cast<ffi.Float>().asTypedList(n).fillRange(0, n, ones ? 1.0 : 0.0);
      case ElemType.int64:
        p.cast<ffi.Int64>().asTypedList(n).fillRange(0, n, ones ? 1 : 0);
      case ElemType.bool_:
        p.cast<ffi.Uint8>().asTypedList(n).fillRange(0, n, ones ? 1 : 0);
    }
    return t;
  }

  static Tensor int64(List<int> data, List<int> shape) {
    final t = create(ElemType.int64, shape);
    t._data().cast<ffi.Int64>().asTypedList(data.length).setAll(0, data);
    return t;
  }

  /// Wrap a value ORT returned from a run (we own it).
  factory Tensor.fromOutput(ffi.Pointer<bg.OrtValue> p) => Tensor._(p, const [], ElemType.float);

  int get elementCount {
    final info = calloc<ffi.Pointer<bg.OrtTensorTypeAndShapeInfo>>();
    OrtStatus.checkOrtStatus(_api.ref.GetTensorTypeAndShape.asFunction<
        bg.OrtStatusPtr Function(ffi.Pointer<bg.OrtValue>,
            ffi.Pointer<ffi.Pointer<bg.OrtTensorTypeAndShapeInfo>>)>()(ptr, info));
    final cnt = calloc<ffi.Size>();
    OrtStatus.checkOrtStatus(_api.ref.GetTensorShapeElementCount.asFunction<
        bg.OrtStatusPtr Function(ffi.Pointer<bg.OrtTensorTypeAndShapeInfo>, ffi.Pointer<ffi.Size>)>()(
        info.value, cnt));
    final n = cnt.value;
    _api.ref.ReleaseTensorTypeAndShapeInfo
        .asFunction<void Function(ffi.Pointer<bg.OrtTensorTypeAndShapeInfo>)>()(info.value);
    calloc.free(info);
    calloc.free(cnt);
    return n;
  }

  ffi.Pointer<ffi.Void> _data() {
    final pp = calloc<ffi.Pointer<ffi.Void>>();
    OrtStatus.checkOrtStatus(_api.ref.GetTensorMutableData.asFunction<_MutableData>()(ptr, pp));
    final p = pp.value;
    calloc.free(pp);
    return p;
  }

  /// A view on the native float data (valid until [release]).
  Float32List asFloat32() => _data().cast<ffi.Float>().asTypedList(elementCount);

  Float32List copyFloat32() => Float32List.fromList(asFloat32());

  void release() {
    _api.ref.ReleaseValue.asFunction<void Function(ffi.Pointer<bg.OrtValue>)>()(ptr);
  }
}

class Session {
  final ffi.Pointer<bg.OrtSession> _ptr;
  final OrtSession _owner;
  final List<String> outputNames;
  final ffi.Pointer<bg.OrtRunOptions> _runOpts;

  Session._(this._owner, this.outputNames)
      : _ptr = ffi.Pointer.fromAddress(_owner.address),
        _runOpts = _makeRunOptions();

  static ffi.Pointer<bg.OrtRunOptions> _makeRunOptions() {
    final pp = calloc<ffi.Pointer<bg.OrtRunOptions>>();
    OrtStatus.checkOrtStatus(_api.ref.CreateRunOptions
        .asFunction<bg.OrtStatusPtr Function(ffi.Pointer<ffi.Pointer<bg.OrtRunOptions>>)>()(pp));
    final p = pp.value;
    calloc.free(pp);
    return p;
  }

  static Session open(String path, {int threads = 2}) {
    ensureOrtEnv();
    if (Platform.isWindows) {
      final s = OrtSession.fromAddress(_createSessionWindows(path, threads));
      return Session._(s, s.outputNames);
    }
    final opts = OrtSessionOptions()
      ..setIntraOpNumThreads(threads)
      ..setInterOpNumThreads(1)
      ..setSessionGraphOptimizationLevel(GraphOptimizationLevel.ortEnableAll);
    final s = OrtSession.fromFile(File(path), opts);
    opts.release();
    return Session._(s, s.outputNames);
  }

  /// Windows'da ORT model yo'lini `wchar_t*` (UTF-16) kutadi. onnxruntime_v2'ning `OrtSession.fromFile`
  /// esa UTF-8 beradi, shuning uchun yo'l xitoycha belgilarga aylanib "File doesn't exist" chiqadi.
  /// Sessiyani C API orqali UTF-16 yo'l bilan o'zimiz ochamiz (faylni xotiraga nusxalamasdan).
  static int _createSessionWindows(String path, int threads) {
    final optsPP = calloc<ffi.Pointer<bg.OrtSessionOptions>>();
    final sessPP = calloc<ffi.Pointer<bg.OrtSession>>();
    final wpath = path.toNativeUtf16();
    ffi.Pointer<bg.OrtSessionOptions> opts = ffi.nullptr;
    try {
      OrtStatus.checkOrtStatus(_api.ref.CreateSessionOptions
          .asFunction<bg.OrtStatusPtr Function(ffi.Pointer<ffi.Pointer<bg.OrtSessionOptions>>)>()(optsPP));
      opts = optsPP.value;
      OrtStatus.checkOrtStatus(_api.ref.SetIntraOpNumThreads
          .asFunction<bg.OrtStatusPtr Function(ffi.Pointer<bg.OrtSessionOptions>, int)>()(opts, threads));
      OrtStatus.checkOrtStatus(_api.ref.SetInterOpNumThreads
          .asFunction<bg.OrtStatusPtr Function(ffi.Pointer<bg.OrtSessionOptions>, int)>()(opts, 1));
      OrtStatus.checkOrtStatus(_api.ref.SetSessionGraphOptimizationLevel
          .asFunction<bg.OrtStatusPtr Function(ffi.Pointer<bg.OrtSessionOptions>, int)>()(
              opts, GraphOptimizationLevel.ortEnableAll.value));
      OrtStatus.checkOrtStatus(_api.ref.CreateSession.asFunction<
              bg.OrtStatusPtr Function(ffi.Pointer<bg.OrtEnv>, ffi.Pointer<ffi.Char>, ffi.Pointer<bg.OrtSessionOptions>,
                  ffi.Pointer<ffi.Pointer<bg.OrtSession>>)>()(
          OrtEnv.instance.ptr, wpath.cast<ffi.Char>(), opts, sessPP));
      return sessPP.value.address;
    } finally {
      if (opts != ffi.nullptr) {
        _api.ref.ReleaseSessionOptions.asFunction<void Function(ffi.Pointer<bg.OrtSessionOptions>)>()(opts);
      }
      calloc.free(optsPP);
      calloc.free(sessPP);
      malloc.free(wpath);
    }
  }

  /// Runs the graph; returns all outputs by name. Inputs are not released.
  Map<String, Tensor> run(Map<String, Tensor> inputs) {
    final n = inputs.length;
    final names = calloc<ffi.Pointer<ffi.Char>>(n);
    final vals = calloc<ffi.Pointer<bg.OrtValue>>(n);
    final allocated = <ffi.Pointer>[];
    var i = 0;
    for (final e in inputs.entries) {
      final s = e.key.toNativeUtf8();
      allocated.add(s);
      names[i] = s.cast();
      vals[i] = e.value.ptr;
      i++;
    }
    final m = outputNames.length;
    final onames = calloc<ffi.Pointer<ffi.Char>>(m);
    final ovals = calloc<ffi.Pointer<bg.OrtValue>>(m);
    for (var j = 0; j < m; j++) {
      final s = outputNames[j].toNativeUtf8();
      allocated.add(s);
      onames[j] = s.cast();
      ovals[j] = ffi.nullptr;
    }
    try {
      final st = _api.ref.Run.asFunction<
          bg.OrtStatusPtr Function(
              ffi.Pointer<bg.OrtSession>,
              ffi.Pointer<bg.OrtRunOptions>,
              ffi.Pointer<ffi.Pointer<ffi.Char>>,
              ffi.Pointer<ffi.Pointer<bg.OrtValue>>,
              int,
              ffi.Pointer<ffi.Pointer<ffi.Char>>,
              int,
              ffi.Pointer<ffi.Pointer<bg.OrtValue>>)>()(_ptr, _runOpts, names, vals, n, onames, m, ovals);
      OrtStatus.checkOrtStatus(st);
      return {for (var j = 0; j < m; j++) outputNames[j]: Tensor.fromOutput(ovals[j])};
    } finally {
      for (final p in allocated) {
        calloc.free(p);
      }
      calloc.free(names);
      calloc.free(vals);
      calloc.free(onames);
      calloc.free(ovals);
    }
  }

  Future<void> release() async {
    _api.ref.ReleaseRunOptions.asFunction<void Function(ffi.Pointer<bg.OrtRunOptions>)>()(_runOpts);
    await _owner.release();
  }
}
