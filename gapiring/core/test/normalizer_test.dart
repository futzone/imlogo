import 'package:flutter_test/flutter_test.dart';
import 'package:gapiring_core/src/normalizer.dart';

void main() {
  final cases = {
    "Narxi 1 250 000 so'm, 25% chegirma!": "Narxi bir million ikki yuz ellik ming so'm, yigirma besh foiz chegirma!",
    "Uchrashuv 14:30 da.": "Uchrashuv o'n to'rt u o'ttiz da.",
    "Soat 09:05 edi": "Soat to'qqiz u nol besh edi",
    "Bugun 12.03.2026": "Bugun o'n ikkinchi mart ikki ming yigirma oltinchi yil",
    "2026-yil 12-mart": "Ikki ming yigirma oltinchi yil o'n ikkinchi mart",
    "5-sinf o'quvchilari": "Beshinchi sinf o'quvchilari",
    "XXI asr": "Yigirma birinchi asr",
    "Tel: +998 90 123 45 67": "Tel: plyus to'qqiz yuz to'qson sakkiz, to'qson, yuz yigirma uch, qirq besh, oltmish yetti",
    "Narxi \$25.50": "Narxi yigirma besh dollar ellik sent",
    "5 mln so'm": "Besh million so'm",
    "Harorat -5°C": "Harorat minus besh daraja",
    "2,5 kg olma": "Ikki butun o'ndan besh kilogramm olma",
    "3-5 kun": "Uchdan beshgacha kun",
    "2024da 5ta kitob": "Ikki ming yigirma to'rtda beshta kitob",
    "Версия 2.0.1": "Versiya ikki nuqta nol nuqta bir",
    "Салом, бу кирилл ёзувидаги матн. Нархи 15 000 сўм.": "Salom, bu kirill yozuvidagi matn. Narxi o'n besh ming so'm.",
    "Öзбекистон": null,
    "Bugun havo çox yaxşı, şamol ğarbdan esmoqda. Ö'zbekiston": null,
    "Men [laugh] 3 marta kuldim [pause] keyin": "Men [laugh] uch marta kuldim [pause] keyin",
    "Mart 2026 da": "Mart ikki ming yigirma oltinchi yil da",
    "BMT va AQSH": "Birlashgan Millatlar Tashkiloti va Amerika Qo'shma Shtatlari",
    "O‘zbekiston g`alaba": "O'zbekiston g'alaba",
    "1939-1945-yillar oralig'ida": "Bir ming to'qqiz yuz o'ttiz to'qqizinchi, bir ming to'qqiz yuz qirq beshinchi yillar oralig'ida",
    "1939- [pause] 1945-yillar": "Bir ming to'qqiz yuz o'ttiz to'qqizinchi [pause] bir ming to'qqiz yuz qirq beshinchi yillar",
    "Saida Mirziyoyeva işonç bildirdi, barça yönalişlarda örtasidagi": "Saida Mirziyoyeva ishonch bildirdi, barcha yo'nalishlarda o'rtasidagi",
  };
  test('normalizer', () {
    var fails = 0;
    cases.forEach((input, want) {
      final got = normalizeUzbek(input);
      final ok = want == null || got == want;
      if (!ok) fails++;
      // ignore: avoid_print
      print('${ok ? 'OK  ' : 'FAIL'} $input\n     -> $got${ok ? '' : '\n     want $want'}');
    });
    expect(fails, 0);
  });
}
