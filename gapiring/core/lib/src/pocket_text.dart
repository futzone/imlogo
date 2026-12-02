// Gapiring v2 text front: a port of pocket_text / split_text / tags_for from the model's runtime
// (runtime/pocket_onnx.py and runtime/web/pocket_text.js) and of the tokenizer.json Unigram pipeline.
import 'dart:convert';

const events = {'[laugh]': '§', '[pause]': '¦', '[breath]': '¶', '[sigh]': '¤'};

const roles = {
  'operator': '①',
  'assistant': '③',
  'assistant_formal': '④',
  'emotional': '②',
  'narrator': '⑺',
};

const manners = {
  'calm': '⑤', 'neutral': '⑲', 'warm': '⑳', 'cheerful': '⑴', 'empathetic': '⑵',
  'dictation': '⑶', 'persuasive': '⑷', 'brisk': '⑸', 'soothing': '⑹', 'angry': '⑬',
  'upset': '⑮', 'irritated': '⑫', 'worried': '⑭', 'tired': '⑰', 'sceptical': '⑯',
  'confused': '⑩', 'hurried': '⑪', 'joking': '⑦', 'grateful': '⑧', 'curious': '⑨',
  'friendly': '⑥', 'elderly': '⑱', 'serious': '⑻', 'book': '⑼', 'article': '⑽',
  'news': '⑾', 'tale': '⑿',
};

const roleManners = {
  'operator': ['neutral', 'warm', 'cheerful', 'empathetic', 'calm', 'dictation', 'persuasive', 'brisk', 'serious'],
  'assistant': ['neutral', 'warm', 'cheerful', 'empathetic', 'calm', 'dictation', 'soothing', 'serious'],
  'assistant_formal': ['neutral', 'warm', 'cheerful', 'empathetic', 'calm', 'dictation', 'soothing', 'serious'],
  'narrator': ['book', 'article', 'news', 'tale'],
  'emotional': ['angry', 'upset', 'irritated', 'worried', 'tired', 'sceptical', 'confused', 'hurried', 'joking',
    'grateful', 'curious', 'friendly', 'calm', 'elderly'],
};

const defaultManner = {'narrator': 'book'};
const paces = {'slow': '⒀', 'fast': '⒁'};
const _paced = ['neutral', 'warm', 'cheerful', 'calm'];
const paceManners = {
  'operator': {'slow': [..._paced, 'persuasive'], 'fast': [..._paced, 'persuasive']},
  'assistant': {'slow': _paced, 'fast': _paced},
  'assistant_formal': {'slow': _paced, 'fast': _paced},
  'narrator': {'slow': ['article'], 'fast': ['news']},
};
const _serious = '⑻', _hesitant = '⒂';
const seriousGenres = ['article', 'news'];
const hesitantManners = ['neutral', 'warm', 'cheerful', 'empathetic', 'calm', 'dictation', 'soothing'];

/// [limit, hard] piece lengths per role (default 150, 240).
const pieceLimits = {'narrator': [280, 340]};

class StyleError implements Exception {
  final String message;
  StyleError(this.message);
  @override
  String toString() => message;
}

String tagsFor(String role, String? manner, {String? pace, bool serious = false, bool hesitant = false}) {
  manner ??= defaultManner[role] ?? 'neutral';
  final allowed = roleManners[role];
  if (allowed == null || !allowed.contains(manner)) {
    throw StyleError('role/manner $role/$manner mos emas');
  }
  if ((pace != null ? 1 : 0) + (serious ? 1 : 0) + (hesitant ? 1 : 0) > 1) {
    throw StyleError('pace, serious va hesitant birga ishlamaydi: bittasini tanlang');
  }
  var tags = roles[role]! + manners[manner]!;
  if (pace != null) {
    if (!(paceManners[role]?[pace]?.contains(manner) ?? false)) {
      throw StyleError('pace "$pace" $role/$manner bilan ishlamaydi');
    }
    tags += paces[pace]!;
  }
  if (serious) {
    if (role != 'narrator' || !seriousGenres.contains(manner)) {
      throw StyleError('serious faqat narrator article/news uchun');
    }
    tags += _serious;
  }
  if (hesitant) {
    if (role != 'assistant' || !hesitantManners.contains(manner)) {
      throw StyleError('hesitant faqat assistant roli uchun');
    }
    tags += _hesitant;
  }
  return tags;
}

final apostrophes = RegExp('[ʻʼ‘’′ʹ`]');
const _map = {'…': '...', '«': '', '»': '', '"': '', '“': '', '”': '', '„': '', '(': '', ')': '', ':': ',', ';': ','};

String pocketText(String text, [String tags = '']) {
  final buf = StringBuffer();
  for (final r in text.replaceAll(apostrophes, "'").runes) {
    final c = String.fromCharCode(r);
    buf.write(_map[c] ?? c);
  }
  var t = buf.toString();
  t = t.replaceAll(RegExp(r'\s+[—–-]\s+|[—–]'), ', ');
  t = t.replaceAll(RegExp(r',(\s*,)+'), ',').replaceAllMapped(RegExp(r'\s+([,.!?])'), (m) => m[1]!);
  t = t.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).join(' ');
  t = t.replaceAllMapped(RegExp(r'\s*(\[(?:laugh|pause|breath|sigh)\])\s*'), (m) => events[m[1]]!);
  return tags + t.trim();
}

const _ws = '[ \\t\\n\\x0b\\f\\r\\x85\\xa0\\u1680\\u2000-\\u200a\\u2028\\u2029\\u202f\\u205f\\u3000]';
final _sentence = RegExp('([.!?\\u2026])["\\u201d\\u00bb)]*$_ws+|\\n+');
final _clause = RegExp('([,;:])$_ws+|$_ws+[\\u2014\\u2013-]$_ws+');
final _trim = RegExp('^$_ws+|$_ws+\$');
final _tail = RegExp(r'[,;:]+$');

int _size(String s) => s.runes.length;

List<String> _cut(RegExp pattern, String text) {
  final out = <String>[];
  var start = 0;
  for (final m in pattern.allMatches(text)) {
    out.add(text.substring(start, m.start + (m[1] != null ? 1 : 0)));
    start = m.end;
  }
  out.add(text.substring(start));
  return out;
}

/// The pieces a longer text is spoken in (the model loses the thread on long input).
List<String> splitText(String text, [int limit = 150, int hard = 240]) {
  text = text.replaceAll(_trim, '');
  if (_size(text) <= limit) return text.isEmpty ? [] : [text];
  final sentences = <String>[];
  for (final raw in _cut(_sentence, text)) {
    final s = raw.replaceAll(_trim, '');
    if (s.isEmpty) continue;
    if (_size(s) <= hard) {
      sentences.add(s);
      continue;
    }
    final clauses = _cut(_clause, s).map((c) => c.replaceAll(_trim, '')).where((c) => c.isNotEmpty).toList();
    var part = '';
    for (var i = 0; i < clauses.length; i++) {
      final clause = i < clauses.length - 1 ? clauses[i].replaceAll(_tail, '') : clauses[i];
      if (part.isNotEmpty && _size(part) + 2 + _size(clause) > limit) {
        sentences.add(part);
        part = clause;
      } else {
        part = part.isNotEmpty ? '$part, $clause' : clause;
      }
    }
    if (part.isNotEmpty) sentences.add(part);
  }
  final pieces = <String>[];
  for (final s in sentences) {
    if (pieces.isNotEmpty && _size(pieces.last) + 1 + _size(s) <= limit) {
      pieces[pieces.length - 1] = '${pieces.last} $s';
    } else {
      pieces.add(s);
    }
  }
  return pieces;
}

/// HF tokenizers Unigram pipeline: added tokens first; Prepend "▁"; Metaspace replace + split; Viterbi with byte fallback.
class UnigramTokenizer {
  final Map<String, (int, double)> _pieces = {};
  late final double _unkScore;
  late final int _maxLen;
  late final int _unkId;
  late final List<(String, int)> _added;
  final Map<int, int> _bytes = {};

  UnigramTokenizer(Map<String, dynamic> json) {
    final m = json['model'] as Map<String, dynamic>;
    var min = double.infinity;
    var maxLen = 1;
    final vocab = m['vocab'] as List;
    for (var i = 0; i < vocab.length; i++) {
      final p = vocab[i][0] as String;
      final s = (vocab[i][1] as num).toDouble();
      _pieces[p] = (i, s);
      if (s < min) min = s;
      final l = p.runes.length;
      if (l > maxLen) maxLen = l;
    }
    _unkScore = min - 10;
    _maxLen = maxLen;
    _unkId = (m['unk_id'] as int?) ?? 0;
    _added = [for (final t in json['added_tokens'] as List) (t['content'] as String, t['id'] as int)]
      ..sort((a, b) => b.$1.length.compareTo(a.$1.length));
    for (var b = 0; b < 256; b++) {
      final p = '<0x${b.toRadixString(16).toUpperCase().padLeft(2, '0')}>';
      final hit = _pieces[p];
      if (hit != null) _bytes[b] = hit.$1;
    }
  }

  factory UnigramTokenizer.fromString(String s) => UnigramTokenizer(jsonDecode(s) as Map<String, dynamic>);

  List<int> _viterbi(String word) {
    final chars = word.runes.map(String.fromCharCode).toList();
    final n = chars.length;
    final best = List<double>.filled(n + 1, double.negativeInfinity);
    final back = List<(int, int)?>.filled(n + 1, null);
    best[0] = 0;
    for (var i = 0; i < n; i++) {
      if (best[i] == double.negativeInfinity) continue;
      var any = false;
      final piece = StringBuffer();
      final end = n < i + _maxLen ? n : i + _maxLen;
      for (var j = i; j < end; j++) {
        piece.write(chars[j]);
        final hit = _pieces[piece.toString()];
        if (hit != null) {
          any = any || j == i;
          final s = best[i] + hit.$2;
          if (s > best[j + 1]) {
            best[j + 1] = s;
            back[j + 1] = (i, hit.$1);
          }
        }
      }
      if (!any) {
        final s = best[i] + _unkScore;
        if (s > best[i + 1]) {
          best[i + 1] = s;
          back[i + 1] = (i, -1);
        }
      }
    }
    final out = <int>[];
    for (var k = n; k > 0;) {
      final (i, id) = back[k]!;
      if (id == -1) {
        final enc = utf8.encode(chars.sublist(i, k).join());
        out.addAll(enc.map((b) => _bytes[b] ?? _unkId).toList().reversed);
      } else {
        out.add(id);
      }
      k = i;
    }
    return out.reversed.toList();
  }

  List<int> _encodeSegment(String seg) {
    if (seg.isEmpty) return [];
    final s = '▁$seg'.replaceAll(' ', '▁');
    final words = s.split(RegExp('(?=▁)')).where((w) => w.isNotEmpty);
    return [for (final w in words) ..._viterbi(w)];
  }

  List<int> encode(String text) {
    final ids = <int>[];
    var rest = text;
    while (rest.isNotEmpty) {
      var pos = -1;
      (String, int)? tok;
      for (final a in _added) {
        final p = rest.indexOf(a.$1);
        if (p != -1 && (pos == -1 || p < pos || (p == pos && a.$1.length > tok!.$1.length))) {
          pos = p;
          tok = a;
        }
      }
      if (pos == -1) {
        ids.addAll(_encodeSegment(rest));
        break;
      }
      ids.addAll(_encodeSegment(rest.substring(0, pos)));
      ids.add(tok!.$2);
      rest = rest.substring(pos + tok.$1.length);
    }
    return ids;
  }
}
