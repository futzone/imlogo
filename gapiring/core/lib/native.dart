/// On-device inference (dart:ffi + ONNX Runtime) and model downloads (dart:io).
/// Not available on the web: import it behind `if (dart.library.ffi)`.
library;

export 'gapiring_core.dart';
export 'src/device_info.dart';
export 'src/downloader.dart';
export 'src/pocket_engine.dart';
export 'src/tts_worker.dart';
