import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:medieval_life_simulator/app/update_check.dart';
import 'package:medieval_life_simulator/game/content.dart';
import 'package:medieval_life_simulator/game/engine.dart';
import 'package:medieval_life_simulator/game/models.dart';
import 'package:medieval_life_simulator/game/tuning.dart';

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

    test('royal favour: one more decree once every slot is used, once a year', () {
      final s = Engine.newDynasty(content, 8, startRank: Tuning.rankKing);
      final e = Engine(content, s);
      s.current.age = 30;
      s.gold = 100000;
      void issue() {
        final d = e.decrees().firstWhere((v) => v.enabled);
        final inst = e.issueDecree(d.def)!;
        e.resolve(inst, inst.choices.firstWhere((c) => c.enabled).index);
      }

      expect(e.canGetRoyalFavour, isFalse, reason: 'decrees still left');
      for (var i = 0; i < Tuning.decreesPerYear; i++) {
        issue();
      }
      expect(e.decreesLeft, 0);
      expect(e.canGetRoyalFavour, isTrue);
      e.grantRoyalFavour();
      expect(e.decreeAllowance, Tuning.decreesPerYear + 1);
      expect(e.decreesLeft, 1);
      expect(e.canGetRoyalFavour, isFalse);
      issue();
      expect(e.decreesLeft, 0);
      expect(e.canGetRoyalFavour, isFalse, reason: 'once a year');
      e.grantRoyalFavour();
      expect(e.decreesLeft, 0);

      // Not for a duke, nor a king too young to rule.
      s.current.rank = 6;
      expect(e.canGetRoyalFavour, isFalse);
    });

    test('ancestral blessing: one more honour after the first, once a year', () {
      final s = Engine.newDynasty(content, 9);
      final e = Engine(content, s);
      s.current.age = 30;
      s.ancestors.add(Ancestor(
        name: 'Joan', sex: 'f', epithet: 'the Climber', rank: 1, birthYear: s.year - 70, deathYear: s.year - 20,
        cause: 'of old age', generation: 1, children: 1,
      ));
      final a = s.ancestors.last;
      expect(e.canGetBlessing, isFalse, reason: 'nothing honoured yet');
      e.honour(a, 'tomb');
      expect(e.honouredThisYear, isTrue);
      expect(e.canGetBlessing, isTrue);
      e.grantBlessing();
      expect(e.honouredThisYear, isFalse);
      expect(e.canGetBlessing, isFalse);
      expect(e.honourOptions(a).firstWhere((o) => o.id == 'tomb').enabled, isTrue);
      e.honour(a, 'tomb');
      expect(a.honours, 2);
      expect(e.honouredThisYear, isTrue);
      expect(e.canGetBlessing, isFalse, reason: 'once a year');
      expect(e.honour(a, 'tomb').text, 'Not now.');

      // The blessing does not carry over: next year starts fresh.
      e.ageUp();
      if (!s.current.alive) return;
      expect(e.honouredThisYear, isFalse);
      expect(e.canGetBlessing, isFalse);
      e.honour(a, 'tomb');
      expect(e.canGetBlessing, isTrue);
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
