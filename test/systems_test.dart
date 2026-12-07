import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:medieval_life_simulator/game/careers.dart';
import 'package:medieval_life_simulator/game/content.dart';
import 'package:medieval_life_simulator/game/engine.dart';
import 'package:medieval_life_simulator/game/estate.dart';
import 'package:medieval_life_simulator/game/models.dart';
import 'package:medieval_life_simulator/game/tuning.dart';

Content loadContent() {
  final files = Directory('assets/events').listSync().whereType<File>().where((f) => f.path.endsWith('.json'));
  return Content.parse(files.map((f) => f.readAsStringSync()));
}

GameState oldSave() =>
    GameState.fromJson(jsonDecode(File('test/fixtures/save_v1_1.json').readAsStringSync()) as Map<String, dynamic>);

void main() {
  final content = loadContent();

  group('save compatibility', () {
    test('a v1.1 save (no bonds, no estate) loads and keeps playing', () {
      final s = oldSave();
      expect(s.estate, isEmpty);
      expect(s.current.spouse!.bond, 65);
      expect(s.current.children.every((c) => c.bond == 65), isTrue);
      final e = Engine(content, s);
      for (var i = 0; i < 15 && s.current.alive; i++) {
        e.autoYear();
      }
      final again = GameState.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
      expect(again.toJson().toString(), s.toJson().toString());
    });
  });

  group('estate', () {
    test('children cannot buy, rank gates apply, gold is charged', () {
      final s = Engine.newDynasty(content, 11, startRank: 1);
      final e = Engine(content, s);
      s.gold = 10000;
      expect(e.estateBuyBlock(estateById['farmland']!), 'Too young to own property');
      s.current.age = 20;
      expect(e.estateBuyBlock(estateById['farmland']!), isNull);
      expect(e.estateBuyBlock(estateById['manor']!), startsWith('Requires'));
      e.buyEstate('farmland');
      expect(s.gold, 10000 - 40);
      expect(e.owned('farmland'), 1);
    });

    test('property earns every year and passes to the heir', () {
      final s = Engine.newDynasty(content, 12, startRank: 2);
      final e = Engine(content, s);
      s.current.age = 30;
      s.gold = 5000;
      e.buyEstate('workshop');
      e.buyEstate('workshop');
      expect(e.estateIncome, 40);
      // Selling returns 70% for property.
      final before = s.gold;
      e.sellEstate('workshop');
      expect(s.gold - before, 126);
      expect(e.owned('workshop'), 1);
      // Inheritance keeps the holdings.
      s.current.alive = false;
      e.succeed(Relative(name: 'Heir', sex: 'f', age: 20));
      expect(s.estate['workshop'], 1);
    });

    test('possessions apply their one-off boost once', () {
      final s = Engine.newDynasty(content, 13, startRank: 3);
      final e = Engine(content, s);
      s.current.age = 25;
      s.gold = 1000;
      final prestige = s.prestige;
      e.buyEstate('warhorse');
      expect(s.prestige, prestige + 4);
      expect(e.estateBuyBlock(estateById['warhorse']!), 'Already owned');
    });
  });

  group('people', () {
    GameState married() {
      final s = oldSave();
      s.gold = 1000;
      return s;
    }

    test('one interaction per person per year', () {
      final s = married();
      final e = Engine(content, s);
      final sp = s.current.spouse!;
      expect(e.interactionsFor(sp).every((i) => i.enabled), isTrue);
      final r = e.interact(sp, 'time');
      expect(r.deltas.any((d) => d.endsWith('Bond')), isTrue);
      expect(e.interactionsFor(sp).every((i) => !i.enabled), isTrue);
      expect(e.interact(sp, 'gift').text, 'Not now.');
    });

    test('gifts cost gold and raise the bond', () {
      final s = married();
      final e = Engine(content, s);
      final sp = s.current.spouse!..bond = 40;
      final gold = s.gold;
      e.interact(sp, 'gift');
      expect(s.gold, gold - e.giftCost);
      expect(sp.bond, greaterThan(40));
    });

    test('a neglected, unhappy spouse eventually leaves', () {
      var left = 0;
      for (var seed = 0; seed < 40; seed++) {
        final s = married();
        s.rngState = seed;
        s.current.stats['health'] = 100;
        final e = Engine(content, s);
        s.current.spouse!.bond = 5;
        for (var y = 0; y < 8 && s.current.alive && s.current.spouse != null; y++) {
          e.ageUp();
        }
        if (s.current.alive && s.current.spouse == null) left++;
      }
      expect(left, greaterThan(10));
    });
  });

  group('careers & schooling', () {
    GameState adult({int rank = 2, int wits = 60}) {
      final s = Engine.newDynasty(content, 21, startRank: rank);
      s.current
        ..age = 20
        ..stats['wits'] = wits
        ..stats['charm'] = 60
        ..stats['strength'] = 60;
      s.gold = 500;
      return s;
    }

    test('only entry rungs are open; requirements are enforced', () {
      final s = adult();
      final e = Engine(content, s);
      expect(e.jobApplyBlock(jobById['merchant']!), 'Earned by promotion');
      expect(e.jobApplyBlock(jobById['scribe']!), 'Requires Reading & writing');
      expect(e.jobApplyBlock(jobById['trader']!), isNull);
      s.current.credentials.add('letters');
      expect(e.jobApplyBlock(jobById['scribe']!), isNull);
    });

    test('one career move a year; a hired job pays every year', () {
      final s = adult();
      final e = Engine(content, s);
      var hired = false;
      for (var y = 0; y < 10 && !hired; y++) {
        e.applyForJob('trader');
        expect(e.jobApplyBlock(jobById['journeyman']!), isNotNull);
        hired = s.current.job == 'trader';
        if (!hired) {
          s.year++;
        }
      }
      expect(hired, isTrue);
      final gold = s.gold;
      s.current.stats['health'] = 100;
      e.ageUp();
      if (s.current.alive && s.current.job == 'trader') {
        expect(s.gold, greaterThanOrEqualTo(gold + jobById['trader']!.salary - 60));
        expect(s.current.jobYears, 1);
      }
    });

    test('hard work leads to promotion; slacking leads to dismissal', () {
      var promoted = 0, fired = 0;
      for (var seed = 0; seed < 30; seed++) {
        final s = adult()..rngState = seed;
        s.current.job = 'trader';
        final e = Engine(content, s);
        for (var y = 0; y < 8 && s.current.alive; y++) {
          s.current.stats['health'] = 100;
          e.ageUp();
          if (s.current.job == null) break;
          final acts = e.careerActions().where((a) => a.enabled).map((a) => a.id).toList();
          e.careerAction(acts.contains('promotion') ? 'promotion' : 'work_hard');
        }
        if (s.current.job == 'merchant' || s.current.job == 'merchant_prince') promoted++;

        final t = adult()..rngState = seed + 100;
        t.current.job = 'trader';
        final f = Engine(content, t);
        for (var y = 0; y < 8 && t.current.alive && t.current.job != null; y++) {
          t.current.stats['health'] = 100;
          f.ageUp();
          if (t.current.job != null) f.careerAction('slack');
        }
        if (t.current.job == null) fired++;
      }
      expect(promoted, greaterThan(15));
      expect(fired, greaterThan(15));
    });

    test('schooling takes years, costs gold each year and grants a credential', () {
      final s = adult();
      s.current.age = 8;
      final e = Engine(content, s);
      expect(e.enrol('parish_school').deltas, isNotEmpty);
      expect(s.current.flags, contains('studying'));
      for (var y = 0; y < 3; y++) {
        s.current.stats['health'] = 100;
        e.ageUp();
      }
      expect(s.current.credentials, contains('letters'));
      expect(s.current.enrolled, isNull);
      expect(s.current.flags, isNot(contains('studying')));
      // Next school now opens up (cathedral needs letters + Freeman).
      expect(e.schoolOptions().firstWhere((o) => o.$1.id == 'cathedral_school').$2, isNull);
    });

    test('every job is reachable: each rung exists below it', () {
      for (final j in jobs) {
        if (j.level == 1) continue;
        expect(jobs.any((k) => k.track == j.track && k.level == j.level - 1), isTrue, reason: j.id);
      }
    });

    test('career events fire for working players', () {
      final fired = <String>{};
      for (var seed = 1; seed <= 150; seed++) {
        final s = Engine.newDynasty(content, seed * 7);
        final e = Engine(content, s);
        for (var y = 0; y < 70 && s.current.alive; y++) {
          final before = s.current.log.length;
          e.autoYear();
          for (final ev in content.events.values.where((d) => d.id.startsWith('c3_'))) {
            if (s.current.cooldowns.containsKey(ev.id)) fired.add(ev.id);
          }
          expect(s.current.log.length, greaterThanOrEqualTo(before > 400 ? 0 : before - 1));
        }
      }
      final all = content.events.keys.where((k) => k.startsWith('c3_')).toSet();
      // ignore: avoid_print
      print('career events fired: ${fired.length}/${all.length}; missing: ${all.difference(fired)}');
      expect(fired.length, greaterThanOrEqualTo(all.length - 3));
    });

    test('old saves have no career and load fine', () {
      final s = oldSave();
      expect(s.current.job, isNull);
      expect(s.current.credentials, isEmpty);
    });
  });

  test('rank titles follow sex', () {
    expect(Tuning.rankTitle(7, 'f'), 'Queen');
    expect(Tuning.rankTitle(7, 'm'), 'King');
    expect(Tuning.rankTitle(5, 'f'), 'Countess');
    expect(Tuning.ranks.length, Tuning.ranksFemale.length);
  });

  test('every rank below King has a path to the next', () {
    final s = Engine.newDynasty(content, 3);
    final e = Engine(content, s);
    for (var r = 0; r < Tuning.rankKing; r++) {
      s.current.rank = r;
      expect(e.nextRankActivity(), isNotNull, reason: Tuning.ranks[r]);
    }
    s.current.rank = Tuning.rankKing;
    expect(e.nextRankActivity(), isNull);
  });

  test('balance with estate buying: the throne is not too easy', () {
    final kingGen = <int>[];
    var crashes = 0;
    for (var seed = 1; seed <= 250; seed++) {
      final s = Engine.newDynasty(content, seed * 104729);
      final e = Engine(content, s);
      var guard = 0;
      while (s.generation <= 12 && guard++ < 1500) {
        try {
          e.autoYear();
        } catch (_) {
          crashes++;
          break;
        }
        if (!s.current.alive) {
          if (s.ancestors.last.rank == Tuning.rankKing) break;
          final heirs = e.heirs();
          if (heirs.isNotEmpty) {
            e.succeed(heirs.first);
          } else if (e.canCallCousin) {
            e.succeedCousin();
          } else {
            break;
          }
        }
        if (s.current.rank == Tuning.rankKing) {
          kingGen.add(s.generation);
          break;
        }
      }
    }
    final avg = kingGen.isEmpty ? 0 : kingGen.reduce((a, b) => a + b) / kingGen.length;
    // ignore: avoid_print
    print('autoYear bot with estate: ${kingGen.length}/250 reach King, avg generation ${avg.toStringAsFixed(1)}');
    expect(crashes, 0);
    expect(avg, greaterThanOrEqualTo(3.5), reason: 'estate income makes the crown too easy');
  });
}
