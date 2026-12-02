import 'package:flutter/material.dart' hide Text;

import '../app_state.dart';
import 'model_card.dart';
import 'theme.dart';
import 'widgets.dart';
import 'i18n.dart';
import 'package:gapiring_core/native.dart';

class Onboarding extends StatefulWidget {
  final AppState s;
  Onboarding({super.key, required this.s});
  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  int step = 0;
  String? chosen;

  AppState get s => widget.s;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(children: [
        _Glow(),
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 980),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                child: AnimatedSwitcher(
                  duration: Duration(milliseconds: 350),
                  switchInCurve: Curves.easeOutCubic,
                  transitionBuilder: (c, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                        position: Tween(begin: Offset(0, .03), end: Offset.zero).animate(a), child: c),
                  ),
                  child: switch (step) {
                    0 => _welcome(),
                    1 => _choose(),
                    _ => _install(),
                  },
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _welcome() {
    return Column(key: ValueKey(0), mainAxisAlignment: MainAxisAlignment.center, children: [
      GapiringLogo(size: 88, glow: true),
      SizedBox(height: 28),
      GradientText('Gapiring', style: TextStyle(fontSize: 54, fontWeight: FontWeight.w800, letterSpacing: -2)),
      SizedBox(height: 12),
      Text("O'zbek tilida tabiiy ovoz. Internetsiz, to'liq kompyuteringizda.",
          textAlign: TextAlign.center, style: TextStyle(color: G.muted, fontSize: 17)),
      SizedBox(height: 40),
      Wrap(spacing: 14, runSpacing: 14, alignment: WrapAlignment.center, children: [
        _Feature(Icons.lock_rounded, 'Maxfiy', "Matn hech qayerga yuborilmaydi"),
        _Feature(Icons.theater_comedy_rounded, '27 uslub', 'Operator, hikoyachi, hissiyotlar'),
        _Feature(Icons.hub_rounded, 'AI uchun MCP', 'Claude, Cursor va boshqalarga ulanadi'),
      ]),
      SizedBox(height: 44),
      GradientButton(label: 'Boshlash', icon: Icons.arrow_forward_rounded, onPressed: () => setState(() => step = 1)),
    ]);
  }

  Widget _choose() {
    final d = s.device;
    final rec = s.rec;
    chosen ??= rec?.recommended.id;
    return SingleChildScrollView(
      key: ValueKey(1),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(height: 12),
        Text('1 / 2 · Qurilmangizga mos model', style: TextStyle(color: G.accent2, fontWeight: FontWeight.w600)),
        SizedBox(height: 10),
        Text('Modelni tanlang', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -1)),
        SizedBox(height: 18),
        Panel(
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: d == null
              ? Row(children: [
                  SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 12),
                  Text('Qurilma tekshirilmoqda…', style: TextStyle(color: G.muted)),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(spacing: 26, runSpacing: 10, children: [
                    _Spec(Icons.memory_rounded, 'RAM', '${d.ramGb.toStringAsFixed(0)} GB'),
                    _Spec(Icons.developer_board_rounded, 'Yadrolar', '${d.cores}'),
                    _Spec(Icons.storage_rounded, "Bo'sh joy", '${d.freeDiskGb.toStringAsFixed(0)} GB'),
                    if (d.cpu.isNotEmpty) _Spec(Icons.computer_rounded, 'Protsessor', d.cpu),
                  ]),
                  if (rec != null) ...[
                    SizedBox(height: 12),
                    Row(children: [
                      Icon(Icons.auto_awesome_rounded, size: 16, color: G.accent2),
                      SizedBox(width: 8),
                      Expanded(child: Text(rec.reason, style: TextStyle(color: G.muted, fontSize: 13.5))),
                    ]),
                  ],
                ]),
        ),
        SizedBox(height: 18),
        LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth > 820;
          final cards = [
            for (final v in catalog)
              ModelCard(s: s, v: v, selected: chosen == v.id, onSelect: () => setState(() => chosen = v.id))
          ];
          if (!wide) {
            return Column(children: [for (final w in cards) Padding(padding: EdgeInsets.only(bottom: 14), child: w)]);
          }
          return IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) SizedBox(width: 14),
                Expanded(child: cards[i]),
              ]
            ]),
          );
        }),
        if (chosen != null && s.rec?.fit[chosen] == Fit.highPerformance) ...[
          SizedBox(height: 14),
          _Note(Icons.bolt_rounded, G.warn,
              "High performance model: kompyuteringizda ishlaydi, lekin sekinroq bo'lishi va ko'proq xotira olishi mumkin."),
        ],
        if (chosen != null && s.rec?.fit[chosen] == Fit.tooHeavy) ...[
          SizedBox(height: 14),
          _Note(Icons.warning_amber_rounded, G.danger,
              "Bu model qurilmangiz uchun juda og'ir: xotira yoki joy yetmasligi mumkin."),
        ],
        SizedBox(height: 24),
        Row(children: [
          TextButton(onPressed: () => setState(() => step = 0), child: Text('Orqaga', style: TextStyle(color: G.muted))),
          Spacer(),
          GradientButton(
            label: 'Yuklab olish va o\'rnatish',
            icon: Icons.download_rounded,
            onPressed: chosen == null
                ? null
                : () {
                    final v = variantById(chosen!);
                    if (!s.store.isInstalled(v)) s.download(v);
                    setState(() => step = 2);
                  },
          ),
        ]),
      ]),
    );
  }

  Widget _install() {
    final v = variantById(chosen!);
    final installed = s.store.isInstalled(v);
    final dl = s.downloads[v.id];
    final readyNow = installed && s.ready;
    return Column(key: ValueKey(2), mainAxisAlignment: MainAxisAlignment.center, children: [
      Text('2 / 2 · O\'rnatish', style: TextStyle(color: G.accent2, fontWeight: FontWeight.w600)),
      SizedBox(height: 10),
      Text(readyNow ? 'Hammasi tayyor!' : '${v.title} o\'rnatilmoqda',
          style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -1)),
      SizedBox(height: 10),
      Text(
        readyNow
            ? "Model kompyuteringizda. Endi internet kerak emas."
            : "Model Hugging Face'dan bir marta yuklanadi. Uzilib qolsa, davom ettiriladi.",
        style: TextStyle(color: G.muted, fontSize: 15),
      ),
      SizedBox(height: 32),
      ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 520),
        child: ModelCard(s: s, v: v, selected: true),
      ),
      if (dl?.error == null && !installed && dl == null) ...[
        SizedBox(height: 18),
        GradientButton(label: 'Yuklab olishni boshlash', icon: Icons.download_rounded, onPressed: () => s.download(v)),
      ],
      if (installed && s.loadingModel) ...[
        SizedBox(height: 24),
        Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 12),
          Text('Model ishga tushirilmoqda…', style: TextStyle(color: G.muted)),
        ]),
      ],
      if (s.modelError != null) ...[
        SizedBox(height: 16),
        Text(s.modelError!, style: TextStyle(color: G.danger)),
      ],
      SizedBox(height: 32),
      Row(mainAxisSize: MainAxisSize.min, children: [
        if (!readyNow)
          TextButton(
              onPressed: () => setState(() => step = 1),
              child: Text('Boshqa model tanlash', style: TextStyle(color: G.muted))),
        SizedBox(width: 12),
        GradientButton(
          label: 'Gapiring Studio\'ni ochish',
          icon: Icons.arrow_forward_rounded,
          onPressed: readyNow ? () => s.onboarded = true : null,
        ),
      ]),
    ]);
  }
}

class _Feature extends StatelessWidget {
  final IconData icon;
  final String title, text;
  _Feature(this.icon, this.title, this.text);
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 260,
        child: Panel(
          padding: EdgeInsets.all(18),
          child: Row(children: [
            Icon(icon, color: G.accent2),
            SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontWeight: FontWeight.w700)),
                SizedBox(height: 3),
                Text(text, style: TextStyle(color: G.muted, fontSize: 12.5)),
              ]),
            ),
          ]),
        ),
      );
}

class _Spec extends StatelessWidget {
  final IconData icon;
  final String label, value;
  _Spec(this.icon, this.label, this.value);
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: G.muted),
        SizedBox(width: 8),
        Text('$label  ', style: TextStyle(color: G.faint, fontSize: 13)),
        Text(value, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
      ]);
}

class _Note extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  _Note(this.icon, this.color, this.text);
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: .3)),
        ),
        child: Row(children: [
          Icon(icon, color: color, size: 18),
          SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 13.5))),
        ]),
      );
}

class _Glow extends StatelessWidget {
  _Glow();
  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -1.1),
                radius: 1.2,
                colors: [G.accent.withValues(alpha: .18), G.bg.withValues(alpha: 0)],
              ),
            ),
          ),
        ),
      );
}
