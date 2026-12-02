// Uzbek text normaliser for TTS. Always runs before synthesis.
//
//  1. script: Cyrillic and the new Latin alphabet (ş ç ö ğ) -> current Latin (translit.dart, from ../imlogo)
//  2. cleanup: apostrophes, markdown, emoji
//  3. numbers to words, in the order of nutq's verbalizer (github.com/BAHROMTJ/nutq) with the spoken forms of
//     Gapiring's own front (runtime/frontend in the model repo): phone numbers, dates, versions, times, money,
//     percentages, units, ranges, Roman numerals, ordinals, decimals, integers; abbreviations and symbols.
import 'translit.dart' as tl;

// ---------------- numbers ----------------
const _ones = ['', 'bir', 'ikki', 'uch', "to'rt", 'besh', 'olti', 'yetti', 'sakkiz', "to'qqiz"];
const _tens = ['', "o'n", 'yigirma', "o'ttiz", 'qirq', 'ellik', 'oltmish', 'yetmish', 'sakson', "to'qson"];
const _scales = ['', 'ming', 'million', 'milliard', 'trillion', 'kvadrillion'];

List<String> _under1000(int n) {
  final parts = <String>[];
  final h = n ~/ 100, rest = n % 100;
  if (h > 0) {
    if (h > 1) parts.add(_ones[h]);
    parts.add('yuz');
  }
  if (rest ~/ 10 > 0) parts.add(_tens[rest ~/ 10]);
  if (rest % 10 > 0) parts.add(_ones[rest % 10]);
  return parts;
}

/// 2026 -> "ikki ming yigirma olti"
String numberToWords(BigInt n) {
  if (n == BigInt.zero) return 'nol';
  if (n.isNegative) return 'minus ${numberToWords(-n)}';
  final k = BigInt.from(1000);
  final groups = <String>[];
  var scale = 0;
  var x = n;
  while (x > BigInt.zero) {
    final g = (x % k).toInt();
    x = x ~/ k;
    if (g > 0) {
      if (scale >= _scales.length) return digitsToWords(n.toString());
      final parts = scale == 1 && g == 1 ? <String>[] : _under1000(g);
      if (_scales[scale].isNotEmpty) parts.add(_scales[scale]);
      groups.add(parts.join(' '));
    }
    scale++;
  }
  return groups.reversed.join(' ');
}

String cardinal(int n) => numberToWords(BigInt.from(n));
String _card(String digits) => numberToWords(BigInt.parse(digits));
String digitsToWords(String d) => d.split('').map((c) => c == '0' ? 'nol' : _ones[int.parse(c)]).join(' ');

/// 3 -> "uchinchi", 20 -> "yigirmanchi"
String ordinal(int n) {
  final w = cardinal(n);
  return RegExp(r'[aeiou]$').hasMatch(w) ? '${w}nchi' : '${w}inchi';
}

/// Years 1000-1999 are read with "bir ming" (as Gapiring's own front does): 1939 -> "bir ming ... o'ttiz to'qqizinchi".
String _ordDigits(String d) {
  final n = int.parse(d);
  final w = ordinal(n);
  return n >= 1000 && n < 2000 ? 'bir $w' : w;
}

String _decimal(String whole, String frac) {
  final denom = switch (frac.length) { 1 => "o'ndan", 2 => 'yuzdan', 3 => 'mingdan', _ => null };
  final w = _card(whole.replaceAll(RegExp(r'\D'), ''));
  if (denom == null) return '$w butun ${digitsToWords(frac)}';
  return '$w butun $denom ${_card(frac)}';
}

// ---------------- dates, times, phones ----------------
const months = ['', 'yanvar', 'fevral', 'mart', 'aprel', 'may', 'iyun', 'iyul', 'avgust', 'sentyabr', 'oktyabr',
  'noyabr', 'dekabr'];
const _monthInput = {
  'yanvar': 1, 'fevral': 2, 'mart': 3, 'aprel': 4, 'may': 5, 'iyun': 6, 'iyul': 7, 'avgust': 8,
  'sentyabr': 9, 'sentabr': 9, 'oktyabr': 10, 'oktabr': 10, 'noyabr': 11, 'dekabr': 12,
};

String _date(int d, int m, int y) => '${ordinal(d)} ${months[m]} ${_ordDigits('$y')} yil';
bool _validDate(int d, int m) => d >= 1 && d <= 31 && m >= 1 && m <= 12;

/// 14:30 -> "o'n to'rt u o'ttiz", 09:05 -> "to'qqiz u nol besh", 18:00 -> "o'n sakkiz u nol nol"
String _time(int h, int m) {
  final hw = cardinal(h == 0 ? 0 : h);
  final conn = RegExp(r'[aeiou]$').hasMatch(hw) ? 'yu' : 'u';
  final mw = m == 0 ? 'nol nol' : (m < 10 ? 'nol ${_ones[m]}' : cardinal(m));
  return '$hw $conn $mw';
}

String _chunk(String c) {
  if (c.isEmpty) return '';
  if (RegExp(r'^0+$').hasMatch(c)) return List.filled(c.length, 'nol').join(' ');
  if (c.length >= 2 && c.startsWith('0')) return 'nol ${_chunk(c.substring(1))}';
  return _card(c);
}

const _operators = {'20', '33', '50', '55', '61', '62', '65', '66', '67', '69', '70', '71', '72', '73', '74', '75',
  '76', '77', '78', '79', '88', '90', '91', '93', '94', '95', '97', '98', '99'};

/// +998 90 123 45 67 -> "plyus to'qqiz yuz to'qson sakkiz, to'qson, bir yuz yigirma uch, qirq besh, oltmish yetti"
String? _phone(String raw) {
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  final plus = raw.trimLeft().startsWith('+');
  final parts = <String>[];
  String local;
  if (digits.length == 12 && digits.startsWith('998')) {
    parts.add(plus ? "plyus to'qqiz yuz to'qson sakkiz" : "to'qqiz yuz to'qson sakkiz");
    local = digits.substring(3);
  } else if (!plus && digits.length == 9 && _operators.contains(digits.substring(0, 2))) {
    local = digits;
  } else if (plus && digits.length >= 8) {
    // foreign number: read the groups as written
    final groups = RegExp(r'\d+').allMatches(raw).map((m) => _chunk(m[0]!));
    return 'plyus ${groups.join(', ')}';
  } else {
    return null;
  }
  parts.addAll([
    _chunk(local.substring(0, 2)),
    _chunk(local.substring(2, 5)),
    _chunk(local.substring(5, 7)),
    _chunk(local.substring(7, 9)),
  ]);
  return parts.join(', ');
}

// ---------------- Roman numerals ----------------
int? _roman(String s) {
  const v = {'I': 1, 'V': 5, 'X': 10, 'L': 50, 'C': 100, 'D': 500, 'M': 1000};
  var total = 0;
  for (var i = 0; i < s.length; i++) {
    final a = v[s[i]], b = i + 1 < s.length ? v[s[i + 1]] : 0;
    if (a == null) return null;
    total += a < b! ? -a : a;
  }
  return total > 0 && total < 4000 ? total : null;
}

// ---------------- units, money, abbreviations ----------------
const _units = {
  'km/soat': 'kilometr soat', 'km/s': 'kilometr soniya', 'm/s': 'metr soniya', 'km²': 'kvadrat kilometr',
  'm²': 'kvadrat metr', 'm³': 'kub metr', 'kv.m': 'kvadrat metr', 'kg': 'kilogramm', 'gr': 'gramm', 'g': 'gramm',
  'mg': 'milligramm', 't': 'tonna', 'km': 'kilometr', 'm': 'metr', 'sm': 'santimetr', 'mm': 'millimetr',
  'l': 'litr', 'ml': 'millilitr', 'kb': 'kilobayt', 'mb': 'megabayt', 'gb': 'gigabayt', 'tb': 'terabayt',
  'kvt': 'kilovatt', 'vt': 'vatt', 'mvt': 'megavatt', 'ghz': 'gigagers', 'mhz': 'megagers', 'hz': 'gers',
  '°c': 'daraja', '°': 'daraja', 'ta': 'ta',
};

const _currencyWords = {
  r'$': 'dollar', 'usd': 'dollar', '€': 'yevro', 'eur': 'yevro', '₽': 'rubl', 'rub': 'rubl', '£': 'funt',
  "so'm": "so'm", 'sum': "so'm", 'uzs': "so'm",
};
const _subunits = {'dollar': 'sent', 'yevro': 'sent', 'rubl': 'kopek', 'funt': 'pens', "so'm": 'tiyin'};

const _abbreviations = {
  "O'zR": "O'zbekiston Respublikasi",
  'BMT': 'Birlashgan Millatlar Tashkiloti',
  'AQSH': "Amerika Qo'shma Shtatlari",
  'AQSh': "Amerika Qo'shma Shtatlari",
  'MDH': "Mustaqil Davlatlar Hamdo'stligi",
  'va h.k.': 'va hokazo',
  'h.k.': 'hokazo',
  'mln': 'million',
  'mlrd': 'milliard',
  'ming.': 'ming',
  'y.': 'yil',
  'yy.': 'yillar',
  'sh.': 'shahri',
  'tel.': 'telefon',
};

const _symbols = {'%': ' foiz ', '&': ' va ', '+': ' plyus ', '=': ' teng ', '№': ' raqam ', '#': ' raqam ',
  '>': ' katta ', '<': ' kichik ', '~': ' taxminan ', '@': ' kuchukcha '};

// ---------------- pipeline ----------------
const _int = r'(?:\d{1,3}(?:[   ]\d{3})+(?!\d)|\d+)';
const _num = '$_int(?:[.,]\\d+)?';

String _words(String s) {
  // "1 250,75" -> words
  final m = RegExp('^($_int)(?:[.,](\\d+))?\$').firstMatch(s.trim())!;
  final whole = m[1]!.replaceAll(RegExp(r'\D'), '');
  return m[2] == null ? _card(whole) : _decimal(whole, m[2]!);
}

/// Spells out numbers etc. in Latin-script Uzbek text.
String verbalize(String text) {
  var t = text;
  String sub(String pattern, String Function(Match m) f, {bool caseSensitive = true}) =>
      t = t.replaceAllMapped(RegExp(pattern, caseSensitive: caseSensitive, unicode: true), f);

  // ordinals with an explicit suffix: 5-inchi, 3-chi
  sub(r"(?<![\w'])(\d+)-(?:inchi|nchi|chi)(?!\w)", (m) => _ordDigits(m[1]!));
  // phone numbers
  sub(r'(?<![\w+])(\+\s*\d[\d\s\(\)\-]{7,}\d|(?<!\d)998[\d\s\(\)\-]{8,}\d|(?<!\d)\(?\d{2}\)?[\s\-]?\d{3}[\s\-]?\d{2}[\s\-]?\d{2})(?!\d)',
      (m) => _phone(m[0]!) ?? m[0]!);
  // dates: 12.03.2026, 12/03/2026, 2026-03-12
  sub(r'(?<![\w.])(\d{1,2})([./])(\d{1,2})\2(\d{4})(?![\w])', (m) {
    final d = int.parse(m[1]!), mo = int.parse(m[3]!), y = int.parse(m[4]!);
    return _validDate(d, mo) ? _date(d, mo, y) : m[0]!;
  });
  sub(r'(?<![\w])(\d{4})-(\d{2})-(\d{2})(?![\w])', (m) {
    final y = int.parse(m[1]!), mo = int.parse(m[2]!), d = int.parse(m[3]!);
    return _validDate(d, mo) ? _date(d, mo, y) : m[0]!;
  });
  // ordinal ranges: 1939-1945-yillar, 5–7-sinflar
  sub(r"(?<![\w.,])(\d+)\s?[-–—]\s?(\d+)-(?=[a-zA-Z'])", (m) => '${_ordDigits(m[1]!)}, ${_ordDigits(m[2]!)} ');
  // "1939- va 1945-yillar": a hyphen before a space also marks an ordinal
  sub(r"(?<![\w.,])(\d+)-(?=\s)", (m) => _ordDigits(m[1]!));
  // "12 mart 2026", "12-mart 2026-yil", "2026-yil 12-mart"
  final monthRe = _monthInput.keys.join('|');
  sub('(?<![\\w])(\\d{1,2})[\\s-]+($monthRe)(?![a-z])', (m) => '${_ordDigits(m[1]!)} ${m[2]!.toLowerCase()}',
      caseSensitive: false);
  sub(r'(?<![\w])(\d{3,4})[\s-]*(yil|yilda|yilgi|yildan|yilning|yilga|yillar|yillarda)(?![a-z])',
      (m) => '${_ordDigits(m[1]!)} ${m[2]!.toLowerCase()}',
      caseSensitive: false);
  // after a month name, a 4-digit year is an ordinal year: "mart 2026" -> "mart ikki ming yigirma oltinchi yil"
  sub('($monthRe) (\\d{4})(?![\\w-])', (m) => '${m[1]} ${_ordDigits(m[2]!)} yil', caseSensitive: false);
  // versions 2.0.1
  sub(r'(?<![\w.])\d+(?:\.\d+){2,}(?![\w.])', (m) => m[0]!.split('.').map(_card).join(' nuqta '));
  // times
  sub(r'(?<![\w:])([01]?\d|2[0-3]):([0-5]\d)(?![\w:])', (m) => _time(int.parse(m[1]!), int.parse(m[2]!)));
  // ranges 5-10, 2020–2024
  sub(r'(?<![\w.,])(\d+)\s?[-–—]\s?(\d+)(?![\w.,])', (m) => '${_card(m[1]!)}dan ${_card(m[2]!)}gacha');
  // money: $25, 25 $, 1 250 000 so'm, 5 mln so'm, 3,5 mlrd dollar
  sub(r'([$€₽£])\s?(' + _num + r')(?:\s?(mln|mlrd|ming))?', (m) {
    final cur = _currencyWords[m[1]]!;
    return '${_money(m[2]!, cur, scale: m[3])}';
  });
  sub('(?<![\\w])($_num)(?:\\s?(mln|mlrd|million|milliard|ming))?\\s?([\$€₽£]|so\'m|sum|uzs|usd|eur|rub|dollar|yevro|rubl)(?![a-z])',
      (m) {
    final key = m[3]!.toLowerCase();
    final cur = _currencyWords[key] ?? key;
    return _money(m[1]!, cur, scale: m[2]);
  }, caseSensitive: false);
  // percentages
  sub('(?<![\\w])($_num)\\s?%', (m) => '${_words(m[1]!)} foiz');
  // units after a number (negative too): -5°C, 2,5 kg, 120 km/soat
  final unitRe = (_units.keys.toList()..sort((a, b) => b.length.compareTo(a.length))).map(RegExp.escape).join('|');
  sub('(?:(?<![\\w])([-−])(?=\\d))?(?<![\\w])($_num)\\s?($unitRe)(?![\\w])', (m) {
    final unit = _units[m[3]!.toLowerCase()]!;
    final w = '${m[1] != null ? 'minus ' : ''}${_words(m[2]!)}';
    return unit == 'ta' ? '${w}ta' : '$w $unit';
  }, caseSensitive: false);
  // Roman numerals: XXI asr, II jahon urushi, Amir Temur I
  sub(r'(?<![\w])([IVXLCDM]{1,7})(?=[\s-]+(?:asr|jahon|chorak|bob|qism|bosqich|daraja|guruh|kurs|sinf|son)|-)',
      (m) {
    final v = _roman(m[1]!);
    return v == null ? m[0]! : ordinal(v);
  });
  // a hyphen before a word marks an ordinal: 5-sinf, 21-asr, 3-qavat
  sub(r"(?<![\w'])(\d+)-(?=[a-zA-Z'])", (m) => '${_ordDigits(m[1]!)} ');
  // negative numbers, decimals, integers (spaced thousands)
  sub('(?:(?<![\\w])([-−])(?=\\d))?(?<![\\w.,])($_int)(?:[.,](\\d+))?(?![\\d])', (m) {
    final whole = m[2]!.replaceAll(RegExp(r'\D'), '');
    var w = m[3] == null ? _card(whole) : _decimal(whole, m[3]!);
    if (m[1] != null) w = 'minus $w';
    return w;
  });
  // numbers glued to letters (2024da, 5ta) were spelled above; remaining digits inside words
  sub(r'\d+', (m) => _card(m[0]!));
  // abbreviations
  for (final e in _abbreviations.entries) {
    sub('(?<![\\w\'])${RegExp.escape(e.key)}(?![\\w\'])', (_) => e.value);
  }
  return t;
}

String _money(String amount, String cur, {String? scale}) {
  final m = RegExp('^($_int)(?:[.,](\\d+))?\$').firstMatch(amount.trim())!;
  final whole = m[1]!.replaceAll(RegExp(r'\D'), '');
  final frac = m[2];
  final sc = switch (scale?.toLowerCase()) {
    'mln' || 'million' => ' million',
    'mlrd' || 'milliard' => ' milliard',
    'ming' => ' ming',
    _ => '',
  };
  if (sc.isNotEmpty) {
    final base = frac == null ? _card(whole) : _decimal(whole, frac);
    return '$base$sc $cur';
  }
  var w = '${_card(whole)} $cur';
  if (frac != null) {
    final cents = int.parse(frac.padRight(2, '0').substring(0, 2));
    if (cents > 0) w += ' ${cardinal(cents)} ${_subunits[cur] ?? ''}'.trimRight();
  }
  return w;
}

// ---------------- script + cleanup ----------------
final _cyr = RegExp('[Ѐ-ӿ]');
final _yangi = RegExp('[şŞçÇöÖğĞ]');

/// Any Uzbek script -> current Latin with the plain apostrophe the model was taught.
String toLatin(String text) {
  var t = text;
  if (_cyr.hasMatch(t)) {
    t = tl.transliterate(t, tl.Alphabet.kirill, tl.Alphabet.lotin, const {}, plainApostrophe: true);
  }
  if (_yangi.hasMatch(t)) {
    t = tl.transliterate(t, tl.Alphabet.yangi, tl.Alphabet.lotin, const {}, plainApostrophe: true);
  }
  t = t.replaceAll('ı', 'i').replaceAll('İ', 'I').replaceAll('ü', 'u').replaceAll('Ü', 'U').replaceAll('ñ', 'ng');
  return t.replaceAll(RegExp("[ʻʼ‘’′ʹ`´]"), "'").replaceAll("''", "'");
}

final _tags = RegExp(r'\[(?:laugh|pause|breath|sigh)\]');

String normalizeUzbek(String input) {
  // keep the event tags away from every rule
  final tags = <String>[];
  var t = input.replaceAllMapped(_tags, (m) {
    tags.add(m[0]!);
    return ' ${String.fromCharCode(0xE000 + tags.length - 1)} ';
  });
  t = toLatin(t);
  t = t.replaceAll(RegExp(r'https?://\S+|www\.\S+'), ' havola ');
  t = t.replaceAll(RegExp(r'[*_#>`|]+(?=\S)|(?<=\S)[*_`|]+'), ' ');
  t = t.replaceAll(RegExp(r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}\u{200D}]', unicode: true), ' ');
  t = verbalize(t);
  for (final e in _symbols.entries) {
    t = t.replaceAll(e.key, e.value);
  }
  t = t.replaceAll(RegExp(r'[ \t]+'), ' ').replaceAllMapped(RegExp(r' +([,.!?])'), (m) => m[1]!);
  t = t.replaceAllMapped(RegExp('[\uE000-\uE0FF]'), (m) => tags[m[0]!.codeUnitAt(0) - 0xE000]);
  t = t.replaceAll(RegExp(r' {2,}'), ' ').trim();
  if (t.isNotEmpty) t = t[0].toUpperCase() + t.substring(1);
  return t;
}
