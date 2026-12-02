import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import 'model_card.dart';
import 'studio_page.dart';
import 'theme.dart';
import 'widgets.dart';
import 'audio_wave.dart';
import 'i18n.dart';
import 'package:gapiring_core/native.dart';

// ---------------- History ----------------
class HistoryPage extends StatelessWidget {
  final AppState s;
  const HistoryPage({super.key, required this.s});

  Future<void> _delete(BuildContext context, HistoryItem h) async {
    final ok = await confirmDialog(context,
        title: "Audioni o'chirish?", message: "Bu yozuv va uning WAV fayli butunlay o'chiriladi.");
    if (ok) await s.deleteHistory(h);
  }

  Future<void> _clearAll(BuildContext context) async {
    final ok = await confirmDialog(context,
        title: 'Butun tarixni tozalash?',
        message: "${s.history.length} ta audio va ularning fayllari butunlay o'chiriladi. Buni qaytarib bo'lmaydi.",
        confirm: 'Hammasini o\'chirish');
    if (ok) await s.clearHistory();
  }

  @override
  Widget build(BuildContext context) {
    final total = s.history.fold<double>(0, (a, h) => a + h.seconds);
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 28, 32, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionTitle('Tarix',
            subtitle: s.history.isEmpty
                ? 'Yaratilgan audiolar shu yerda saqlanadi.'
                : '${s.history.length} ta audio · jami ${fmtDuration(total)}',
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (Platform.isMacOS || Platform.isWindows) ...[
                GhostButton(
                    label: 'Papkani ochish',
                    icon: Icons.folder_open_rounded,
                    onPressed: () => launchUrl(Uri.file(s.outputDir))),
                const SizedBox(width: 10),
              ],
              GhostButton(
                label: 'Barchasini tozalash',
                icon: Icons.delete_sweep_rounded,
                color: G.danger,
                onPressed: s.history.isEmpty ? null : () => _clearAll(context),
              ),
            ])),
        const SizedBox(height: 20),
        Expanded(
          child: s.history.isEmpty
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.graphic_eq_rounded, size: 48, color: G.faint),
                    const SizedBox(height: 12),
                    Text('Hali audio yaratilmagan', style: TextStyle(color: G.muted)),
                  ]),
                )
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 32),
                  itemCount: s.history.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final h = s.history[i];
                    final active = s.playingPath == h.path;
                    return Panel(
                      key: ValueKey(h.path),
                      borderGradient: active ? G.gradient : null,
                      padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(h.text,
                                  raw: true,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(height: 1.4, color: G.text)),
                            ),
                          ),
                          IconButton(
                              tooltip: tr('Saqlash…'),
                              onPressed: () => saveAs(context, h.path),
                              icon: Icon(Icons.save_alt_rounded, color: G.muted, size: 20)),
                          if (Platform.isMacOS || Platform.isWindows)
                            IconButton(
                                tooltip: tr("Papkada ko'rsatish"),
                                onPressed: () => revealFile(h.path),
                                icon: Icon(Icons.folder_open_rounded, color: G.muted, size: 20)),
                          IconButton(
                              tooltip: tr("O'chirish"),
                              onPressed: () => _delete(context, h),
                              icon: Icon(Icons.delete_outline_rounded, color: G.muted, size: 20)),
                        ]),
                        const SizedBox(height: 10),
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: AudioWave(s: s, path: h.path, seconds: h.seconds),
                        ),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.only(left: 52),
                          child: Text(
                            '${voiceLabels[h.voice] ?? h.voice} · ${roleLabels[h.role] ?? h.role} · '
                            '${mannerLabels[h.manner] ?? h.manner} · ${_ago(h.at)}',
                            style: TextStyle(color: G.faint, fontSize: 12),
                          ),
                        ),
                      ]),
                    );
                  },
                ),
        ),
      ]),
    );
  }

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'hozirgina';
    if (d.inHours < 1) return '${d.inMinutes} daqiqa oldin';
    if (d.inDays < 1) return '${d.inHours} soat oldin';
    return '${t.day.toString().padLeft(2, '0')}.${t.month.toString().padLeft(2, '0')}.${t.year}';
  }
}

// ---------------- Models ----------------
class ModelsPage extends StatelessWidget {
  final AppState s;
  ModelsPage({super.key, required this.s});
  @override
  Widget build(BuildContext context) {
    final d = s.device;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(32, 28, 32, 32),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionTitle('Modellar',
            subtitle: d == null
                ? 'Qurilma tekshirilmoqda…'
                : 'Qurilmangiz: ${d.ramGb.toStringAsFixed(0)} GB RAM · ${d.cores} yadro · '
                    '${d.freeDiskGb.toStringAsFixed(0)} GB bo\'sh joy'),
        if (s.rec != null) ...[
          SizedBox(height: 10),
          Text(s.rec!.reason, style: TextStyle(color: G.accent2, fontSize: 13.5)),
        ],
        SizedBox(height: 22),
        for (final v in catalog)
          Padding(padding: EdgeInsets.only(bottom: 14), child: ModelCard(s: s, v: v, manage: true)),
        SizedBox(height: 8),
        Text(
          'Model: Gapiring v2 (islomov/gapi-uz-gapiring-v2), Gapi tomonidan Kyutai Pocket TTS asosida moslashtirilgan. '
          'Litsenziya: CC BY 4.0.',
          style: TextStyle(color: G.faint, fontSize: 12),
        ),
      ]),
    );
  }
}

// ---------------- AI connection (MCP) ----------------
class McpPage extends StatefulWidget {
  final AppState s;
  McpPage({super.key, required this.s});
  @override
  State<McpPage> createState() => _McpPageState();
}

class _McpPageState extends State<McpPage> {
  int tab = 0;
  String? testResult;
  late final portCtrl = TextEditingController(text: '${widget.s.serverPort}');

  AppState get s => widget.s;
  String get url => 'http://127.0.0.1:${s.serverPort}/mcp';

  Map<String, (String, String)> get snippets => {
        'Claude Code': ('Terminalda bajaring:', 'claude mcp add --transport http gapiring $url'),
        'Claude Desktop': (
          'Settings → Developer → Edit Config (claude_desktop_config.json). Node.js kerak:',
          JsonEncoder.withIndent('  ').convert({
            'mcpServers': {
              'gapiring': {
                'command': 'npx',
                'args': ['-y', 'mcp-remote', url]
              }
            }
          })
        ),
        'Cursor': (
          '~/.cursor/mcp.json faylga qo\'shing:',
          JsonEncoder.withIndent('  ').convert({
            'mcpServers': {
              'gapiring': {'url': url}
            }
          })
        ),
        'VS Code': (
          '.vscode/mcp.json faylga qo\'shing:',
          JsonEncoder.withIndent('  ').convert({
            'servers': {
              'gapiring': {'type': 'http', 'url': url}
            }
          })
        ),
        'Codex': ('~/.codex/config.toml faylga qo\'shing:', '[mcp_servers.gapiring]\nurl = "$url"'),
        'REST / curl': (
          'Skriptlar uchun oddiy HTTP API (WAV qaytaradi):',
          'curl -X POST http://127.0.0.1:${s.serverPort}/v1/audio/speech \\\n'
              '  -H "Content-Type: application/json" \\\n'
              '  -d \'{"input": "Assalomu alaykum!", "voice": "f1", "role": "assistant", "manner": "warm"}\' \\\n'
              '  -o salom.wav'
        ),
      };

  Future<void> _test() async {
    setState(() => testResult = 'Tekshirilmoqda…');
    try {
      final c = HttpClient();
      final req = await c.postUrl(Uri.parse(url));
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({'jsonrpc': '2.0', 'id': 1, 'method': 'tools/list'}));
      final res = await req.close();
      final body = jsonDecode(await utf8.decodeStream(res)) as Map;
      final tools = ((body['result'] as Map)['tools'] as List).map((t) => (t as Map)['name']).join(', ');
      c.close();
      setState(() => testResult = 'Ishlayapti ✓  Tool\'lar: $tools');
    } catch (e) {
      setState(() => testResult = 'Ulanib bo\'lmadi: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final running = s.server.running;
    final keys = snippets.keys.toList();
    final (hint, code) = snippets[keys[tab]]!;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(32, 28, 32, 32),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionTitle('AI ulanish',
            subtitle: 'Claude, Cursor va boshqa AI agentlar Gapiring orqali o\'zbekcha gapira oladi (MCP).'),
        SizedBox(height: 22),
        Panel(
          borderGradient: running ? G.gradient : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: running ? G.ok : G.faint,
                  boxShadow: running ? [BoxShadow(color: G.ok.withValues(alpha: .7), blurRadius: 10)] : [],
                ),
              ),
              SizedBox(width: 10),
              Text(running ? 'MCP server ishlayapti' : 'MCP server o\'chiq',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Spacer(),
              Switch(value: running, onChanged: (v) => v ? s.startServer() : s.stopServer()),
            ]),
            SizedBox(height: 16),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(color: G.bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: G.border)),
              child: Row(children: [
                Expanded(child: SelectableText(url, style: G.mono(15, color: running ? G.text : G.faint))),
                IconButton(
                  tooltip: tr('Nusxalash'),
                  icon: Icon(Icons.copy_rounded, size: 18, color: G.muted),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: url));
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('MCP URL nusxalandi')));
                  },
                ),
              ]),
            ),
            if (s.serverError != null) ...[
              SizedBox(height: 10),
              Text(s.serverError!, style: TextStyle(color: G.danger)),
            ],
            SizedBox(height: 14),
            Row(children: [
              Text('Port', style: TextStyle(color: G.muted)),
              SizedBox(width: 12),
              SizedBox(
                width: 110,
                child: TextField(
                  controller: portCtrl,
                  style: G.mono(14),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(isDense: true, contentPadding: EdgeInsets.all(12)),
                  onSubmitted: (v) {
                    final p = int.tryParse(v);
                    if (p != null && p > 1024 && p < 65536) s.setPort(p);
                  },
                ),
              ),
              SizedBox(width: 12),
              GhostButton(label: 'Ulanishni tekshirish', icon: Icons.network_check_rounded, onPressed: running ? _test : null),
              SizedBox(width: 12),
              if (testResult != null)
                Expanded(
                    child: Text(testResult!,
                        style: TextStyle(color: testResult!.startsWith('Ishlayapti') ? G.ok : G.muted, fontSize: 13))),
            ]),
            SizedBox(height: 10),
            Text(
              'Server faqat shu kompyuterdan (127.0.0.1) ochiq. Ilova ochiq turganda ishlaydi.',
              style: TextStyle(color: G.faint, fontSize: 12.5),
            ),
          ]),
        ),
        SizedBox(height: 18),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Ulash yo\'riqnomasi', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (var i = 0; i < keys.length; i++)
                Pill(keys[i], selected: tab == i, onTap: () => setState(() => tab = i)),
            ]),
            SizedBox(height: 14),
            Text(hint, style: TextStyle(color: G.muted, fontSize: 13.5)),
            SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(color: G.bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: G.border)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: SelectableText(code, style: G.mono(13, color: G.accent2))),
                Transform.translate(
                  offset: const Offset(6, -8),
                  child: IconButton(
                    icon: Icon(Icons.copy_rounded, size: 18, color: G.muted),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: code));
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Nusxalandi')));
                    },
                  ),
                ),
              ]),
            ),
            SizedBox(height: 16),
            Text('Tool\'lar', style: TextStyle(color: G.faint, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1)),
            SizedBox(height: 8),
            _ToolRow('speak_aloud', 'Matnni kompyuter karnayidan aytib beradi'),
            _ToolRow('synthesize_speech', 'WAV fayl yaratadi va yo\'lini qaytaradi'),
            _ToolRow('list_voices_and_styles', 'Ovozlar, rollar va uslublar ro\'yxati'),
          ]),
        ),
        SizedBox(height: 18),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Faollik', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            SizedBox(height: 10),
            if (s.serverLog.isEmpty)
              Text('Hali so\'rov kelmadi', style: TextStyle(color: G.faint))
            else
              for (final l in s.serverLog.take(12))
                Padding(padding: EdgeInsets.symmetric(vertical: 3), child: Text(l, style: G.mono(12.5, color: G.muted))),
          ]),
        ),
      ]),
    );
  }
}

class _ToolRow extends StatelessWidget {
  final String name, text;
  _ToolRow(this.name, this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          SizedBox(width: 200, child: Text(name, style: G.mono(13, color: G.accent))),
          Expanded(child: Text(text, style: TextStyle(color: G.muted, fontSize: 13))),
        ]),
      );
}
