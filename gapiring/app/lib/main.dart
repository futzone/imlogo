import 'dart:io';

import 'package:flutter/material.dart' hide Text;
import 'package:google_fonts/google_fonts.dart';
import 'package:window_manager/window_manager.dart';

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/rendering.dart';

import 'app_state.dart';
import 'server/local_server.dart' show debugScreenshot;
import 'ui/i18n.dart' show SettingsScope;
import 'ui/onboarding.dart';
import 'ui/shell.dart';
export 'ui/shell.dart' show shellPage;
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = true;
  if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
    await windowManager.ensureInitialized();
    await windowManager.waitUntilReadyToShow(
      WindowOptions(
        size: Size(1280, 840),
        minimumSize: Size(900, 640),
        center: true,
        title: 'Gapiring',
        backgroundColor: G.bg,
        titleBarStyle: Platform.isMacOS ? TitleBarStyle.hidden : TitleBarStyle.normal,
      ),
      () async {
        await windowManager.show();
        await windowManager.focus();
      },
    );
  }
  final state = AppState();
  await state.init();
  if (kDebugMode) {
    debugScreenshot = (q) async {
      if (q['theme'] != null) state.darkTheme = q['theme'] != 'light';
      if (q['script'] != null) state.cyrillicUi = q['script'] == 'kirill';
      if (q['page'] != null) shellPage.value = int.parse(q['page']!);
      // play=<history index>&at=<ms>: start playback (optionally seeked) before the shot
      if (q['play'] != null && state.history.isNotEmpty) {
        final h = state.history[int.parse(q['play']!)];
        await state.playFile(h.path, from: Duration(milliseconds: int.tryParse(q['at'] ?? '') ?? 0));
      }
      if (q['stop'] != null) await state.stopPlayback();
      await Future<void>.delayed(Duration(milliseconds: int.tryParse(q['wait'] ?? '') ?? 700));
      final ro = _shotKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await ro.toImage(pixelRatio: 1.5);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    };
  }
  runApp(RepaintBoundary(key: _shotKey, child: GapiringApp(state: state)));
}

final _shotKey = GlobalKey();

class GapiringApp extends StatelessWidget {
  final AppState state;
  GapiringApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final ready = state.onboarded && state.store.installed().isNotEmpty;
        final page = ready ? Shell(s: state) : Onboarding(s: state);
        return SettingsScope(
          cyrillic: state.cyrillicUi,
          dark: state.darkTheme,
          child: MaterialApp(
          title: 'Gapiring',
          debugShowCheckedModeBanner: false,
          theme: G.theme(),
          home: !Platform.isMacOS
              ? page
              // draggable area for the hidden macOS title bar
              : Stack(children: [
                  page,
                  const Positioned(top: 0, left: 0, right: 0, height: 32, child: DragToMoveArea(child: SizedBox.expand())),
                ]),
          ),
        );
      },
    );
  }
}
