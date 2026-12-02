import 'dart:math';

import 'package:flutter/material.dart' hide Text;

import 'i18n.dart';
import 'theme.dart';

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final Gradient? borderGradient;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.color, this.borderGradient});

  @override
  Widget build(BuildContext context) {
    watchSettings(context);
    final inner = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? G.surface,
        borderRadius: BorderRadius.circular(borderGradient != null ? 17 : 18),
        border: borderGradient == null ? Border.all(color: G.border) : null,
        boxShadow: G.dark
            ? null
            : [BoxShadow(color: Colors.black.withValues(alpha: .04), blurRadius: 16, offset: const Offset(0, 4))],
      ),
      child: child,
    );
    if (borderGradient == null) return inner;
    return Container(
      padding: const EdgeInsets.all(1.4),
      decoration: BoxDecoration(gradient: borderGradient, borderRadius: BorderRadius.circular(18)),
      child: inner,
    );
  }
}

class GradientButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool busy;
  final double height;
  const GradientButton({super.key, required this.label, this.icon, this.onPressed, this.busy = false, this.height = 48});

  @override
  State<GradientButton> createState() => _GradientButtonState();
}

class _GradientButtonState extends State<GradientButton> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    watchSettings(context);
    final enabled = widget.onPressed != null;
    final fg = enabled || widget.busy ? Colors.white : G.faint;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: widget.height,
          padding: const EdgeInsets.symmetric(horizontal: 22),
          decoration: BoxDecoration(
            gradient: enabled || widget.busy ? G.gradient : null,
            color: enabled || widget.busy ? null : G.surface2,
            border: enabled || widget.busy ? null : Border.all(color: G.border),
            borderRadius: BorderRadius.circular(14),
            boxShadow: enabled && _hover
                ? [BoxShadow(color: G.accent.withValues(alpha: .4), blurRadius: 24, offset: const Offset(0, 6))]
                : [],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.busy)
                const SizedBox(
                    width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              else if (widget.icon != null)
                Icon(widget.icon, size: 18, color: fg),
              if (widget.icon != null || widget.busy) const SizedBox(width: 10),
              Text(widget.label, style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: 14.5)),
            ],
          ),
        ),
      ),
    );
  }
}

class GhostButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color? color;
  const GhostButton({super.key, required this.label, this.icon, this.onPressed, this.color});

  @override
  Widget build(BuildContext context) {
    watchSettings(context);
    final c = onPressed == null ? G.faint : (color ?? G.text);
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 16, color: c),
      label: Text(label, style: TextStyle(color: c, fontWeight: FontWeight.w500)),
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: G.border),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: G.surface2,
      ),
    );
  }
}

/// The one selectable pill used across the app (roles, manners, settings, tags).
class Pill extends StatefulWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool dense;
  final String? tooltip;
  const Pill(this.label,
      {super.key, this.selected = false, this.onTap, this.icon, this.dense = false, this.tooltip});

  @override
  State<Pill> createState() => _PillState();
}

class _PillState extends State<Pill> {
  bool hover = false;
  @override
  Widget build(BuildContext context) {
    watchSettings(context);
    final enabled = widget.onTap != null;
    final sel = widget.selected;
    final fg = !enabled ? G.faint : (sel ? G.text : (hover ? G.text : G.muted));
    final pill = MouseRegion(
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 140),
          opacity: enabled ? 1 : .45,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: EdgeInsets.symmetric(horizontal: widget.dense ? 10 : 13, vertical: widget.dense ? 6 : 8),
            decoration: BoxDecoration(
              color: sel ? G.selBg : (hover && enabled ? G.hover : G.surface2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: sel ? G.accent : G.border, width: sel ? 1.4 : 1),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: widget.dense ? 14 : 16, color: sel ? G.accent : fg),
                SizedBox(width: widget.dense ? 5 : 7),
              ],
              Text(widget.label,
                  style: TextStyle(
                      fontSize: widget.dense ? 12.5 : 13,
                      color: fg,
                      fontWeight: sel ? FontWeight.w600 : FontWeight.w500)),
            ]),
          ),
        ),
      ),
    );
    return widget.tooltip == null ? pill : Tooltip(message: tr(widget.tooltip!), child: pill);
  }
}

/// Segmented control with the same selection rules as [Pill].
class Segmented<T> extends StatelessWidget {
  final List<(T, String, IconData?)> items;
  final T value;
  final ValueChanged<T>? onChanged;
  final bool expand;
  const Segmented({super.key, required this.items, required this.value, this.onChanged, this.expand = false});

  @override
  Widget build(BuildContext context) {
    watchSettings(context);
    final enabled = onChanged != null;
    Widget seg((T, String, IconData?) it) {
      final sel = it.$1 == value;
      final fg = !enabled ? G.faint : (sel ? G.text : G.muted);
      final child = MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          onTap: enabled ? () => onChanged!(it.$1) : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: sel ? (G.dark ? G.selBg : G.surface) : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: sel ? G.accent : Colors.transparent, width: 1.2),
              boxShadow: sel && !G.dark
                  ? [BoxShadow(color: Colors.black.withValues(alpha: .06), blurRadius: 6, offset: const Offset(0, 1))]
                  : null,
            ),
            child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              if (it.$3 != null) ...[Icon(it.$3, size: 15, color: sel ? G.accent : fg), const SizedBox(width: 6)],
              Flexible(
                child: Text(it.$2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12.5, color: fg, fontWeight: sel ? FontWeight.w600 : FontWeight.w500)),
              ),
            ]),
          ),
        ),
      );
      return expand ? Expanded(child: child) : child;
    }

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: enabled ? 1 : .45,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: G.surface2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: G.border),
        ),
        child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, children: [for (final it in items) seg(it)]),
      ),
    );
  }
}

class Tag extends StatelessWidget {
  final String text;
  final Color? color;
  final IconData? icon;
  const Tag(this.text, {super.key, this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    watchSettings(context);
    final c = color ?? G.accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: c.withValues(alpha: .35)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: c), const SizedBox(width: 5)],
        Text(text, style: TextStyle(color: c, fontSize: 11.5, fontWeight: FontWeight.w600, letterSpacing: .2)),
      ]),
    );
  }
}

class GradientText extends StatelessWidget {
  final String text;
  final TextStyle style;
  const GradientText(this.text, {super.key, required this.style});
  @override
  Widget build(BuildContext context) {
    watchSettings(context);
    return ShaderMask(
        shaderCallback: (r) => G.gradient.createShader(r),
        child: Text(text, style: style.copyWith(color: Colors.white)),
      );
  }
}

/// Live/static waveform from per-frame peak levels.
class Waveform extends StatelessWidget {
  final List<double> levels;
  final double height;
  const Waveform({super.key, required this.levels, this.height = 64});

  @override
  Widget build(BuildContext context) {
    watchSettings(context);
    return SizedBox(height: height, child: CustomPaint(painter: _WavePainter(levels, G.border), size: Size.infinite));
  }
}

class _WavePainter extends CustomPainter {
  final List<double> levels;
  final Color idleColor;
  _WavePainter(this.levels, this.idleColor);

  @override
  void paint(Canvas canvas, Size size) {
    const bar = 3.0, gap = 2.0;
    final n = (size.width / (bar + gap)).floor();
    if (n <= 0) return;
    final paint = Paint()
      ..shader = G.gradient.createShader(Offset.zero & size)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = bar;
    final idle = Paint()
      ..color = idleColor
      ..strokeCap = StrokeCap.round
      ..strokeWidth = bar;
    final src = levels.length > n ? levels.sublist(levels.length - n) : levels;
    for (var i = 0; i < n; i++) {
      final x = i * (bar + gap) + bar / 2;
      final has = i < src.length;
      final v = has ? min(1.0, pow(src[i] * 2.2, .7).toDouble()) : 0.0;
      final h = max(2.0, v * size.height * .9);
      canvas.drawLine(Offset(x, size.height / 2 - h / 2), Offset(x, size.height / 2 + h / 2), has ? paint : idle);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => true;
}

String fmtBytes(int b) {
  if (b >= 1e9) return '${(b / 1e9).toStringAsFixed(2)} GB';
  if (b >= 1e6) return '${(b / 1e6).toStringAsFixed(0)} MB';
  return '${(b / 1e3).toStringAsFixed(0)} KB';
}

String fmtDuration(double s) {
  final m = s ~/ 60, r = (s % 60).round();
  return m > 0 ? '$m:${r.toString().padLeft(2, '0')}' : '${s.toStringAsFixed(1)} s';
}

class SectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  const SectionTitle(this.title, {super.key, this.subtitle, this.trailing});
  @override
  Widget build(BuildContext context) {
    watchSettings(context);
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -.6)),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(subtitle!, style: TextStyle(color: G.muted, fontSize: 14)),
          ],
        ]),
      ),
      ?trailing,
    ]);
  }
}

class FieldLabel extends StatelessWidget {
  final String text;
  const FieldLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) {
    watchSettings(context);
    return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(tr(text).toUpperCase(),
            raw: true, style: TextStyle(color: G.faint, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1)),
      );
  }
}

/// Confirmation dialog; resolves to true only when the user confirms.
Future<bool> confirmDialog(BuildContext context,
    {required String title, required String message, String confirm = "O'chirish", bool danger = true}) async {
  final r = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: .45),
    builder: (context) => Dialog(
      backgroundColor: G.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: G.border)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: (danger ? G.danger : G.accent).withValues(alpha: .12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(danger ? Icons.delete_outline_rounded : Icons.help_outline_rounded,
                  color: danger ? G.danger : G.accent),
            ),
            const SizedBox(height: 16),
            Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: G.text)),
            const SizedBox(height: 8),
            Text(message, style: TextStyle(color: G.muted, fontSize: 14, height: 1.45)),
            const SizedBox(height: 22),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14)),
                child: Text('Bekor qilish', style: TextStyle(color: G.muted, fontWeight: FontWeight.w500)),
              ),
              const SizedBox(width: 8),
              FilledButton(
                autofocus: true,
                onPressed: () => Navigator.pop(context, true),
                style: FilledButton.styleFrom(
                  backgroundColor: danger ? G.danger : G.accent,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(confirm, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              ),
            ]),
          ]),
        ),
      ),
    ),
  );
  return r ?? false;
}

/// The Gapiring logo (assets/brand/logo.svg), drawn natively so no SVG package is needed.
class GapiringLogo extends StatelessWidget {
  final double size;
  final bool glow;
  const GapiringLogo({super.key, this.size = 34, this.glow = false});
  static const color = Color(0xFFFC6054);
  @override
  Widget build(BuildContext context) => Container(
        decoration: glow
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(size * 14 / 64),
                boxShadow: [BoxShadow(color: color.withValues(alpha: .45), blurRadius: size * .6)])
            : null,
        child: CustomPaint(size: Size.square(size), painter: _LogoPainter()),
      );
}

class _LogoPainter extends CustomPainter {
  static const _bars = [(17.0, 25.0, 14.0), (27.0, 16.0, 32.0), (37.0, 21.0, 22.0), (47.0, 27.0, 10.0)];
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 64;
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(14 * k)),
        Paint()..color = GapiringLogo.color);
    final white = Paint()..color = Colors.white;
    for (final (x, y, h) in _bars) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x * k, y * k, 6 * k, h * k), Radius.circular(3 * k)), white);
    }
  }

  @override
  bool shouldRepaint(_LogoPainter old) => false;
}
