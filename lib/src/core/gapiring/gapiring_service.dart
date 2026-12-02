/// Gapiring (o'zbekça matnni ovozga aylantiriş) xizmati.
///
/// Telefon va kompyuterda model qurilmaning özida işlaydi (`gapiring_core`, ONNX Runtime).
/// Brauzerda (Flutter web) dart:ffi yöq — u yerda saytdagi WASM versiyasiga yönaltiriladi.
library;

export 'gapiring_service_stub.dart' if (dart.library.ffi) 'gapiring_service_io.dart';
