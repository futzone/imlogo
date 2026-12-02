import 'package:flutter/foundation.dart';
import 'package:gapiring_core/gapiring_core.dart';

/// Yaratilgan audio.
class GapiringClip {
  final String text;
  final String? path; // WAV fayl (qurilmada)
  final Uint8List wav;
  final double seconds;
  final DateTime at;
  const GapiringClip({required this.text, required this.path, required this.wav, required this.seconds, required this.at});
}

/// Platformadan qat'iy nazar UI köradigan interfeys.
abstract class GapiringServiceBase extends ChangeNotifier {
  /// Model şu qurilmada işlay oladimi (web'da — yöq).
  bool get supported;

  bool get ready => false;
  String? get error => null;

  /// Qurilma uçun tavsiya va o'rnatilgan modellar.
  Recommendation? get recommendation => null;
  List<ModelVariant> get installed => const [];
  ModelVariant? get active => null;

  /// Yuklab oliş holati (0..1), null — yuklanmayapti.
  double? get downloadProgress => null;
  String? get downloadingId => null;
  double get downloadSpeed => 0;

  bool get loadingModel => false;
  bool get generating => false;
  List<GapiringClip> get clips => const [];

  Future<void> init() async {}
  Future<void> download(ModelVariant v) async {}
  void cancelDownload() {}
  Future<void> remove(ModelVariant v) async {}
  Future<void> use(ModelVariant v) async {}
  Future<GapiringClip?> speak(String text, SpeakOptions o) async => null;
  void stop() {}
  void removeClip(GapiringClip c) {}
}
