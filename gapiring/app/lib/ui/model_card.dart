import 'package:flutter/material.dart' hide Text;

import '../app_state.dart';
import 'theme.dart';
import 'widgets.dart';
import 'i18n.dart';
import 'package:gapiring_core/native.dart';

Widget fitTag(Fit? f) => switch (f) {
      Fit.recommended => Tag('Tavsiya etiladi', color: G.ok, icon: Icons.verified_rounded),
      Fit.highPerformance => Tag('High performance', color: G.warn, icon: Icons.bolt_rounded),
      Fit.tooHeavy => Tag('Qurilma uchun og\'ir', color: G.danger, icon: Icons.warning_amber_rounded),
      Fit.ok => Tag('Yengilroq', color: G.accent2, icon: Icons.speed_rounded),
      null => SizedBox.shrink(),
    };

class ModelCard extends StatelessWidget {
  final AppState s;
  final ModelVariant v;
  final bool selected;
  final VoidCallback? onSelect;
  final bool manage;
  ModelCard({super.key, required this.s, required this.v, this.selected = false, this.onSelect, this.manage = false});

  @override
  Widget build(BuildContext context) {
    final fit = s.rec?.fit[v.id];
    final installed = s.store.isInstalled(v);
    final dl = s.downloads[v.id];
    final active = s.activeModelId == v.id;
    return MouseRegion(
      cursor: onSelect != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: onSelect,
        child: AnimatedContainer(
          duration: Duration(milliseconds: 180),
          child: Panel(
            borderGradient: selected || active ? G.gradient : null,
            color: selected ? G.surface2 : G.surface,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: v.tier == Tier.light ? null : G.gradient,
                    color: v.tier == Tier.light ? G.surface2 : null,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                      switch (v.tier) {
                        Tier.light => Icons.bolt_rounded,
                        Tier.balanced => Icons.graphic_eq_rounded,
                        Tier.high => Icons.diamond_rounded,
                      },
                      color: v.tier == Tier.light ? G.accent : Colors.white),
                ),
                SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(v.title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    SizedBox(height: 2),
                    Text('${v.params}M parametr · ${fmtBytes(v.totalBytes)}',
                        style: TextStyle(color: G.muted, fontSize: 12.5)),
                  ]),
                ),
                fitTag(fit),
              ]),
              SizedBox(height: 14),
              Text(v.subtitle, style: TextStyle(color: G.muted, fontSize: 13.5, height: 1.4)),
              SizedBox(height: 16),
              Row(children: [
                _Metric('Sifat', v.quality / 5),
                SizedBox(width: 18),
                _Metric('Tezlik', (v.speed / 10).clamp(0, 1)),
                SizedBox(width: 18),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('RAM', style: TextStyle(color: G.faint, fontSize: 11.5)),
                    SizedBox(height: 6),
                    Text('~${v.peakRamMb >= 1000 ? '${(v.peakRamMb / 1024).toStringAsFixed(1)} GB' : '${v.peakRamMb} MB'}',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ]),
              if (dl != null) ...[
                SizedBox(height: 16),
                _DownloadBar(dl: dl, onCancel: () => s.cancelDownload(v), onRetry: () => s.download(v)),
              ] else if (manage) ...[
                SizedBox(height: 16),
                Row(children: [
                  if (installed && active)
                    Tag('Faol', color: G.ok, icon: Icons.check_circle_rounded)
                  else if (installed)
                    GhostButton(label: 'Faollashtirish', icon: Icons.play_arrow_rounded, onPressed: () => s.loadModel(v.id))
                  else
                    GradientButton(
                        label: 'Yuklab olish · ${fmtBytes(v.totalBytes)}',
                        icon: Icons.download_rounded,
                        height: 40,
                        onPressed: () => s.download(v)),
                  Spacer(),
                  if (installed)
                    IconButton(
                      tooltip: tr('O\'chirish'),
                      onPressed: () => s.deleteModel(v),
                      icon: Icon(Icons.delete_outline_rounded, color: G.muted),
                    ),
                ]),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final double value;
  _Metric(this.label, this.value);
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 90,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(color: G.faint, fontSize: 11.5)),
        SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: Stack(children: [
            Container(height: 5, color: G.border),
            FractionallySizedBox(
              widthFactor: value,
              child: Container(height: 5, decoration: BoxDecoration(gradient: G.gradient)),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _DownloadBar extends StatelessWidget {
  final DownloadState dl;
  final VoidCallback onCancel, onRetry;
  _DownloadBar({required this.dl, required this.onCancel, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final p = dl.progress;
    if (dl.error != null) {
      return Row(children: [
        Icon(Icons.error_outline_rounded, color: G.danger, size: 18),
        SizedBox(width: 8),
        Expanded(child: Text(dl.error!, style: TextStyle(color: G.danger, fontSize: 12.5), maxLines: 2)),
        GhostButton(label: 'Qayta urinish', icon: Icons.refresh_rounded, onPressed: onRetry),
      ]);
    }
    final frac = p?.fraction ?? 0;
    final speed = p == null ? '' : '${fmtBytes(p.bytesPerSec.round())}/s';
    final eta = p == null || p.bytesPerSec <= 0 ? '' : _eta((p.total - p.received) / p.bytesPerSec);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Stack(children: [
          Container(height: 8, color: G.border),
          AnimatedFractionallySizedBox(
            duration: Duration(milliseconds: 200),
            widthFactor: frac,
            child: Container(height: 8, decoration: BoxDecoration(gradient: G.gradient)),
          ),
        ]),
      ),
      SizedBox(height: 10),
      Row(children: [
        Text('${(frac * 100).toStringAsFixed(0)}%', style: TextStyle(fontWeight: FontWeight.w700)),
        SizedBox(width: 10),
        Expanded(
          child: Text(
            p == null ? 'Ulanmoqda…' : '${fmtBytes(p.received)} / ${fmtBytes(p.total)} · $speed · $eta',
            style: TextStyle(color: G.muted, fontSize: 12.5),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        TextButton(onPressed: onCancel, child: Text('Bekor qilish', style: TextStyle(color: G.muted))),
      ]),
    ]);
  }

  String _eta(double s) {
    if (s < 60) return '${s.round()} s qoldi';
    return '${(s / 60).ceil()} daqiqa qoldi';
  }
}
