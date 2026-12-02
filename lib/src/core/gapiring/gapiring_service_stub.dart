import 'gapiring_service_base.dart';

export 'gapiring_service_base.dart';

/// Brauzer: model bu yerda işlamaydi — sahifa saytdagi WASM versiyasini taklif qiladi.
class GapiringService extends GapiringServiceBase {
  GapiringService._();
  static final instance = GapiringService._();

  @override
  bool get supported => false;
}
