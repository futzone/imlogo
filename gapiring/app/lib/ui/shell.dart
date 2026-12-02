import 'dart:io';

import 'package:flutter/material.dart' hide Text;

import '../app_state.dart';
import 'i18n.dart';
import 'pages.dart';
import 'settings_page.dart';
import 'studio_page.dart';
import 'theme.dart';
import 'widgets.dart';

/// Current sidebar page (also used by debug tooling).
final shellPage = ValueNotifier<int>(0);

class Shell extends StatefulWidget {
  final AppState s;
  const Shell({super.key, required this.s});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int get index => shellPage.value;
  set index(int v) => shellPage.value = v;

  @override
  void initState() {
    super.initState();
    shellPage.addListener(_onPage);
  }

  void _onPage() => setState(() {});

  @override
  void dispose() {
    shellPage.removeListener(_onPage);
    super.dispose();
  }

  List<(IconData, String)> get items => [
        (Icons.graphic_eq_rounded, 'Studio'),
        (Icons.history_rounded, 'Tarix'),
        (Icons.layers_rounded, 'Modellar'),
        if (!Platform.isAndroid) (Icons.hub_rounded, 'AI ulanish'),
        (Icons.settings_rounded, 'Sozlamalar'),
      ];

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final pages = <Widget>[
      StudioPage(s: s),
      HistoryPage(s: s),
      ModelsPage(s: s),
      if (!Platform.isAndroid) McpPage(s: s),
      SettingsPage(s: s),
    ];
    final mobile = MediaQuery.sizeOf(context).width < 720;
    final body = IndexedStack(index: index, children: pages);
    if (mobile) {
      return Scaffold(
        body: SafeArea(child: body),
        bottomNavigationBar: NavigationBar(
          backgroundColor: G.surface,
          indicatorColor: G.selBg,
          selectedIndex: index,
          onDestinationSelected: (i) => setState(() => index = i),
          destinations: [
            for (final it in items) NavigationDestination(icon: Icon(it.$1), label: tr(it.$2)),
          ],
        ),
      );
    }
    return Scaffold(
      body: Row(children: [
        Container(
          width: 240,
          decoration: BoxDecoration(color: G.surface, border: Border(right: BorderSide(color: G.border))),
          padding: EdgeInsets.fromLTRB(16, Platform.isMacOS ? 44 : 24, 16, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const GapiringLogo(size: 34),
              const SizedBox(width: 10),
              Text('Gapiring',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: -.5, color: G.text)),
            ]),
            const SizedBox(height: 30),
            for (var i = 0; i < items.length - 1; i++)
              _NavItem(items[i].$1, items[i].$2, i == index, () => setState(() => index = i)),
            const Spacer(),
            _NavItem(items.last.$1, items.last.$2, index == items.length - 1, () => setState(() => index = items.length - 1)),
            const SizedBox(height: 10),
            _Status(s: s),
          ]),
        ),
        Expanded(child: body),
      ]),
    );
  }
}

class _NavItem extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _NavItem(this.icon, this.label, this.selected, this.onTap);
  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool hover = false;
  @override
  Widget build(BuildContext context) {
    final sel = widget.selected;
    return MouseRegion(
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          margin: const EdgeInsets.only(bottom: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: sel ? G.selBg : (hover ? G.hover : Colors.transparent),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(children: [
            Icon(widget.icon, size: 19, color: sel ? G.accent : G.muted),
            const SizedBox(width: 12),
            Text(widget.label,
                style: TextStyle(color: sel ? G.text : G.muted, fontWeight: sel ? FontWeight.w600 : FontWeight.w500)),
          ]),
        ),
      ),
    );
  }
}

class _Status extends StatelessWidget {
  final AppState s;
  const _Status({required this.s});
  @override
  Widget build(BuildContext context) {
    Widget dot(Color c, String t) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Container(width: 7, height: 7, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Expanded(child: Text(t, style: TextStyle(fontSize: 12, color: G.muted), overflow: TextOverflow.ellipsis)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: G.border)),
      child: Column(children: [
        dot(s.ready ? G.ok : (s.loadingModel ? G.warn : G.faint), s.loadingModel ? 'Model yuklanmoqda' : s.modelTitle),
        if (!Platform.isAndroid)
          dot(s.server.running ? G.ok : G.faint, s.server.running ? 'MCP :${s.server.port}' : "MCP o'chiq"),
      ]),
    );
  }
}
