// UI script: every UI string is written in Uzbek Latin and shown in Cyrillic when the user picks it.
// Conversion uses the imlogo transliterator and its lexicon (assets/translit/lexicon.txt).
import 'package:flutter/material.dart' as m;
import 'package:flutter/services.dart';

// ignore: implementation_imports
import 'package:gapiring_core/src/translit.dart' as tl;

class I18n {
  static bool cyrillic = false;
  static tl.Lexicon _lexicon = const {};
  static final Map<String, String> _cache = {};

  static Future<void> load() async {
    try {
      _lexicon = tl.parseLexicon(await rootBundle.loadString('assets/translit/lexicon.txt'));
    } catch (_) {}
  }

  static void setCyrillic(bool v) {
    cyrillic = v;
    _cache.clear();
  }
}

// Words that stay as written: product names, English and technical terms.
const _keep = {
  'claude', 'code', 'desktop', 'cursor', 'vs', 'codex', 'rest', 'curl', 'edge', 'large', 'pro', 'high', 'performance',
  'hugging', 'face', 'kyutai', 'pocket', 'tts', 'settings', 'developer', 'edit', 'config', 'offline', 'mcp', 'ai',
  'json', 'wav', 'ram', 'cpu', 'gb', 'mb', 'kb', 'int8', 'fp32', 'cc', 'by', 'mit', 'gapi', 'node', 'js', 'npx',
  'http', 'https', 'url', 'api', 'tool', "tool'lar", 'v2', 'onnx', 'macos', 'windows', 'android', 'h.k',
};

final _token = RegExp(r"\S+");
final _skip = RegExp(r"[/\\~@_<>{}\[\]=|#$]|:(?=\S)|^[0-9.,%+\-×·]+$|\.[a-z]{2,4}$");

String tr(String s) {
  if (!I18n.cyrillic || s.isEmpty) return s;
  return I18n._cache.putIfAbsent(s, () {
    return s.replaceAllMapped(_token, (mt) {
      final w = mt[0]!;
      if (_skip.hasMatch(w)) return w;
      final core = w.replaceAll(RegExp(r"^[^\p{L}]+|[^\p{L}']+$", unicode: true), '').toLowerCase();
      final base = core.split(RegExp("['’]")).first;
      if (_keep.contains(core) || _keep.contains(base)) return w;
      // acronyms (MCP, RAM, BMT) stay Latin
      final letters = core.replaceAll("'", '');
      if (letters.length > 1 && w.replaceAll(RegExp(r"[^A-Za-z]"), '') == w.replaceAll(RegExp(r"[^A-Za-z]"), '').toUpperCase() &&
          RegExp(r'[A-Z]').hasMatch(w)) {
        return w;
      }
      return tl.transliterate(w, tl.Alphabet.lotin, tl.Alphabet.kirill, I18n._lexicon);
    });
  });
}

/// Carries the UI settings down the tree so that const widgets rebuild when the script or theme changes.
class SettingsScope extends m.InheritedWidget {
  final bool cyrillic, dark;
  const SettingsScope({super.key, required this.cyrillic, required this.dark, required super.child});
  @override
  bool updateShouldNotify(SettingsScope old) => old.cyrillic != cyrillic || old.dark != dark;
}

/// Registers [context] for rebuilds on script/theme changes.
void watchSettings(m.BuildContext context) => context.dependOnInheritedWidgetOfExactType<SettingsScope>();

/// Drop-in for Flutter's Text that follows the UI script. UI files import material with `hide Text`.
class Text extends m.StatelessWidget {
  final String data;
  final m.TextStyle? style;
  final m.TextAlign? textAlign;
  final int? maxLines;
  final m.TextOverflow? overflow;
  final bool? softWrap;
  final bool raw;
  const Text(this.data,
      {super.key, this.style, this.textAlign, this.maxLines, this.overflow, this.softWrap, this.raw = false});

  @override
  m.Widget build(m.BuildContext context) {
    watchSettings(context);
    return m.Text(raw ? data : tr(data),
      style: style, textAlign: textAlign, maxLines: maxLines, overflow: overflow, softWrap: softWrap);
  }
}
