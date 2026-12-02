import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
// ignore: implementation_imports
import 'package:gapiring_core/src/translit.dart' as tl;
import 'package:gapiring/ui/i18n.dart';

void main() {
  test('cyrillic ui', () {
    final lex = tl.parseLexicon(File('assets/translit/lexicon.txt').readAsStringSync());
    I18n.setCyrillic(true);
    // load lexicon into I18n via reflection-free path
    for (final s in [
      "Matn yozing (lotin, kirill yoki yangi alifbo), ovoz va uslubni tanlang.",
      "Ovozga aylantirish", "Qorong'i", "Yorug'", "Tarix", "Modellar", "AI ulanish", "MCP server ishlayapti",
      "Fayllar: /Users/x/Documents/Gapiring", "Gapiring Edge", "High performance", "Tavsiya etiladi",
      "Rasmiy yordamchi", "Xo'rsinish", "Pauza", "Jonli nutq", "real vaqtdan 8.3× tez", "Claude Code",
      "Yuklab olish · 118 MB", "Ulash yo'riqnomasi", "Sozlamalar", "Hikoyachi", "Ertak", "G'azablangan",
    ]) {
      // ignore: avoid_print
      print('$s  →  ${tr(s)}');
    }
    expect(lex.isNotEmpty, true);
  });
}
