// Telegram-style voice player: play/pause, a waveform that fills as it plays, tap or swipe on it to seek.
import 'dart:math';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/scheduler.dart';

import '../app_state.dart';
import 'i18n.dart';
import 'theme.dart';

class AudioWave extends StatefulWidget {
  final AppState s;
  final String path;
  final double seconds;
  final double height;
  const AudioWave({super.key, required this.s, required this.path, required this.seconds, this.height = 34});

  @override
  State<AudioWave> createState() => _AudioWaveState();
}

class _AudioWaveState extends State<AudioWave> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) => setState(() {}));
  late Future<List<double>> _peaks = widget.s.peaksOf(widget.path);
  double? _drag; // 0..1 while the finger is on the wave

  AppState get s => widget.s;
  bool get _loaded => s.playingPath == widget.path;
  bool get _playing => _loaded && !s.paused;

  @override
  void initState() {
    super.initState();
    s.position.addListener(_onPos);
    s.addListener(_onState);
    _onState();
  }

  @override
  void didUpdateWidget(AudioWave old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _peaks = s.peaksOf(widget.path);
  }

  void _onPos() {
    if (_loaded && !_ticker.isActive) setState(() {});
  }

  void _onState() {
    // the ticker interpolates between the player's position events so the fill moves smoothly
    if (_playing && !_ticker.isActive) {
      _ticker.start();
    } else if (!_playing && _ticker.isActive) {
      _ticker.stop();
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    s.position.removeListener(_onPos);
    s.removeListener(_onState);
    _ticker.dispose();
    super.dispose();
  }

  double get _total {
    final d = s.duration.value.inMilliseconds / 1000;
    return _loaded && d > 0 ? d : widget.seconds;
  }

  double get _progress {
    if (_drag != null) return _drag!;
    if (!_loaded) return 0;
    var pos = s.position.value.inMilliseconds / 1000;
    if (_playing) pos += DateTime.now().difference(s.positionAt).inMilliseconds / 1000;
    return _total <= 0 ? 0 : (pos / _total).clamp(0.0, 1.0);
  }

  void _seek(double frac) => s.seekTo(widget.path, Duration(milliseconds: (frac.clamp(0.0, 1.0) * _total * 1000).round()));

  String _fmt(double secs) {
    final t = secs.round();
    return '${t ~/ 60}:${(t % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    watchSettings(context);
    final p = _progress;
    final showElapsed = _loaded || _drag != null;
    return Row(children: [
      _PlayButton(playing: _playing, onTap: () => s.togglePlay(widget.path)),
      const SizedBox(width: 12),
      Expanded(
        child: LayoutBuilder(builder: (context, c) {
          double frac(Offset local) => (local.dx / c.maxWidth).clamp(0.0, 1.0);
          return MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _seek(frac(d.localPosition)),
              onHorizontalDragStart: (d) => setState(() => _drag = frac(d.localPosition)),
              onHorizontalDragUpdate: (d) => setState(() => _drag = frac(d.localPosition)),
              onHorizontalDragEnd: (_) {
                final f = _drag ?? 0;
                setState(() => _drag = null);
                _seek(f);
              },
              onHorizontalDragCancel: () => setState(() => _drag = null),
              child: FutureBuilder<List<double>>(
                future: _peaks,
                builder: (context, snap) => SizedBox(
                  height: widget.height,
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _WavePainter(
                      peaks: snap.data ?? const [],
                      progress: p,
                      played: G.accent,
                      rest: G.dark ? const Color(0xFF3A3A47) : const Color(0xFFCFCFDB),
                      dragging: _drag != null,
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
      const SizedBox(width: 12),
      SizedBox(
        width: 44,
        child: Text(showElapsed ? _fmt(p * _total) : _fmt(widget.seconds),
            raw: true,
            textAlign: TextAlign.right,
            style: G.mono(12, color: showElapsed ? G.accent : G.muted)),
      ),
    ]);
  }
}

class _PlayButton extends StatelessWidget {
  final bool playing;
  final VoidCallback onTap;
  const _PlayButton({required this.playing, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: G.accent,
            boxShadow: playing ? [BoxShadow(color: G.accent.withValues(alpha: .45), blurRadius: 14)] : null,
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 140),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                key: ValueKey(playing), color: Colors.white, size: 24),
          ),
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  final List<double> peaks;
  final double progress;
  final Color played, rest;
  final bool dragging;
  _WavePainter({required this.peaks, required this.progress, required this.played, required this.rest, required this.dragging});

  @override
  void paint(Canvas canvas, Size size) {
    const bar = 3.0, gap = 2.0;
    final n = max(1, ((size.width + gap) / (bar + gap)).floor());
    final step = (size.width - bar) / max(1, n - 1);
    final splitX = progress * size.width;
    final pPlayed = Paint()
      ..color = played
      ..strokeCap = StrokeCap.round
      ..strokeWidth = bar;
    final pRest = Paint()
      ..color = rest
      ..strokeCap = StrokeCap.round
      ..strokeWidth = bar;
    final mid = size.height / 2;
    for (var i = 0; i < n; i++) {
      double v;
      if (peaks.isEmpty) {
        v = .08;
      } else {
        // max of the peaks that fall into this bar
        final a = i * peaks.length ~/ n, b = max(a + 1, (i + 1) * peaks.length ~/ n);
        v = 0;
        for (var k = a; k < b && k < peaks.length; k++) {
          v = max(v, peaks[k]);
        }
      }
      final h = max(3.0, pow(v, .8) * (size.height - 2));
      final x = i * step + bar / 2;
      canvas.drawLine(Offset(x, mid - h / 2 + 1.5), Offset(x, mid + h / 2 - 1.5), x <= splitX ? pPlayed : pRest);
    }
    if (dragging) {
      final thumb = Paint()..color = played;
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(splitX, mid), width: 2, height: size.height), const Radius.circular(1)),
          thumb);
    }
  }

  @override
  bool shouldRepaint(_WavePainter o) => true;
}
