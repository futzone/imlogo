import 'dart:typed_data';

/// 16-bit PCM mono WAV from float32 samples.
Uint8List encodeWav(List<Float32List> chunks, int sampleRate) {
  final n = chunks.fold<int>(0, (a, c) => a + c.length);
  final b = ByteData(44 + n * 2);
  void str(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      b.setUint8(o + i, s.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  b.setUint32(4, 36 + n * 2, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 1, Endian.little);
  b.setUint32(24, sampleRate, Endian.little);
  b.setUint32(28, sampleRate * 2, Endian.little);
  b.setUint16(32, 2, Endian.little);
  b.setUint16(34, 16, Endian.little);
  str(36, 'data');
  b.setUint32(40, n * 2, Endian.little);
  var o = 44;
  for (final c in chunks) {
    for (final s in c) {
      final v = (s.clamp(-1.0, 1.0) * 32767).round();
      b.setInt16(o, v, Endian.little);
      o += 2;
    }
  }
  return b.buffer.asUint8List();
}
