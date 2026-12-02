import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dication/src/core/gapiring/gapiring_service_base.dart';
import 'package:dication/src/core/theme/app_theme.dart';
import 'package:dication/src/ui/screens/gapiring/gapiring_view.dart';
import 'package:dication/src/ui/screens/gapiring/install_guide.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gapiring_core/gapiring_core.dart';

/// Soxta xizmat: model va qurilmasiz turli holatlarni körsatadi.
class _Fake extends GapiringServiceBase {
  final bool web;
  final bool isReady;
  final double? progress;
  _Fake({this.web = false, this.isReady = false, this.progress});

  @override
  bool get supported => !web;
  @override
  bool get ready => isReady;
  @override
  Recommendation get recommendation => recommend(const DeviceSpec(
      os: 'macos', arch: 'arm64', ramGb: 16, cores: 8, freeDiskGb: 100, cpu: 'Apple M1'));
  @override
  ModelVariant? get active => isReady ? catalog[1] : null;
  @override
  String? get downloadingId => progress == null ? null : catalog[1].id;
  @override
  double? get downloadProgress => progress;
  @override
  double get downloadSpeed => 12e6;
  @override
  List<GapiringClip> get clips => isReady
      ? [
          GapiringClip(
            text: "Assalomu alaykum! Bugun 2-dekabr, soat 10:30 da yig'ilişimiz boşlanadi.",
            path: '/tmp/x.wav',
            wav: _wav(),
            seconds: 6.2,
            at: DateTime(2026),
          ),
        ]
      : const [];
}

Uint8List _wav() {
  final n = 24000 * 2;
  final samples = Float32List(n);
  for (var i = 0; i < n; i++) {
    samples[i] = (i % 4000 < 2500 ? 0.5 : 0.05) * ((i * 37) % 200 - 100) / 100;
  }
  return encodeWav([samples], 24000);
}

const _widths = [280.0, 320.0, 390.0, 600.0, 900.0, 1280.0];

Future<void> _loadFonts() async {
  for (final (family, file) in [
    ('SpaceGrotesk', 'SpaceGrotesk.ttf'),
    ('Inter', 'Inter.ttf'),
    ('JetBrainsMono', 'JetBrainsMono.ttf'),
  ]) {
    final bytes = File('assets/fonts/$file').readAsBytesSync();
    await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
}

Widget _app(Widget child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: Scaffold(body: child),
    );

void main() {
  setUpAll(_loadFonts);

  final states = <String, GapiringServiceBase Function()>{
    'setup': () => _Fake(),
    'downloading': () => _Fake(progress: 0.42),
    'studio': () => _Fake(isReady: true),
    'web': () => _Fake(web: true),
  };

  for (final s in states.entries) {
    testWidgets('Gapiring ${s.key} hech bir kenglikda toşib çiqmaydi', (tester) async {
      for (final w in _widths) {
        tester.view.physicalSize = Size(w, 2600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_app(GapiringView(service: s.value())));
        await tester.pump();
        final e = tester.takeException();
        if (e is FlutterError) debugPrint('${s.key} @ $w\n${e.toStringDeep()}');
        expect(e, isNull, reason: '${s.key} @ $w');
      }
    });
  }

  testWidgets('ornatiş qöllanmasi dialoglari toşib çiqmaydi', (tester) async {
    for (final p in GapiringPlatform.values) {
      for (final w in [280.0, 390.0, 900.0]) {
        tester.view.physicalSize = Size(w, 1400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_app(InstallGuideDialog(platform: p)));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '${p.name} @ $w');
      }
    }
  });

  // GAPIRING_SHOTS=<papka> berilsa, sahifa va dialoglarning PNG rasmlari saqlanadi (körib tekşiriş uçun).
  final shots = Platform.environment['GAPIRING_SHOTS'];
  if (shots != null) {
    final key = GlobalKey();
    Future<void> shot(WidgetTester tester, String name, Widget w, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(RepaintBoundary(key: key, child: _app(KeyedSubtree(key: UniqueKey(), child: w))));
      await tester.pump();
      await tester.runAsync(() async {
        final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage();
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    testWidgets('screenshots', (tester) async {
      await shot(tester, 'setup_wide', GapiringView(service: _Fake()), const Size(1280, 1500));
      await shot(tester, 'studio_wide', GapiringView(service: _Fake(isReady: true)), const Size(1280, 1500));
      await shot(tester, 'studio_phone', GapiringView(service: _Fake(isReady: true)), const Size(390, 2000));
      await shot(tester, 'web_phone', GapiringView(service: _Fake(web: true)), const Size(390, 1400));
      for (final p in GapiringPlatform.values) {
        await shot(tester, 'dialog_${p.name}', InstallGuideDialog(platform: p), const Size(700, 1000));
      }
    });
  }
}
