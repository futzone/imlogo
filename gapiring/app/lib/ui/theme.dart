import 'package:flutter/material.dart' hide Text;
import 'package:google_fonts/google_fonts.dart';
export 'package:gapiring_core/gapiring_core.dart' show roleLabels, mannerLabels, voiceLabels;

class _Palette {
  final Color bg, surface, surface2, border, text, muted, faint, accent, accent2, onAccent;
  const _Palette({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.border,
    required this.text,
    required this.muted,
    required this.faint,
    required this.accent,
    required this.accent2,
    required this.onAccent,
  });
}

const _dark = _Palette(
  bg: Color(0xFF0B0B10),
  surface: Color(0xFF13131A),
  surface2: Color(0xFF1C1C25),
  border: Color(0xFF2A2A34),
  text: Color(0xFFF2F2F5),
  muted: Color(0xFF9A9AA8),
  faint: Color(0xFF5E5E6B),
  accent: Color(0xFF7C6CFF),
  accent2: Color(0xFF3DD6C6),
  onAccent: Colors.white,
);

const _light = _Palette(
  bg: Color(0xFFF6F6F9),
  surface: Color(0xFFFFFFFF),
  surface2: Color(0xFFF0F0F5),
  border: Color(0xFFE2E2EA),
  text: Color(0xFF14141B),
  muted: Color(0xFF5E5F70),
  faint: Color(0xFFA2A2B0),
  accent: Color(0xFF5B4BEA),
  accent2: Color(0xFF0E9C8E),
  onAccent: Colors.white,
);

/// Design tokens. Colors follow the current theme ([dark]); widgets read them on every build.
///
/// Selection states, used everywhere:
///  * selected:   [selBg] fill, [accent] border, [text] label, w600
///  * unselected: [surface2] fill, [border] border, [muted] label
///  * disabled:   same as unselected at 40 % opacity, [faint] label
class G {
  static bool dark = true;
  static _Palette get _p => dark ? _dark : _light;

  static Color get bg => _p.bg;
  static Color get surface => _p.surface;
  static Color get surface2 => _p.surface2;
  static Color get border => _p.border;
  static Color get text => _p.text;
  static Color get muted => _p.muted;
  static Color get faint => _p.faint;
  static Color get accent => _p.accent;
  static Color get accent2 => _p.accent2;
  static Color get onAccent => _p.onAccent;
  static Color get selBg => accent.withValues(alpha: dark ? .22 : .12);
  static Color get hover => dark ? const Color(0xFF22222C) : const Color(0xFFEDEDF3);
  static const warn = Color(0xFFF5A524);
  static const danger = Color(0xFFF0475B);
  static const ok = Color(0xFF22C07A);

  static const gradient = LinearGradient(
    colors: [Color(0xFF8B7BFF), Color(0xFF5B8CFF), Color(0xFF3DD6C6)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static ThemeData theme() {
    final base = ThemeData(brightness: dark ? Brightness.dark : Brightness.light, useMaterial3: true);
    final tt = GoogleFonts.interTextTheme(base.textTheme).apply(bodyColor: text, displayColor: text);
    return base.copyWith(
      scaffoldBackgroundColor: bg,
      colorScheme: (dark ? const ColorScheme.dark() : const ColorScheme.light()).copyWith(
        primary: accent,
        onPrimary: onAccent,
        secondary: accent2,
        surface: surface,
        onSurface: text,
        error: danger,
      ),
      textTheme: tt,
      dividerColor: border,
      iconTheme: IconThemeData(color: muted),
      splashFactory: InkSparkle.splashFactory,
      popupMenuTheme: PopupMenuThemeData(color: surface2, textStyle: tt.bodyMedium?.copyWith(color: text)),
      tooltipTheme: TooltipThemeData(
        decoration:
            BoxDecoration(color: surface2, borderRadius: BorderRadius.circular(8), border: Border.all(color: border)),
        textStyle: tt.bodySmall?.copyWith(color: text),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: dark ? surface2 : text,
        contentTextStyle: tt.bodyMedium?.copyWith(color: dark ? text : bg),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: border)),
        enabledBorder:
            OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: border)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: accent, width: 1.4)),
        hintStyle: TextStyle(color: faint),
      ),
      textSelectionTheme: TextSelectionThemeData(cursorColor: accent, selectionColor: accent.withValues(alpha: .3)),
      // Switch: on = accent track + white thumb; off = neutral track with a visible outline and a muted thumb.
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.disabled)) return surface2.withValues(alpha: .5);
          return s.contains(WidgetState.selected) ? accent : surface2;
        }),
        thumbColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.disabled)) return faint.withValues(alpha: .5);
          return s.contains(WidgetState.selected) ? onAccent : muted;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.selected)) return Colors.transparent;
          return s.contains(WidgetState.disabled) ? border.withValues(alpha: .5) : border;
        }),
      ),
    );
  }

  static TextStyle mono(double size, {Color? color}) => GoogleFonts.jetBrainsMono(fontSize: size, color: color ?? text);
}

/// Sound tags: the button shows the Uzbek name, the text gets the model's tag.
/// Icons for the shared [eventNames].
const eventLabels = {
  '[pause]': ('Pauza', Icons.pause_circle_outline_rounded),
  '[breath]': ('Nafas', Icons.air_rounded),
  '[laugh]': ('Kulgi', Icons.sentiment_very_satisfied_rounded),
  '[sigh]': ("Xo'rsinish", Icons.sentiment_dissatisfied_rounded),
};
