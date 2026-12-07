import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medieval_life_simulator/app/effects.dart';
import 'package:medieval_life_simulator/app/portrait.dart';

void main() {
  testWidgets('portraits draw for every rank, life stage and sex (animated)', (tester) async {
    final cases = <PortraitData>[
      for (final sex in ['m', 'f'])
        for (final age in [0, 2, 8, 15, 30, 58, 80])
          for (var rank = 0; rank <= 7; rank++)
            PortraitData(seed: PortraitData.seedFor('$sex$age$rank'), sex: sex, age: age, rank: rank, mood: (age * 7) % 100, health: 100 - age),
    ];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: Wrap(children: [for (final d in cases) Portrait(d, size: 48)]),
        ),
      ),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 450)); // blinking + breathing
    }
    expect(tester.takeException(), isNull);
    expect(find.byType(Portrait), findsNWidgets(cases.length));
  });

  testWidgets('tapping a portrait shows a quip bubble that hides itself', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: Portrait(
            PortraitData(seed: 7, sex: 'f', age: 30, rank: 3),
            quips: const ['Fetch my horse!'],
          ),
        ),
      ),
    ));
    await tester.tap(find.byType(Portrait));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Fetch my horse!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Fetch my horse!'), findsNothing);
  });

  testWidgets('rank-up celebration plays and closes itself', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const Scaffold();
    })));
    showRankUpCelebration(ctx, title: 'Sir Aldric', rankName: 'Knight', portrait: PortraitData(seed: 1, sex: 'm', age: 30, rank: 3));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('KNIGHT'), findsOneWidget);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(find.text('KNIGHT'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('quips exist for every stage of life', () {
    for (final age in [1, 8, 15, 30, 70]) {
      for (var rank = 0; rank <= 7; rank++) {
        expect(quipsFor(age: age, rank: rank, happiness: 50, health: 80, married: false, children: 0), isNotEmpty);
      }
    }
  });
}
