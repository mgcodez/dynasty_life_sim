// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medieval_life_simulator/app/store.dart';
import 'package:medieval_life_simulator/app/theme.dart';
import 'package:medieval_life_simulator/game/engine.dart';
import 'package:medieval_life_simulator/game/models.dart';
import 'package:medieval_life_simulator/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Builds the real root widget exactly as main() does and plays through the UI.
/// Guards against startup failures unit tests miss (a MaterialApp
/// misconfiguration once shipped a black screen to Play review).
void main() {
  tabsSmoke();
  testWidgets('app starts, shows home, and plays several years', (tester) async {
    SharedPreferences.setMockInitialValues({});
    // Portraits animate forever; with "remove animations" on they stay still,
    // so pumpAndSettle can settle (and that accessibility path is covered).
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    // 360dp wide: the most common Android phone width (labels once wrapped here).
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final store = GameStore();
    await tester.runAsync(store.init);
    await tester.pumpWidget(DynastyApp(store: store));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('FOUND A DYNASTY'), findsOneWidget);

    await tester.tap(find.text('FOUND A DYNASTY'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('BEGIN YOUR LIFE'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('AGE  +1'), findsOneWidget);

    for (var year = 0; year < 12 && find.text('AGE  +1').evaluate().isNotEmpty; year++) {
      await tester.tap(find.text('AGE  +1'));
      await tester.pumpAndSettle();
      // Resolve every event dialog: pick the first enabled choice, then Continue.
      for (var guard = 0; guard < 10; guard++) {
        final cont = find.text('Continue');
        if (cont.evaluate().isNotEmpty) {
          await tester.tap(cont.first);
          await tester.pumpAndSettle();
          continue;
        }
        final choices = find.descendant(of: find.byType(Panel), matching: find.byType(OutlinedButton));
        final enabled = choices.evaluate().where((e) => (e.widget as OutlinedButton).onPressed != null).toList();
        if (enabled.isEmpty) break;
        await tester.tap(find.byWidget(enabled.first.widget));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    }
  });
}

/// Drives the v1.2 tabs (People, Estate, Realm, Activities) on a real save.
void tabsSmoke() {
  testWidgets('tabs: visit every tab, interact with family, buy property', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final store = GameStore();
    await tester.runAsync(store.init);
    store.state = GameState.fromJson(jsonDecode(File('test/fixtures/save_v1_1.json').readAsStringSync()) as Map<String, dynamic>)
      ..gold = 5000;
    store.engine = Engine(store.content, store.state!);
    await tester.pumpWidget(DynastyApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CONTINUE'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    Future<void> tab(String label) async {
      await tester.tap(find.widgetWithText(NavigationDestination, label));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'tab $label');
    }

    // Career: apply for the first open post on the job board.
    await tab('Career');
    expect(find.text('JOB BOARD'), findsOneWidget);
    final apply = find.widgetWithText(FilledButton, 'Apply');
    final openApply = apply.evaluate().where((e) => (e.widget as FilledButton).onPressed != null).toList();
    expect(openApply, isNotEmpty, reason: 'an adult should have some job open');
    await tester.ensureVisible(find.byWidget(openApply.first.widget));
    await tester.tap(find.byWidget(openApply.first.widget));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(store.engine!.careerActionUsed, isTrue);

    // People: spend time with the spouse.
    await tab('People');
    final spouse = store.state!.current.spouse!;
    final bondBefore = spouse.bond;
    await tester.tap(find.text(spouse.name).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spend time together'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(spouse.lastInteractionYear, store.state!.year);
    expect(spouse.bond, isNot(bondBefore));

    // Estate: buy the first property on offer that is affordable.
    await tab('Estate');
    final owned = store.state!.estate.values.fold(0, (a, b) => a + b);
    final buy = find.byWidgetPredicate((w) => w is FilledButton && w.onPressed != null);
    await tester.ensureVisible(buy.first);
    await tester.tap(buy.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(store.state!.estate.values.fold(0, (a, b) => a + b), owned + 1);

    // Realm: the path to the throne links to Activities.
    await tab('Realm');
    expect(find.text('PATH TO THE THRONE'), findsOneWidget);
    final go = find.text('Go to Activities');
    if (go.evaluate().isNotEmpty) {
      await tester.ensureVisible(go);
      await tester.tap(go);
      await tester.pumpAndSettle();
      expect(find.text('Ambition'), findsWidgets);
    }

    await tab('Activities');
    await tab('Life');
    expect(find.text('AGE  +1'), findsOneWidget);
  });
}
