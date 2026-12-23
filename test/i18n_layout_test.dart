// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medieval_life_simulator/app/store.dart';
import 'package:medieval_life_simulator/app/theme.dart';
import 'package:medieval_life_simulator/game/engine.dart';
import 'package:medieval_life_simulator/game/i18n.dart';
import 'package:medieval_life_simulator/game/models.dart';
import 'package:medieval_life_simulator/game/tuning.dart';
import 'package:medieval_life_simulator/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Spanish and Portuguese run longer than English. Plays the game at 360dp in
/// each language and visits every tab, so any overflow fails the test.
void main() {
  for (final lang in ['es', 'pt']) {
    group(lang, () {
      tearDown(() => I18n.use('en', const {}));

      Future<GameStore> start(WidgetTester tester, {GameState? state}) async {
        SharedPreferences.setMockInitialValues({'lang_v1': lang});
        tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        final store = GameStore();
        await tester.runAsync(store.init);
        expect(I18n.lang, lang);
        if (state != null) {
          store.state = state;
          store.engine = Engine(store.content, state);
        }
        await tester.pumpWidget(DynastyApp(store: store));
        await tester.pumpAndSettle();
        noError(tester);
        return store;
      }

      Future<void> resolveDialogs(WidgetTester tester) async {
        for (var guard = 0; guard < 10; guard++) {
          final cont = find.text(tr('Continue'));
          if (cont.evaluate().isNotEmpty) {
            await tester.ensureVisible(cont.first);
            await tester.pumpAndSettle();
            await tester.tap(cont.first);
            await tester.pumpAndSettle();
            continue;
          }
          final choices = find.descendant(of: find.byType(Panel), matching: find.byType(OutlinedButton));
          final enabled = choices.evaluate().where((e) => (e.widget as OutlinedButton).onPressed != null).toList();
          if (enabled.isEmpty) break;
          await tester.ensureVisible(find.byWidget(enabled.first.widget));
          await tester.pumpAndSettle();
          await tester.tap(find.byWidget(enabled.first.widget));
          await tester.pumpAndSettle();
        }
        noError(tester);
      }

      Future<void> visitTabs(WidgetTester tester) async {
        final tabs = find.byType(NavigationDestination);
        final n = tabs.evaluate().length;
        for (var i = 0; i < n; i++) {
          await tester.tap(tabs.at(i));
          await tester.pumpAndSettle();
          noError(tester, 'tab $i');
          // Scroll through the whole tab so lazily built rows get laid out.
          final scroll = find.byType(Scrollable);
          if (scroll.evaluate().isNotEmpty) {
            for (var k = 0; k < 8; k++) {
              await tester.drag(scroll.first, const Offset(0, -600));
              await tester.pumpAndSettle();
              noError(tester, 'tab $i scrolled');
            }
          }
        }
        await tester.tap(tabs.first);
        await tester.pumpAndSettle();
      }

      testWidgets('new life: home, birth, twenty years, every tab', (tester) async {
        await start(tester);
        expect(find.text(tr('FOUND A DYNASTY')), findsOneWidget);
        await tester.tap(find.text(tr('FOUND A DYNASTY')));
        await tester.pumpAndSettle();
        noError(tester);
        await tester.tap(find.text(tr('BEGIN YOUR LIFE')));
        await tester.pumpAndSettle();
        await resolveDialogs(tester);
        final age = find.text(tr('AGE  +1'));
        for (var year = 0; year < 20 && age.evaluate().isNotEmpty; year++) {
          tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).clearSnackBars();
          await tester.pumpAndSettle();
          await tester.tap(age);
          await tester.pumpAndSettle();
          await resolveDialogs(tester);
          if (year == 8 || year == 19) await visitTabs(tester);
        }
      });

      testWidgets('monarch save: realm, decrees, family tree, hall', (tester) async {
        final s = GameState.fromJson(jsonDecode(File('test/fixtures/save_v1_1.json').readAsStringSync()) as Map<String, dynamic>)
          ..gold = 60000
          ..generation = 3;
        final p = s.current;
        p.rank = Tuning.rankKing;
        s.world.monarch = p.titleEn;
        s.ancestors.addAll([
          Ancestor(name: 'Quinlan', sex: 'm', epithet: 'the Brief', rank: 5, birthYear: 1170, deathYear: 1205, cause: 'in battle against Ostreth', generation: 1, children: 1),
          Ancestor(
            name: 'Joan', sex: 'f', epithet: 'the Climber', rank: 7, birthYear: 1188, deathYear: 1240, cause: 'of old age', generation: 2, children: 1,
            startRank: 5, spouseName: 'Aldous', spouseSex: 'm',
            kin: [Kin(p.name, p.sex), const Kin('Mara', 'f', alive: false)],
            deeds: const ['You are crowned in the great cathedral. LONG LIVE THE QUEEN!'],
            heir: p.name,
          ),
        ]);
        final store = await start(tester, state: s);
        // Home: language picker and the Hall of Ancestors.
        await tester.ensureVisible(find.byIcon(Icons.language));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.language));
        await tester.pumpAndSettle();
        noError(tester);
        expect(find.text(tr('Phone language')), findsOneWidget);
        await tester.tapAt(const Offset(10, 10)); // dismiss
        await tester.pumpAndSettle();
        await tester.tap(find.text(tr('Hall of Ancestors')));
        await tester.pumpAndSettle();
        noError(tester);
        expect(find.text('Joan ${trEpithet('the Climber', 'f')}'), findsOneWidget);
        Navigator.of(tester.element(find.text(tr('Hall of Ancestors')).last)).pop();
        await tester.pumpAndSettle();

        await tester.tap(find.text(tr('CONTINUE')));
        await tester.pumpAndSettle();
        await visitTabs(tester);

        // Realm: issue a decree.
        final before = store.engine!.decreesLeft;
        final realm = find.byType(NavigationDestination).at(5);
        await tester.tap(realm);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text(tr('Hold court')), -300, scrollable: find.byType(Scrollable).first, maxScrolls: 60);
        await Scrollable.ensureVisible(tester.element(find.text(tr('Hold court'))), alignment: 0.5);
        await tester.pumpAndSettle();
        await tester.tap(find.text(tr('Hold court')));
        await tester.pumpAndSettle();
        await resolveDialogs(tester);
        expect(store.engine!.decreesLeft, lessThan(before), reason: 'decree issued');

        // Family tree and an ancestor's chronicle.
        await tester.scrollUntilVisible(find.text(tr('Family tree')), 300, scrollable: find.byType(Scrollable).first, maxScrolls: 60);
        await Scrollable.ensureVisible(tester.element(find.text(tr('Family tree'))), alignment: 0.5);
        await tester.pumpAndSettle();
        await tester.tap(find.text(tr('Family tree')));
        await tester.pumpAndSettle();
        noError(tester);
        await tester.tap(find.text('Joan ${trEpithet('the Climber', 'f')}').first);
        await tester.pumpAndSettle();
        noError(tester);
        expect(find.text(tr('FROM THE CHRONICLE')), findsOneWidget);
      });
    });
  }
}

/// Fails on any pending exception, printing the full diagnostics first (for an
/// overflow these name the widget chain that overflowed).
void noError(WidgetTester tester, [String? reason]) {
  final e = tester.takeException();
  if (e is FlutterError) debugPrint(e.toStringDeep());
  expect(e, isNull, reason: reason);
}
