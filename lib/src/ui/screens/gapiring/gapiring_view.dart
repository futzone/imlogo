import 'dart:async';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:dication/src/core/config/app_device.dart';
import 'package:dication/src/core/constants/app_constants.dart';
import 'package:dication/src/core/gapiring/gapiring_service.dart';
import 'package:dication/src/core/theme/app_theme.dart';
import 'package:dication/src/core/translit/translit.dart';
import 'package:dication/src/ui/screens/gapiring/install_guide.dart';
import 'package:dication/src/ui/widgets/app_buttons.dart';
import 'package:dication/src/ui/widgets/app_card.dart';
import 'package:dication/src/ui/widgets/app_ui.dart';
import 'package:dication/src/ui/widgets/hovered_widget.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:gapiring_core/gapiring_core.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// gapiring_core'dagi yozuvlar (model tavsifi, uslub nomlari) amaldagi lotinda — imlogo'da yangi alifboda körsatiladi.
String _y(String latin) => transliterate(latin, Alphabet.lotin, Alphabet.yangi, const {}, plainApostrophe: true);

const _webStudio = '${AppConstants.website}/app/gapiring';
const _guide = '${AppConstants.docs}/gapiring';

const _samples = [
  "Assalomu alaykum! Bugun 2-dekabr, soat 10:30 da yiğilişimiz boşlanadi.",
  "Ertak: bir bor ekan, bir yöq ekan, qadim zamonda bir dono çol yaşagan ekan.",
  'Салом! Бу матн кирилл ёзувида, Gapiring уни ҳам ўқий олади.',
];

/// "Gapiring" bölimi: matnni ovozga aylantiriş (qurilmada), ilovalarni yuklab oliş va qöllanma.
class GapiringView extends StatefulWidget {
  /// Testlarda soxta xizmat berish uçun; odatda [GapiringService.instance].
  final GapiringServiceBase? service;
  const GapiringView({super.key, this.service});

  @override
  State<GapiringView> createState() => _GapiringViewState();
}

class _GapiringViewState extends State<GapiringView> {
  late final GapiringServiceBase _svc = widget.service ?? GapiringService.instance;

  @override
  void initState() {
    super.initState();
    _svc.addListener(_changed);
    _svc.init();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _svc.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SectionScroll(
      maxWidth: 1100,
      children: [
        const PageHeading(
          title: 'Gapiring',
          subtitle: "Matnni tabiiy özbekça ovozga aylantiring. Model qurilmangizning özida işlaydi — internetsiz va bepul.",
        ),
        const SizedBox(height: 20),
        if (!_svc.supported)
          const _WebNotice()
        else if (!_svc.ready)
          _ModelSetup(svc: _svc)
        else
          _Studio(svc: _svc),
        const SizedBox(height: 24),
        const _Downloads(),
        const SizedBox(height: 24),
        const _Guide(),
        const SizedBox(height: 16),
        Text(
          "Gapiring by Gapi, an adaptation of Kyutai Pocket TTS (CC BY 4.0). Gapi jamoasining ruxsati bilan qilingan mustaqil, notijorat ilova.",
          style: AppText.body(12, color: AppColors.muted),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- web

class _WebNotice extends StatelessWidget {
  const _WebNotice();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Brauzerda işlatiş', style: AppText.heading(18)),
          const SizedBox(height: 8),
          Text(
            "Brauzer uçun Gapiring saytimizda WebAssembly (WASM) orqali işlaydi: model bir marta yuklanadi va keyin brauzerning özida ovoz yaratadi.",
            style: AppText.body(14, color: AppColors.muted),
          ),
          const SizedBox(height: 14),
          AppButton(
            label: 'Brauzerda oçiş',
            icon: Icons.open_in_new,
            onPressed: () => launchUrlString(_webStudio, mode: LaunchMode.externalApplication),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- model

class _ModelSetup extends StatelessWidget {
  final GapiringServiceBase svc;
  const _ModelSetup({required this.svc});

  @override
  Widget build(BuildContext context) {
    final rec = svc.recommendation;
    if (rec == null && svc.error != null) {
      return AppCard(child: _ErrorText(svc.error!));
    }
    if (rec == null || svc.loadingModel) {
      return AppCard(
        child: Row(children: [
          const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
          const SizedBox(width: 14),
          Expanded(
            child: Text(svc.loadingModel ? 'Model işga tuşirilmoqda…' : 'Qurilma tekşirilmoqda…', style: AppText.body(15)),
          ),
        ]),
      );
    }
    final others = catalog.where((v) => v != rec.recommended).toList();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ovoz modelini örnating', style: AppText.heading(20)),
          const SizedBox(height: 6),
          Text(_y(rec.reason), style: AppText.body(14, color: AppColors.muted)),
          const SizedBox(height: 16),
          _ModelTile(svc: svc, v: rec.recommended, fit: Fit.recommended),
          const SizedBox(height: 10),
          for (final v in others) ...[
            _ModelTile(svc: svc, v: v, fit: rec.fit[v.id] ?? Fit.ok),
            const SizedBox(height: 10),
          ],
          if (svc.error != null) _ErrorText(svc.error!),
        ],
      ),
    );
  }
}

class _ModelTile extends StatelessWidget {
  final GapiringServiceBase svc;
  final ModelVariant v;
  final Fit fit;
  const _ModelTile({required this.svc, required this.v, required this.fit});

  @override
  Widget build(BuildContext context) {
    final downloading = svc.downloadingId == v.id;
    final installed = svc.installed.contains(v);
    final busy = svc.downloadingId != null;
    final (badge, badgeColor) = switch (fit) {
      Fit.recommended => ('Tavsiya etiladi', AppColors.success),
      Fit.highPerformance => ('Yuqori unumdorlik', AppColors.primary),
      Fit.tooHeavy => ('Qurilma uçun oğir', AppColors.error),
      Fit.ok => ('Mos', AppColors.muted),
    };
    final highlighted = fit == Fit.recommended;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: highlighted ? AppColors.primary.withValues(alpha: 0.05) : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: highlighted ? AppColors.primary.withValues(alpha: 0.45) : AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(v.title, style: AppText.heading(16)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(badge, style: AppText.body(11.5, weight: FontWeight.w600, color: badgeColor)),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    Text('${_y(v.subtitle)} · ${_mb(v.totalBytes)}', style: AppText.body(13, color: AppColors.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (installed)
                SmallButton(label: 'Işlatiş', icon: Icons.play_arrow, onPressed: () => svc.use(v))
              else if (downloading)
                SmallButton(label: 'Töxtatiş', icon: Icons.close, outline: true, onPressed: svc.cancelDownload)
              else
                SmallButton(
                  label: 'Yuklab oliş',
                  icon: Icons.download,
                  outline: !highlighted,
                  onPressed: busy || fit == Fit.tooHeavy ? null : () => svc.download(v),
                ),
            ],
          ),
          if (downloading) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: svc.downloadProgress,
                minHeight: 6,
                backgroundColor: AppColors.line,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${((svc.downloadProgress ?? 0) * 100).toStringAsFixed(0)}% · ${_mb(svc.downloadSpeed.round())}/s',
              style: AppText.mono(12, color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }
}

String _mb(int bytes) => bytes >= 1e9 ? '${(bytes / 1e9).toStringAsFixed(2)} GB' : '${(bytes / 1e6).toStringAsFixed(0)} MB';

class _ErrorText extends StatelessWidget {
  final String text;
  const _ErrorText(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(text, style: AppText.body(13, color: AppColors.error)),
      );
}

// ---------------------------------------------------------------- studio

class _Studio extends StatefulWidget {
  final GapiringServiceBase svc;
  const _Studio({required this.svc});

  @override
  State<_Studio> createState() => _StudioState();
}

class _StudioState extends State<_Studio> {
  final _text = TextEditingController(text: _samples.first);
  final _focus = FocusNode();
  final _player = AudioPlayer();
  String _voice = 'f1';
  String _role = 'assistant';
  String? _manner;
  String _pace = 'normal';

  GapiringServiceBase get svc => widget.svc;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _player.dispose();
    super.dispose();
  }

  void _insert(String tag) {
    final t = _text.text;
    final sel = _text.selection;
    final start = sel.isValid ? sel.start : t.length;
    final end = sel.isValid ? sel.end : t.length;
    final before = start > 0 && t[start - 1] != ' ' ? ' ' : '';
    final after = end < t.length && t[end] != ' ' ? ' ' : '';
    final ins = '$before$tag$after';
    _text.value = TextEditingValue(
      text: t.replaceRange(start, end, ins),
      selection: TextSelection.collapsed(offset: start + ins.length),
    );
    _focus.requestFocus();
  }

  List<String> get _manners => roleManners[_role] ?? const ['neutral'];

  bool get _paceAllowed {
    final m = _manner ?? _manners.first;
    final p = paceManners[_role];
    return p != null && (p['slow']?.contains(m) ?? false);
  }

  Future<void> _generate() async {
    final clip = await svc.speak(
      _text.text,
      SpeakOptions(voice: _voice, role: _role, manner: _manner, pace: _paceAllowed && _pace != 'normal' ? _pace : null),
    );
    if (clip?.path != null && mounted) {
      await _player.stop();
      await _player.play(DeviceFileSource(clip!.path!));
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = !context.isMobile;
    final editor = AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: TextField(
              controller: _text,
              focusNode: _focus,
              minLines: wide ? 8 : 5,
              maxLines: 14,
              maxLength: 3000,
              style: AppText.body(16, height: 1.6),
              decoration: InputDecoration(
                border: InputBorder.none,
                counterText: '',
                hintText: "Matnni yozing… Raqamlar, sanalar va kirill yozuvi avtomatik ravişda öqiladi.",
                hintStyle: AppText.body(16, color: AppColors.muted.withValues(alpha: 0.6)),
              ),
            ),
          ),
          Container(height: 1, color: AppColors.line),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final e in eventNames.entries)
                      _Chip(label: _y(e.value), icon: _eventIcons[e.key], onTap: () => _insert(e.key)),
                  ]),
                ),
                Text('${_text.text.length} belgi', style: AppText.mono(12, color: AppColors.muted)),
              ],
            ),
          ),
        ],
      ),
    );

    final controls = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('OVOZ', style: AppText.label()),
          const SizedBox(height: 8),
          Segmented<String>(
            options: {for (final v in voiceLabels.entries) v.key: v.value},
            value: _voice,
            expand: true,
            onChanged: (v) => setState(() => _voice = v),
          ),
          const SizedBox(height: 16),
          Text('ROL', style: AppText.label()),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final r in roleManners.keys)
              _Chip(
                label: _y(roleLabels[r] ?? r),
                selected: r == _role,
                onTap: () => setState(() {
                  _role = r;
                  if (!_manners.contains(_manner)) _manner = null;
                }),
              ),
          ]),
          const SizedBox(height: 16),
          Text('USLUB', style: AppText.label()),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final m in _manners)
              _Chip(
                label: _y(mannerLabels[m] ?? m),
                selected: m == (_manner ?? _manners.first),
                onTap: () => setState(() => _manner = m),
              ),
          ]),
          const SizedBox(height: 16),
          Text('TEMP', style: AppText.label()),
          const SizedBox(height: 8),
          Opacity(
            opacity: _paceAllowed ? 1 : 0.45,
            child: IgnorePointer(
              ignoring: !_paceAllowed,
              child: Segmented<String>(
                options: const {'slow': 'Sekin', 'normal': 'Oddiy', 'fast': 'Tez'},
                value: _paceAllowed ? _pace : 'normal',
                expand: true,
                onChanged: (v) => setState(() => _pace = v),
              ),
            ),
          ),
        ],
      ),
    );

    final action = Row(
      children: [
        Expanded(
          child: AppButton(
            label: svc.generating ? 'Yaratilmoqda…' : 'Ovozga aylantiriş',
            icon: Icons.graphic_eq,
            expand: true,
            onPressed: svc.generating || _text.text.trim().isEmpty ? null : _generate,
          ),
        ),
        if (svc.generating) ...[
          const SizedBox(width: 10),
          AppButton(label: 'Töxtatiş', icon: Icons.stop, variant: AppButtonVariant.outline, onPressed: svc.stop),
        ],
      ],
    );

    final samples = Wrap(spacing: 6, runSpacing: 6, children: [
      Text('Namunalar:', style: AppText.body(13, color: AppColors.muted)),
      for (var i = 0; i < _samples.length; i++)
        _Chip(label: 'Namuna ${i + 1}', onTap: () => _text.text = _samples[i]),
    ]);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  editor,
                  const SizedBox(height: 10),
                  samples,
                  const SizedBox(height: 14),
                  action,
                ]),
              ),
              const SizedBox(width: 16),
              Expanded(flex: 2, child: controls),
            ],
          )
        else ...[
          editor,
          const SizedBox(height: 10),
          samples,
          const SizedBox(height: 14),
          controls,
          const SizedBox(height: 14),
          action,
        ],
        if (svc.error != null) _ErrorText(svc.error!),
        if (svc.clips.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('YARATILGAN AUDIOLAR', style: AppText.label()),
          const SizedBox(height: 10),
          for (final c in svc.clips)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ClipCard(key: ValueKey(c.at), clip: c, player: _player, onRemove: () => svc.removeClip(c)),
            ),
        ],
        const SizedBox(height: 6),
        Row(children: [
          Icon(Icons.memory, size: 16, color: AppColors.muted),
          const SizedBox(width: 6),
          Expanded(
            child: Text('Faol model: ${svc.active?.title ?? '—'}', style: AppText.body(13, color: AppColors.muted)),
          ),
          if (svc.recommendation != null)
            TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => Padding(
                  padding: const EdgeInsets.all(12),
                  child: ListenableBuilder(
                    listenable: svc,
                    builder: (_, __) => _ModelSetup(svc: svc),
                  ),
                ),
              ),
              child: Text('Modelni almaştiriş', style: AppText.body(13, weight: FontWeight.w600, color: AppColors.primary)),
            ),
        ]),
      ],
    );
  }
}

const _eventIcons = {
  '[pause]': Icons.pause_circle_outline,
  '[breath]': Icons.air,
  '[laugh]': Icons.sentiment_very_satisfied_outlined,
  '[sigh]': Icons.sentiment_dissatisfied_outlined,
};

/// Tanlanadigan "pill": tanlangan — gradient fon va oq yozuv, tanlanmagan — oç fon, kulrang yozuv.
class _Chip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;
  const _Chip({required this.label, required this.onTap, this.icon, this.selected = false});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: HoveredWidget(
        onPressed: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        builder: (hovered) {
          final fg = selected ? Colors.white : (hovered ? AppColors.primary : AppColors.foreground);
          return AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              gradient: selected ? AppColors.brandGradient : null,
              color: selected ? null : (hovered ? AppColors.primary.withValues(alpha: 0.06) : AppColors.surface),
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: selected ? Colors.transparent : AppColors.line),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: 16, color: selected ? Colors.white : AppColors.primary), const SizedBox(width: 6)],
              Text(label, style: AppText.body(13, weight: selected ? FontWeight.w600 : FontWeight.w500, color: fg, height: 1.2)),
            ]),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- player

/// Telegramdagi kabi: tölqin ijro bilan töladi, bosib yoki surib oldinga/orqaga ötiladi.
class _ClipCard extends StatefulWidget {
  final GapiringClip clip;
  final AudioPlayer player;
  final VoidCallback onRemove;
  const _ClipCard({super.key, required this.clip, required this.player, required this.onRemove});

  @override
  State<_ClipCard> createState() => _ClipCardState();
}

class _ClipCardState extends State<_ClipCard> with SingleTickerProviderStateMixin {
  late final List<double> _peaks = _computePeaks(widget.clip.wav);
  late final Ticker _ticker;
  final _subs = <StreamSubscription<dynamic>>[];
  String? _current; // pleyerda hozir qaysi fayl
  bool _playing = false;
  Duration _pos = Duration.zero;
  DateTime _posAt = DateTime.now();
  double? _drag;

  AudioPlayer get p => widget.player;
  bool get _mine => _current == widget.clip.path;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) => setState(() {}));
    _subs.add(p.onPlayerStateChanged.listen((s) {
      final src = p.source;
      _current = src is DeviceFileSource ? src.path : null;
      _playing = _mine && s == PlayerState.playing;
      if (s == PlayerState.completed && _mine) _pos = Duration.zero;
      if (_playing && !_ticker.isActive) {
        _ticker.start();
      } else if (!_playing && _ticker.isActive) {
        _ticker.stop();
      }
      if (mounted) setState(() {});
    }));
    _subs.add(p.onPositionChanged.listen((d) {
      if (!_mine) return;
      _pos = d;
      _posAt = DateTime.now();
    }));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _ticker.dispose();
    super.dispose();
  }

  double get _progress {
    if (_drag != null) return _drag!;
    if (!_mine) return 0;
    var s = _pos.inMilliseconds / 1000;
    if (_playing) s += DateTime.now().difference(_posAt).inMilliseconds / 1000;
    return (s / widget.clip.seconds).clamp(0.0, 1.0);
  }

  Future<void> _toggle() async {
    if (_mine && _playing) return p.pause();
    if (_mine && p.state == PlayerState.paused) return p.resume();
    await p.stop();
    await p.play(DeviceFileSource(widget.clip.path!));
  }

  Future<void> _seek(double f) async {
    final to = Duration(milliseconds: (f * widget.clip.seconds * 1000).round());
    _pos = to;
    _posAt = DateTime.now();
    if (_mine) {
      await p.seek(to);
    } else {
      await p.stop();
      await p.play(DeviceFileSource(widget.clip.path!), position: to);
    }
  }

  String _fmt(double s) => '${s ~/ 60}:${(s.round() % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final prog = _progress;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(widget.clip.text, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.body(14)),
            ),
            if (!kIsWeb && widget.clip.path != null)
              AppIconButton(
                icon: Icons.folder_open,
                tooltip: 'Faylni oçiş',
                onPressed: () => launchUrlString(Uri.file(widget.clip.path!).toString()),
              ),
            AppIconButton(icon: Icons.delete_outline, tooltip: "Öçiriş", onPressed: widget.onRemove),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            HoveredWidget(
              onPressed: _toggle,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              builder: (_) => Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(gradient: AppColors.brandGradient, shape: BoxShape.circle),
                child: Icon(_playing ? Icons.pause : Icons.play_arrow, color: Colors.white),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: LayoutBuilder(builder: (context, c) {
                double frac(Offset o) => (o.dx / c.maxWidth).clamp(0.0, 1.0);
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => _seek(frac(d.localPosition)),
                  onHorizontalDragStart: (d) => setState(() => _drag = frac(d.localPosition)),
                  onHorizontalDragUpdate: (d) => setState(() => _drag = frac(d.localPosition)),
                  onHorizontalDragEnd: (_) {
                    final f = _drag ?? 0;
                    setState(() => _drag = null);
                    _seek(f);
                  },
                  child: SizedBox(
                    height: 34,
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _WavePainter(_peaks, prog, _drag != null),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 42,
              child: Text(
                _mine || _drag != null ? _fmt(prog * widget.clip.seconds) : _fmt(widget.clip.seconds),
                textAlign: TextAlign.right,
                style: AppText.mono(12, color: _mine ? AppColors.primary : AppColors.muted),
              ),
            ),
            const SizedBox(width: 6),
          ]),
        ],
      ),
    );
  }
}

List<double> _computePeaks(Uint8List wav, {int bins = 160}) {
  if (wav.length <= 44) return List.filled(bins, 0);
  final data = ByteData.sublistView(wav, 44);
  final n = data.lengthInBytes ~/ 2;
  final out = List<double>.filled(bins, 0);
  for (var b = 0; b < bins; b++) {
    final s = b * n ~/ bins, e = (b + 1) * n ~/ bins;
    var sum = 0.0;
    for (var i = s; i < e; i++) {
      final v = data.getInt16(i * 2, Endian.little) / 32768.0;
      sum += v * v;
    }
    out[b] = e > s ? sqrt(sum / (e - s)) : 0;
  }
  final mx = out.fold<double>(0, max);
  return mx == 0 ? out : [for (final v in out) v / mx];
}

class _WavePainter extends CustomPainter {
  final List<double> peaks;
  final double progress;
  final bool dragging;
  _WavePainter(this.peaks, this.progress, this.dragging);

  @override
  void paint(Canvas canvas, Size size) {
    const bar = 3.0, gap = 2.0;
    final n = max(1, ((size.width + gap) / (bar + gap)).floor());
    final step = (size.width - bar) / max(1, n - 1);
    final split = progress * size.width;
    final played = Paint()
      ..color = AppColors.primary
      ..strokeWidth = bar
      ..strokeCap = StrokeCap.round;
    final rest = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.2)
      ..strokeWidth = bar
      ..strokeCap = StrokeCap.round;
    final mid = size.height / 2;
    for (var i = 0; i < n; i++) {
      final a = i * peaks.length ~/ n, b = max(a + 1, (i + 1) * peaks.length ~/ n);
      var v = 0.0;
      for (var k = a; k < b && k < peaks.length; k++) {
        v = max(v, peaks[k]);
      }
      final h = max(3.0, pow(v, .8) * (size.height - 2));
      final x = i * step + bar / 2;
      canvas.drawLine(Offset(x, mid - h / 2 + 1.5), Offset(x, mid + h / 2 - 1.5), x <= split ? played : rest);
    }
    if (dragging) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(split, mid), width: 2, height: size.height), const Radius.circular(1)),
        Paint()..color = AppColors.primary,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter o) => true;
}

// ---------------------------------------------------------------- downloads

class _Downloads extends StatelessWidget {
  const _Downloads();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Gapiring ilovasi', style: AppText.heading(20)),
          const SizedBox(height: 6),
          Text(
            "Alohida ilova: tarix, katta modellar (Large, Large Pro) va AI agentlar uçun MCP server (Claude, Cursor, Codex…). Bepul.",
            style: AppText.body(14, color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(builder: (context, c) {
            final cols = c.maxWidth > 700 ? 3 : 1;
            final w = (c.maxWidth - (cols - 1) * 12) / cols;
            return Wrap(spacing: 12, runSpacing: 12, children: [
              for (final p in GapiringPlatform.values) SizedBox(width: w, child: _PlatformButton(p: p)),
            ]);
          }),
          const SizedBox(height: 14),
          const NoticeCard(
            icon: Icons.shield_outlined,
            text: "Ilovalar hali raqamli imzo bilan imzolanmagan: Windows «SmartScreen» ogohlantiriş beradi, macOS esa birinçi oçilişda bloklaydi. "
                "Yuklab oliş tugmasini bossangiz, buni qanday ötişni qadamma-qadam körsatamiz.",
          ),
        ],
      ),
    );
  }
}

class _PlatformButton extends StatelessWidget {
  final GapiringPlatform p;
  const _PlatformButton({required this.p});

  @override
  Widget build(BuildContext context) {
    return HoveredWidget(
      onPressed: () => downloadGapiring(context, p),
      borderRadius: BorderRadius.circular(AppRadius.input),
      builder: (hovered) => AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: hovered ? AppColors.primary.withValues(alpha: 0.06) : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.input),
          border: Border.all(color: hovered ? AppColors.primary.withValues(alpha: 0.5) : AppColors.line),
        ),
        child: Row(children: [
          Icon(p.icon, size: 28, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p.title} uçun', style: AppText.body(15, weight: FontWeight.w600)),
              Text(p.note, style: AppText.body(12, color: AppColors.muted)),
            ]),
          ),
          Icon(Icons.download, color: hovered ? AppColors.primary : AppColors.muted),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- guide

class _Guide extends StatelessWidget {
  const _Guide();

  static const _items = [
    (
      'Qanday işlataman?',
      "Matnni yozing yoki joylang, ovoz (Malika yoki Jasur), rol va uslubni tanlang, «Ovozga aylantiriş» ni bosing. "
          "Pauza, Nafas, Kulgi, Xörsiniş tugmalari matnga [pause], [breath], [laugh], [sigh] teglarini qöşadi — model ularni ovozda ijro etadi."
    ),
    (
      'Raqamlar va kirill yozuvi',
      "Raqamlar, sanalar (12.03.2026), vaqt (14:30), telefon raqamlari, foiz, pul va qisqartmalar avtomatik söz bilan öqiladi. "
          "Kirill, amaldagi lotin va yangi alifbodagi matn ham tuşuniladi."
    ),
    (
      'Qaysi model?',
      "Edge (118 MB) — har qanday telefon va kompyuter uçun. Large (346 MB) — sifatliroq, 6 GB+ RAM li kompyuterlar uçun. "
          "Large Pro (1.3 GB) — eng yuqori sifat, kuçli kompyuterlar uçun. Ilova qurilmangizga mosini özi tavsiya qiladi."
    ),
    (
      'AI agentlarni ulaş (MCP)',
      "Kompyuterdagi Gapiring ilovasi oçiq turganda http://127.0.0.1:8765/mcp manzilida MCP server işlaydi. "
          "Claude Code uçun: claude mcp add --transport http gapiring http://127.0.0.1:8765/mcp"
    ),
    (
      'Maxfiylik',
      "Matn va audio hec qayerga yuborilmaydi: model qurilmaning özida işlaydi. Internet faqat modelni bir marta yuklab oliş uçun kerak."
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text("Qöllanma", style: AppText.heading(20))),
            SmallButton(
              label: "Töliq qöllanma",
              icon: Icons.menu_book_outlined,
              outline: true,
              onPressed: () => launchUrlString(_guide, mode: LaunchMode.externalApplication),
            ),
          ]),
          const SizedBox(height: 6),
          for (final (q, a) in _items)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 12),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                iconColor: AppColors.primary,
                title: Text(q, style: AppText.body(15, weight: FontWeight.w600)),
                children: [SelectableText(a, style: AppText.body(14, color: AppColors.muted))],
              ),
            ),
        ],
      ),
    );
  }
}
