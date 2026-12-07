// Renders the launcher icon and Play Store feature graphic from the app's own
// heraldry painter. Run with: flutter test tool/render_assets_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medieval_life_simulator/app/heraldry.dart';
import 'package:medieval_life_simulator/app/theme.dart';
import 'package:medieval_life_simulator/game/models.dart';

Future<void> _loadFonts() async {
  for (final (family, path) in [('Cinzel', 'assets/fonts/Cinzel.ttf'), ('Garamond', 'assets/fonts/EBGaramond.ttf')]) {
    final loader = FontLoader(family)..addFont(rootBundle.load(path));
    await loader.load();
  }
}

Future<void> _capture(WidgetTester tester, Widget w, Size size, String out) async {
  final key = GlobalKey();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(MediaQuery(
    data: MediaQueryData(size: size),
    child: Directionality(textDirection: TextDirection.ltr, child: RepaintBoundary(key: key, child: SizedBox.fromSize(size: size, child: w))),
  ));
  await tester.pump();
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    File(out)
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

const _arms = Heraldry(0, 0, 0, 9); // gules, a crown or

class _Icon extends StatelessWidget {
  final bool transparent;
  final double scale;
  const _Icon({this.transparent = false, this.scale = 0.62});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        final s = c.maxWidth;
        return Container(
          decoration: transparent
              ? null
              : const BoxDecoration(
                  gradient: RadialGradient(colors: [Color(0xFFF6EBD2), Color(0xFFD9C08E)], radius: 0.85),
                ),
          alignment: Alignment.center,
          child: Shield(_arms, size: s * scale),
        );
      });
}

void main() {
  testWidgets('render store assets', (tester) async {
    await tester.runAsync(_loadFonts);
    await _capture(tester, const _Icon(), const Size(1024, 1024), 'store_listing/icon_1024.png');
    await _capture(tester, const _Icon(transparent: true, scale: 0.46), const Size(1024, 1024), 'store_listing/icon_foreground_1024.png');
    await _capture(tester, const _Icon(), const Size(512, 512), 'store_listing/playstore_icon_512.png');
    await _capture(
      tester,
      Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [Color(0xFF5E1414), Color(0xFF8E1F1F), Color(0xFF5E1414)]),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 70),
        child: Row(children: [
          const Shield(_arms, size: 230),
          const SizedBox(width: 50),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: const [
              Text('DYNASTY', style: TextStyle(fontFamily: displayFont, fontSize: 88, fontWeight: FontWeight.w900, color: Color(0xFFF2D27A), letterSpacing: 6)),
              Text('Medieval Life Sim', style: TextStyle(fontFamily: displayFont, fontSize: 44, color: Palette.vellum, letterSpacing: 2)),
              SizedBox(height: 18),
              Text('From serf to sovereign, one generation at a time.',
                  style: TextStyle(fontFamily: bodyFont, fontSize: 30, fontStyle: FontStyle.italic, color: Palette.parchment)),
            ]),
          ),
        ]),
      ),
      const Size(1024, 500),
      'store_listing/feature_graphic_1024x500.png',
    );
  });
}
