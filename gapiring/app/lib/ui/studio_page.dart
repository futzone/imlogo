import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';

import '../app_state.dart';
import 'audio_wave.dart';
import 'i18n.dart';
import 'theme.dart';
import 'widgets.dart';
import 'package:gapiring_core/native.dart';

const _samples = [
  "Assalomu alaykum! Men Gapiring, o'zbek tilida gapiradigan sun'iy intellektman. Sizga qanday yordam bera olaman?",
  "Hurmatli mijoz, buyurtmangiz 14:30 da yetkazib beriladi. Umumiy summa 1 250 000 so'm.",
  "Bir bor ekan, bir yo'q ekan, qadim zamonda bir dono chol yashagan ekan. [pause] U har kuni tongda bog'iga chiqar edi.",
  'Ассалому алайкум! Бу матн кирилл ёзувида, Gapiring уни ҳам ўқий олади.',
];

class StudioPage extends StatefulWidget {
  final AppState s;
  const StudioPage({super.key, required this.s});
  @override
  State<StudioPage> createState() => _StudioPageState();
}

class _StudioPageState extends State<StudioPage> {
  final ctrl = TextEditingController(text: _samples[0]);
  final focus = FocusNode();
  String voice = 'f1', role = 'assistant', manner = 'warm';
  String? pace;
  bool serious = false, hesitant = false;
  HistoryItem? last;
  String? error;

  AppState get s => widget.s;

  bool get paceAllowed => paceManners[role]?.values.any((l) => l.contains(manner)) ?? false;
  bool paceOk(String p) => paceManners[role]?[p]?.contains(manner) ?? false;
  bool get seriousAllowed => role == 'narrator' && seriousGenres.contains(manner);
  bool get hesitantAllowed => role == 'assistant' && hesitantManners.contains(manner);

  Future<void> _go() async {
    final text = ctrl.text.trim();
    if (text.isEmpty) return;
    setState(() => error = null);
    final p = pace != null && paceOk(pace!) ? pace : null;
    try {
      await s.generate(
          text,
          SpeakOptions(
            voice: voice,
            role: role,
            manner: manner,
            pace: p,
            serious: p == null && seriousAllowed && serious,
            hesitant: p == null && hesitantAllowed && hesitant,
          ),
          fromUi: true);
      if (!mounted) return;
      last = s.history.first;
      await s.playFile(last!.path);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  void _insert(String tag) {
    final sel = ctrl.selection;
    final t = ctrl.text;
    final start = sel.isValid ? sel.start : t.length, end = sel.isValid ? sel.end : t.length;
    final before = start > 0 && t[start - 1] != ' ' ? ' ' : '';
    final after = end < t.length && t[end] == ' ' ? '' : ' ';
    final ins = '$before$tag$after';
    ctrl.value = TextEditingValue(
        text: t.replaceRange(start, end, ins), selection: TextSelection.collapsed(offset: start + ins.length));
    focus.requestFocus();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth > 980;
      final editor = _editor();
      final controls = _controls();
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(wide ? 32 : 18, 28, wide ? 32 : 18, 32),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionTitle('Studio',
              subtitle: "Matn yozing (lotin, kirill yoki yangi alifbo), ovoz va uslubni tanlang.",
              trailing: s.ready
                  ? Tag(s.modelTitle, color: G.ok, icon: Icons.circle)
                  : Tag(s.loadingModel ? 'Yuklanmoqda…' : "Model yo'q", color: G.warn)),
          const SizedBox(height: 24),
          if (wide)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: editor),
              const SizedBox(width: 20),
              SizedBox(width: 370, child: controls),
            ])
          else ...[
            editor,
            const SizedBox(height: 20),
            controls,
          ],
        ]),
      );
    });
  }

  Widget _editor() {
    return Column(children: [
      Panel(
        padding: const EdgeInsets.all(6),
        child: Column(children: [
          TextField(
            controller: ctrl,
            focusNode: focus,
            minLines: 9,
            maxLines: 18,
            style: TextStyle(fontSize: 17, height: 1.55, color: G.text),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: tr("O'zbekcha matn yozing…"),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              fillColor: Colors.transparent,
              contentPadding: const EdgeInsets.all(18),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 8, 10),
            child: Row(children: [
              Expanded(
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final e in eventLabels.entries)
                    Pill(e.value.$1,
                        icon: e.value.$2,
                        dense: true,
                        tooltip: '${e.key} qo\'shish',
                        onTap: () => _insert(e.key)),
                ]),
              ),
              PopupMenuButton<String>(
                tooltip: tr('Namuna matnlar'),
                icon: Icon(Icons.auto_stories_rounded, color: G.muted, size: 20),
                onSelected: (t) => setState(() => ctrl.text = t),
                itemBuilder: (_) => [
                  for (final t in _samples)
                    PopupMenuItem(
                        value: t,
                        child: SizedBox(
                            width: 380, child: Text(t, raw: true, maxLines: 2, overflow: TextOverflow.ellipsis)))
                ],
              ),
              Text('${ctrl.text.runes.length} belgi', style: TextStyle(color: G.faint, fontSize: 12.5)),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: GradientButton(
                label: s.generating ? 'Generatsiya…' : 'Ovozga aylantirish',
                icon: Icons.graphic_eq_rounded,
                busy: s.generating,
                height: 52,
                onPressed: s.ready && !s.generating && ctrl.text.trim().isNotEmpty ? _go : null,
              ),
            ),
            if (s.generating) ...[
              const SizedBox(width: 12),
              GhostButton(label: "To'xtatish", icon: Icons.stop_rounded, onPressed: s.stopGeneration),
            ],
          ]),
          const SizedBox(height: 18),
          Waveform(levels: s.liveLevels, height: 70),
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(error!, raw: true, style: const TextStyle(color: G.danger)),
          ],
          if (last != null && !s.generating) ...[
            const SizedBox(height: 16),
            _ResultBar(s: s, item: last!),
          ],
        ]),
      ),
    ]);
  }

  Widget _controls() {
    final allowed = roleManners[role]!;
    if (!allowed.contains(manner)) manner = allowed.first;
    return Column(children: [
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const FieldLabel('Ovoz'),
          Row(children: [
            for (final v in s.voices) ...[
              Expanded(child: _VoiceTile(id: v, selected: voice == v, onTap: () => setState(() => voice = v))),
              if (v != s.voices.last) const SizedBox(width: 10),
            ]
          ]),
          const SizedBox(height: 20),
          const FieldLabel('Rol'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final r in roleManners.keys)
              Pill(roleLabels[r] ?? r,
                  selected: role == r,
                  onTap: () => setState(() {
                        role = r;
                        manner = defaultManner[r] ?? (roleManners[r]!.contains('warm') ? 'warm' : roleManners[r]!.first);
                      })),
          ]),
          const SizedBox(height: 20),
          FieldLabel(role == 'narrator' ? 'Janr' : 'Uslub'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in allowed)
              Pill(mannerLabels[m] ?? m, selected: manner == m, onTap: () => setState(() => manner = m)),
          ]),
        ]),
      ),
      const SizedBox(height: 16),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const FieldLabel('Temp'),
          Segmented<String?>(
            expand: true,
            items: [
              ('slow', 'Sekin', Icons.slow_motion_video_rounded),
              (null, 'Oddiy', null),
              ('fast', 'Tez', Icons.fast_forward_rounded),
            ],
            value: paceAllowed && pace != null && paceOk(pace!) ? pace : null,
            onChanged: paceAllowed ? (v) => setState(() => pace = v) : null,
          ),
          if (!paceAllowed)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text("Bu uslubda temp o'zgarmaydi", style: TextStyle(color: G.faint, fontSize: 12)),
            ),
          const SizedBox(height: 14),
          _Toggle('Jonli nutq', 'Kichik ikkilanishlar bilan, odamlardek', hesitantAllowed && hesitant,
              hesitantAllowed ? (v) => setState(() => hesitant = v) : null),
          _Toggle('Jiddiy ohang', 'Hikoyachi: maqola va yangiliklar uchun', seriousAllowed && serious,
              seriousAllowed ? (v) => setState(() => serious = v) : null),
        ]),
      ),
    ]);
  }
}

class _ResultBar extends StatelessWidget {
  final AppState s;
  final HistoryItem item;
  const _ResultBar({required this.s, required this.item});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 10),
      decoration: BoxDecoration(
          color: G.surface2, borderRadius: BorderRadius.circular(16), border: Border.all(color: G.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: AudioWave(s: s, path: item.path, seconds: item.seconds)),
          const SizedBox(width: 4),
          IconButton(
            tooltip: tr('Saqlash…'),
            icon: Icon(Icons.save_alt_rounded, color: G.muted),
            onPressed: () => saveAs(context, item.path),
          ),
          if (Platform.isMacOS || Platform.isWindows)
            IconButton(
              tooltip: tr("Papkada ko'rsatish"),
              icon: Icon(Icons.folder_open_rounded, color: G.muted),
              onPressed: () => revealFile(item.path),
            ),
        ]),
        Padding(
          padding: const EdgeInsets.only(left: 52, top: 2),
          child: Text(
            [
              if (s.lastFirstMs != null) 'birinchi tovush ${s.lastFirstMs} ms',
              if (s.lastRtf != null) 'real vaqtdan ${(1 / s.lastRtf!).toStringAsFixed(1)}× tez',
            ].join(' · '),
            style: TextStyle(color: G.faint, fontSize: 11.5),
          ),
        ),
      ]),
    );
  }
}

Future<void> saveAs(BuildContext context, String path) async {
  if (Platform.isAndroid) {
    await Clipboard.setData(ClipboardData(text: path));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Fayl yo'li nusxalandi: $path")));
    }
    return;
  }
  final loc = await getSaveLocation(
      suggestedName: path.split('/').last.split('\\').last,
      acceptedTypeGroups: const [XTypeGroup(label: 'WAV', extensions: ['wav'])]);
  if (loc == null) return;
  await File(path).copy(loc.path);
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saqlandi: ${loc.path}')));
  }
}

void revealFile(String path) {
  if (Platform.isMacOS) {
    Process.run('open', ['-R', path]);
  } else if (Platform.isWindows) {
    Process.run('explorer', ['/select,', path.replaceAll('/', '\\')]);
  }
}

class _VoiceTile extends StatefulWidget {
  final String id;
  final bool selected;
  final VoidCallback onTap;
  const _VoiceTile({required this.id, required this.selected, required this.onTap});
  @override
  State<_VoiceTile> createState() => _VoiceTileState();
}

class _VoiceTileState extends State<_VoiceTile> {
  bool hover = false;
  @override
  Widget build(BuildContext context) {
    final female = widget.id.startsWith('f');
    final sel = widget.selected;
    final tint = female ? G.accent : G.accent2;
    return MouseRegion(
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: sel ? G.selBg : (hover ? G.hover : G.surface2),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: sel ? G.accent : G.border, width: sel ? 1.4 : 1),
          ),
          child: Row(children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: tint.withValues(alpha: sel ? .3 : .15),
              child: Icon(female ? Icons.face_3_rounded : Icons.face_6_rounded, size: 19, color: tint),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(voiceLabels[widget.id] ?? widget.id,
                    style: TextStyle(fontWeight: FontWeight.w700, color: sel ? G.text : G.muted)),
                Text(female ? 'Ayol ovozi' : 'Erkak ovozi', style: TextStyle(color: G.faint, fontSize: 11.5)),
              ]),
            ),
            if (sel) Icon(Icons.check_circle_rounded, size: 18, color: G.accent),
          ]),
        ),
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  final String label, hint;
  final bool value;
  final ValueChanged<bool>? onChanged;
  const _Toggle(this.label, this.hint, this.value, this.onChanged);
  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    return Opacity(
      opacity: enabled ? 1 : .45,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(color: enabled ? G.text : G.faint, fontSize: 13.5, fontWeight: FontWeight.w500)),
              Text(hint, style: TextStyle(color: G.faint, fontSize: 11.5)),
            ]),
          ),
          Transform.scale(scale: .8, child: Switch(value: value, onChanged: onChanged)),
        ]),
      ),
    );
  }
}
