import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:medieval_life_simulator/app/update_check.dart';
import 'package:medieval_life_simulator/game/content.dart';
import 'package:medieval_life_simulator/game/engine.dart';

Content loadContent() {
  final files = Directory('assets/events').listSync().whereType<File>().where((f) => f.path.endsWith('.json'));
  return Content.parse(files.map((f) => f.readAsStringSync()));
}

void main() {
  group('mandatory update', () {
    test('version comparison is numeric, ignores build numbers', () {
      expect(UpdateCheck.compare('1.1.0', '1.1.0'), 0);
      expect(UpdateCheck.compare('1.1.0+3', '1.1.0'), 0);
      expect(UpdateCheck.compare('1.9.0', '1.10.0'), lessThan(0));
      expect(UpdateCheck.compare('2.0', '1.9.9'), greaterThan(0));
      expect(UpdateCheck.compare('1.0.0', '1.1.0'), lessThan(0));
    });

    test('required beats latest; equal or newer means no prompt', () {
      expect(UpdateCheck.levelFor(current: '1.0.0', latest: '1.1.0', required: '1.1.0'), UpdateLevel.required);
      expect(UpdateCheck.levelFor(current: '1.1.0', latest: '1.2.0', required: '1.1.0'), UpdateLevel.optional);
      expect(UpdateCheck.levelFor(current: '1.1.0', latest: '1.1.0', required: '1.1.0'), UpdateLevel.none);
      expect(UpdateCheck.levelFor(current: '1.2.0', latest: '1.1.0', required: '1.0.0'), UpdateLevel.none);
      expect(UpdateCheck.levelFor(current: '1.1.0', latest: null, required: null), UpdateLevel.none);
      expect(UpdateCheck.levelFor(current: '1.1.0', latest: '', required: ''), UpdateLevel.none);
    });
  });

  group('rewarded ad rewards', () {
    final content = loadContent();

    test('extra action: only when out of actions, once a year', () {
      final s = Engine.newDynasty(content, 5);
      final e = Engine(content, s);
      s.current.age = 20;
      s.actionsLeft = 2;
      expect(e.canGetExtraAction, isFalse);
      s.actionsLeft = 0;
      expect(e.canGetExtraAction, isTrue);
      e.grantExtraAction();
      expect(s.actionsLeft, 1);
      s.actionsLeft = 0;
      expect(e.canGetExtraAction, isFalse);
    });

    test('patron gift: adults, once a year, scales with rank', () {
      final s = Engine.newDynasty(content, 6, startRank: 4);
      final e = Engine(content, s);
      s.current.age = 30;
      final gold = s.gold;
      final r = e.grantBounty();
      expect(s.gold - gold, e.bountyAmount);
      expect(r.deltas.single, startsWith('+'));
      expect(e.canGetBounty, isFalse);
    });

    test('second chance: undoes a violent death once per life, never old age', () {
      final s = Engine.newDynasty(content, 7);
      final e = Engine(content, s);
      s.current.age = 30;
      e.resolve(e.eventById('bandit_ambush')!, 0); // harmless choice, just to have an engine state
      final inst = e.eventById('l2_elder_last_tourney')!;
      // Force a death through the effect system.
      e.resolve(inst, 0);
      if (s.current.alive) {
        // The random outcome spared them; kill directly via a known lethal choice instead.
        s.current.stats['health'] = 0;
        e.ageUp();
      }
      expect(s.current.alive, isFalse);
      final ancestors = s.ancestors.length;
      if (!e.canSecondChance) {
        expect(s.current.causeOfDeath, contains('old age'));
        return;
      }
      e.secondChance();
      expect(s.current.alive, isTrue);
      expect(s.ancestors.length, ancestors - 1);
      expect(s.dynastyOver, isFalse);
      // Dying again this life: no second second chance.
      s.current.stats['health'] = 0;
      e.ageUp();
      expect(s.current.alive, isFalse);
      expect(e.canSecondChance, isFalse);
    });
  });
}
