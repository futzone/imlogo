// GAPIRING_MODEL=<dir> GAPIRING_TEXT=... flutter test test/smoke_test.dart
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:gapiring_core/native.dart';

void main() {
  final lib = Platform.environment['ORT_DYLIB'];
  if (lib != null) DynamicLibrary.open(lib);
  final dir = Platform.environment['GAPIRING_MODEL'];
  final text = Platform.environment['GAPIRING_TEXT'] ?? 'Assalomu alaykum! Sizga qanday yordam bera olaman?';
  test('tokenizer', () {
    if (dir == null) return;
    final tok = UnigramTokenizer.fromString(File('$dir/tokenizer.json').readAsStringSync());
    print('NORM ${normalizeUzbek(text)}');
    print('IDS ${tok.encode(pocketText(text, tagsFor('assistant', 'warm'))).join(' ')}');
  });
  test('speak', () {
    final out = Platform.environment['GAPIRING_OUT'];
    if (dir == null || out == null) return;
    var sw = Stopwatch()..start();
    final e = PocketEngine.load(dir);
    print('load ${sw.elapsedMilliseconds} ms');
    sw = Stopwatch()..start();
    int? first;
    final chunks = <Float32List>[];
    for (final c in e.speak(text, const SpeakOptions(voice: 'f1', role: 'assistant', manner: 'warm'))) {
      first ??= sw.elapsedMilliseconds;
      chunks.add(c);
    }
    final secs = chunks.fold<int>(0, (s, c) => s + c.length) / e.sampleRate;
    print('first ${first}ms audio ${secs.toStringAsFixed(2)}s took ${sw.elapsedMilliseconds}ms rtf ${(sw.elapsedMilliseconds / 1000 / secs).toStringAsFixed(3)}');
    File(out).writeAsBytesSync(encodeWav(chunks, e.sampleRate));
  }, timeout: const Timeout(Duration(minutes: 5)));
}
