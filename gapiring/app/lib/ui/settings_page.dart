import 'dart:io';

import 'package:flutter/material.dart' hide Text;
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../server/local_server.dart' show serverVersion;
import 'i18n.dart';
import 'theme.dart';
import 'widgets.dart';
import 'package:gapiring_core/native.dart';

class SettingsPage extends StatefulWidget {
  final AppState s;
  const SettingsPage({super.key, required this.s});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late Future<StorageInfo> _info = widget.s.storage();
  String _sig = '';
  AppState get s => widget.s;

  void _refresh() => setState(() => _info = s.storage());

  /// Recount sizes whenever audio or models change (the page stays alive in the shell's stack).
  void _maybeRefresh() {
    final sig = '${s.history.length}|${s.history.firstOrNull?.path}|${s.store.installed().map((v) => v.id).join(',')}|'
        '${s.downloads.values.where((d) => d.active).length}';
    if (sig != _sig) {
      _sig = sig;
      _info = s.storage();
    }
  }

  @override
  Widget build(BuildContext context) {
    _maybeRefresh();
    final wide = MediaQuery.sizeOf(context).width > 720;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(wide ? 32 : 18, 28, wide ? 32 : 18, 32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SectionTitle('Sozlamalar', subtitle: "Ko'rinish, xotira va ilova haqida."),
          const SizedBox(height: 24),
          _section('Ko\'rinish', Icons.palette_outlined, [
            _Row(
              title: 'Yozuv',
              hint: 'Ilova interfeysi qaysi alifboda ko\'rsatilsin',
              trailing: Segmented<bool>(
                items: const [(false, "Lotin", null), (true, 'Кирилл', null)],
                value: s.cyrillicUi,
                onChanged: (v) => s.cyrillicUi = v,
              ),
            ),
            _divider(),
            _Row(
              title: 'Mavzu',
              hint: 'Qorong\'i yoki yorug\' ko\'rinish',
              trailing: Segmented<bool>(
                items: const [(true, "Qorong'i", Icons.dark_mode_rounded), (false, "Yorug'", Icons.light_mode_rounded)],
                value: s.darkTheme,
                onChanged: (v) => s.darkTheme = v,
              ),
            ),
          ]),
          const SizedBox(height: 18),
          FutureBuilder<StorageInfo>(
            future: _info,
            builder: (context, snap) {
              final i = snap.data;
              String size(int? b) => b == null ? '…' : (b == 0 ? "bo'sh" : fmtBytes(b));
              final unused = i == null
                  ? null
                  : i.models.entries.where((e) => e.key != s.activeModelId).fold<int>(0, (a, e) => a + e.value);
              final unusedNames = s.store.installed().where((v) => v.id != s.activeModelId).map((v) => v.title).join(', ');
              return _section('Xotira va kesh', Icons.storage_rounded, [
                _Row(
                  title: 'Yaratilgan audiolar',
                  hint: '${s.history.length} ta WAV fayl · ${s.outputDir}',
                  value: size(i?.audio),
                  trailing: GhostButton(
                    label: 'Tozalash',
                    icon: Icons.delete_sweep_rounded,
                    color: G.danger,
                    onPressed: s.history.isEmpty
                        ? null
                        : () async {
                            if (await confirmDialog(context,
                                title: 'Barcha audiolarni o\'chirish?',
                                message: "Tarix va ${s.history.length} ta WAV fayl butunlay o'chiriladi.",
                                confirm: 'Hammasini o\'chirish')) {
                              await s.clearHistory();
                              _refresh();
                            }
                          },
                  ),
                ),
                _divider(),
                _Row(
                  title: 'Kesh',
                  hint: 'Chala qolgan yuklanishlar va to\'lqin keshi',
                  value: size(i?.partial),
                  trailing: GhostButton(
                    label: 'Tozalash',
                    icon: Icons.cleaning_services_rounded,
                    onPressed: () async {
                      if (s.downloads.values.any((d) => d.active)) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Avval davom etayotgan yuklab olishni tugating')));
                        return;
                      }
                      await s.clearCache();
                      _refresh();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Kesh tozalandi')));
                      }
                    },
                  ),
                ),
                _divider(),
                _Row(
                  title: 'Ishlatilmayotgan modellar',
                  hint: unusedNames.isEmpty ? 'Faqat faol model o\'rnatilgan' : unusedNames,
                  value: size(unused),
                  trailing: GhostButton(
                    label: "O'chirish",
                    icon: Icons.layers_clear_rounded,
                    color: G.danger,
                    onPressed: unusedNames.isEmpty
                        ? null
                        : () async {
                            if (await confirmDialog(context,
                                title: 'Modellarni o\'chirish?',
                                message: "$unusedNames o'chiriladi. Kerak bo'lsa, Modellar bo'limidan qayta yuklab olasiz.")) {
                              await s.clearCache(partial: false, unusedModels: true);
                              _refresh();
                            }
                          },
                  ),
                ),
                _divider(),
                _Row(
                  title: 'Faol model',
                  hint: s.activeModel?.title ?? 'yo\'q',
                  value: size(i?.models[s.activeModelId]),
                ),
              ]);
            },
          ),
          const SizedBox(height: 18),
          _section('Ilova haqida', Icons.info_outline_rounded, [
            _Row(
                leading: const GapiringLogo(size: 40),
                title: 'Gapiring',
                hint: 'Versiya $serverVersion · ${Platform.operatingSystem}'),
            _divider(),
            _Row(
              title: 'Model',
              hint: "Gapiring v2 — Gapi, Kyutai Pocket TTS asosida. Litsenziya: CC BY 4.0",
              trailing: GhostButton(
                label: 'Hugging Face',
                icon: Icons.open_in_new_rounded,
                onPressed: () => launchUrl(Uri.parse('https://huggingface.co/$hfRepo')),
              ),
            ),
            _divider(),
            _Row(
              title: 'Yangilanishlar',
              hint: "Yangilanishlar haqida xabardor bo'lish uchun: t.me/qahorovz",
              trailing: GhostButton(
                label: 'Telegram',
                icon: Icons.send_rounded,
                onPressed: () => launchUrl(Uri.parse('https://t.me/qahorovz')),
              ),
            ),
            _divider(),
            _Row(title: 'Maxfiylik', hint: "Matn va audio faqat shu qurilmada qayta ishlanadi, hech qayerga yuborilmaydi."),
          ]),
        ]),
      ),
    );
  }

  Widget _divider() => Divider(height: 1, color: G.border);

  Widget _section(String title, IconData icon, List<Widget> rows) => Panel(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 18, color: G.accent),
            const SizedBox(width: 8),
            Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: G.text)),
          ]),
          const SizedBox(height: 8),
          ...rows,
        ]),
      );
}

class _Row extends StatelessWidget {
  final String title, hint;
  final String? value;
  final Widget? trailing, leading;
  const _Row({required this.title, required this.hint, this.value, this.trailing, this.leading});
  @override
  Widget build(BuildContext context) {
    watchSettings(context);
    final narrow = MediaQuery.sizeOf(context).width < 560;
    final info = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Flexible(child: Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: G.text, fontSize: 14.5))),
        if (value != null) ...[
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: G.surface2, borderRadius: BorderRadius.circular(6)),
            child: Text(value!, style: G.mono(12, color: G.muted)),
          ),
        ],
      ]),
      const SizedBox(height: 4),
      Text(hint, style: TextStyle(color: G.faint, fontSize: 12.5), maxLines: 2, overflow: TextOverflow.ellipsis),
    ]);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: narrow && trailing != null
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [info, const SizedBox(height: 10), trailing!])
          : Row(children: [
              if (leading != null) ...[leading!, const SizedBox(width: 14)],
              Expanded(child: info), if (trailing != null) ...[const SizedBox(width: 16), trailing!]]),
    );
  }
}
