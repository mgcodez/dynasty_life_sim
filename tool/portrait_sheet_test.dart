// Renders a contact sheet of portraits to check the art. Run with:
//   flutter test tool/portrait_sheet_test.dart --dart-define=OUT=/path/sheet.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medieval_life_simulator/app/portrait.dart';

void main() {
  testWidgets('portrait contact sheet', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    tester.view.physicalSize = const Size(1200, 760);
    tester.view.devicePixelRatio = 1;
    final key = GlobalKey();
    const names = ['Aldric', 'Isolde', 'Merek', 'Freya', 'Osric', 'Tamsin', 'Godric', 'Rowena'];
    const ages = [2, 9, 16, 32, 60, 78];
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: key,
        child: ColoredBox(
          color: const Color(0xFFF2E6CC),
          child: Column(children: [
            for (final age in ages)
              Row(children: [
                for (var rank = 0; rank < 8; rank++)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Portrait(
                      PortraitData(
                        seed: PortraitData.seedFor(names[(rank + age) % names.length]),
                        sex: (rank + age).isEven ? 'm' : 'f',
                        age: age,
                        rank: rank,
                        mood: [80, 50, 20][rank % 3],
                      ),
                      size: 110,
                    ),
                  ),
              ]),
          ]),
        ),
      ),
    ));
    await tester.pump();
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage();
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      File(const String.fromEnvironment('OUT', defaultValue: 'build/portrait_sheet.png')).writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}
