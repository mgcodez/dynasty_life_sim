import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:medieval_life_simulator/app/store.dart';
import 'package:medieval_life_simulator/game/content.dart';
import 'package:medieval_life_simulator/game/engine.dart';
import 'package:medieval_life_simulator/game/models.dart';
import 'package:medieval_life_simulator/game/tuning.dart';

Content loadContent() {
  final files = Directory('assets/events').listSync().whereType<File>().where((f) => f.path.endsWith('.json'));
  return Content.parse(files.map((f) => f.readAsStringSync()));
}

void main() {
  final content = loadContent();

  test('every event file is loaded by the app', () {
    final onDisk = Directory('assets/events')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .map((f) => f.uri.pathSegments.last.replaceAll('.json', ''))
        .toSet();
    expect(GameStore.eventFiles.toSet(), onDisk);
  });

  test('lib/game has no Flutter imports', () {
    for (final f in Directory('lib/game').listSync().whereType<File>()) {
      expect(f.readAsStringSync().contains('package:flutter'), isFalse, reason: f.path);
    }
  });

  test('content lint: followups exist, placeholders known, outcomes valid', () {
    const knownVars = {
      'name', 'title', 'house', 'rival', 'lord', 'monarch', 'kingdom', 'enemy', 'father', 'mother', 'spouse',
      'child', 'child_son', 'heir', 'rank', 'spouse_word',
    };
    const knownFx = {
      ...statKeys, 'gold', 'gold_pct', 'prestige', 'rank', 'flag', 'unflag', 'marry', 'birth', 'spouse_dies',
      'spouse_leaves', 'child_dies', 'epithet', 'followup', 'world', 'luck', 'death',
      'job_perf', 'lose_job', 'credential', 'loyalty', 'love', 'new_rival',
      'child_health', 'child_happiness', 'child_wits', 'child_charm', 'child_strength', 'child_piety',
    };
    const knownWorld = {'war', 'peace', 'plague', 'end_famine', 'end_plague'};
    final all = [...content.events.values, ...content.activities, ...content.decrees];
    final problems = <String>[];
    void checkText(String id, String t) {
      for (final m in RegExp(r'\{(\w+)\}').allMatches(t)) {
        if (!knownVars.contains(m[1])) problems.add('$id: unknown placeholder {${m[1]}}');
      }
    }

    for (final e in all) {
      checkText(e.id, e.text);
      checkText(e.id, e.title);
      for (final c in e.choices) {
        checkText(e.id, c.text);
        if (c.outcomes.isEmpty) problems.add('${e.id}: choice without outcomes');
        if (c.outcomes.last.p != null && c.outcomes.length > 1) problems.add('${e.id}: last outcome has p (no fallback)');
        for (final o in c.outcomes) {
          checkText(e.id, o.text);
          for (final k in o.effects.keys) {
            if (!knownFx.contains(k)) problems.add('${e.id}: unknown effect $k');
          }
          final w = o.effects['world'];
          if (w != null && !knownWorld.contains(w)) problems.add('${e.id}: unknown world effect $w');
          final f = o.effects['followup'];
          if (f != null && !content.events.containsKey(f)) problems.add('${e.id}: missing followup $f');
          if (o.text.contains('{child}') && !e.text.contains('{child}')) {
            problems.add('${e.id}: outcome uses {child} but event text does not pick one');
          }
          if (o.text.contains('{spouse}') && !e.text.contains('{spouse}') && e.req['married'] != true) {
            problems.add('${e.id}: outcome uses {spouse} without married req');
          }
        }
      }
    }
    for (final a in content.activities) {
      if (a.category == 'Other') problems.add('${a.id}: activity has no "cat"');
    }
    for (final d in content.decrees) {
      if (d.title.isEmpty) problems.add('${d.id}: decree has no title');
      if (d.rankMin != Tuning.rankKing) problems.add('${d.id}: decrees are for monarchs (rank_min 7)');
      if (d.choices.any((c) => c.text.isEmpty)) problems.add('${d.id}: decree choice without text');
    }
    final ids = [...content.events.keys, ...content.activities.map((a) => a.id), ...content.decrees.map((d) => d.id)];
    if (ids.length != ids.toSet().length) problems.add('duplicate ids across events, activities and decrees');
    expect(problems, isEmpty, reason: problems.join('\n'));
    // ignore: avoid_print
    print('Content: ${content.events.length} events, ${content.activities.length} activities, ${content.decrees.length} decrees');
  });

  test('save round-trips through JSON', () {
    final s = Engine.newDynasty(content, 42);
    final e = Engine(content, s);
    for (var i = 0; i < 30 && s.current.alive; i++) {
      e.autoYear();
    }
    final copy = GameState.fromJson(s.toJson());
    expect(copy.toJson().toString(), s.toJson().toString());
  });

  test('simulate 600 dynasties: no crashes, stats in range, balance report', () {
    var lives = 0, totalAge = 0, deadDynasties = 0, generationsSum = 0;
    final rankReached = List.filled(8, 0);
    final eventCounts = <String, int>{};
    final epithets = <String, int>{};
    var repeatsPerLife = 0.0;
    final kingGen = <int>[];

    for (var seed = 1; seed <= 600; seed++) {
      final s = Engine.newDynasty(content, seed * 7919);
      var e = Engine(content, s);
      var safety = 0;
      while (!s.dynastyOver && s.generation <= 12 && safety++ < 2000) {
        final seen = <String>{};
        var fired = 0;
        while (s.current.alive && safety++ < 2000) {
          final evs = e.ageUp();
          for (final ev in evs) {
            eventCounts[ev.def.id] = (eventCounts[ev.def.id] ?? 0) + 1;
            fired++;
            seen.add(ev.def.id);
            if (!s.current.alive) break;
            final enabled = ev.choices.where((c) => c.enabled).toList();
            if (enabled.isEmpty) continue;
            e.resolve(ev, ev.auto ? 0 : enabled[e.rng.range(0, enabled.length - 1)].index);
          }
          while (s.current.alive && s.actionsLeft > 0) {
            final acts = e.activities().where((a) => a.enabled).toList();
            if (acts.isEmpty) break;
            // Bias toward progression actions, like a real player.
            final prog = acts.where((a) => a.def.choices.any((c) => c.outcomes.any((o) => o.effects.containsKey('rank'))));
            final court = acts.where((a) => a.def.id == 'act_court' || a.def.id == 'act_child');
            final pick = prog.isNotEmpty && e.rng.chance(0.7)
                ? prog.first
                : court.isNotEmpty && e.rng.chance(0.6)
                    ? court.first
                    : acts[e.rng.range(0, acts.length - 1)];
            final inst = e.startActivity(pick.def);
            if (inst == null) break;
            final enabled = inst.choices.where((c) => c.enabled).toList();
            if (enabled.isEmpty) continue;
            e.resolve(inst, enabled[e.rng.range(0, enabled.length - 1)].index);
          }
          for (final k in statKeys) {
            final v = s.current.stats[k]!;
            expect(v >= 0 && v <= 100, isTrue, reason: '$k=$v');
          }
          expect(s.gold >= 0, isTrue);
        }
        lives++;
        totalAge += s.current.age;
        rankReached[s.current.rank]++;
        repeatsPerLife += fired - seen.length;
        final ep = s.ancestors.last.epithet;
        epithets[ep] = (epithets[ep] ?? 0) + 1;
        final heirs = e.heirs();
        if (heirs.isNotEmpty) {
          e.succeed(heirs.first);
        } else if (e.canCallCousin) {
          e.succeedCousin();
        } else {
          break;
        }
        e = Engine(content, s);
      }
      final firstKing = s.ancestors.indexWhere((a) => a.rank == Tuning.rankKing);
      if (firstKing >= 0) kingGen.add(s.ancestors[firstKing].generation);
      if (s.dynastyOver) deadDynasties++;
      generationsSum += s.generation;
    }
    final never = content.events.values.where((d) => d.weight > 0 && !eventCounts.containsKey(d.id)).map((d) => d.id);
    // ignore: avoid_print
    print('''
Lives: $lives  avg lifespan: ${(totalAge / lives).toStringAsFixed(1)}
Avg generations per dynasty: ${(generationsSum / 600).toStringAsFixed(1)}  ended: $deadDynasties/600
Final rank of each life: ${[for (var i = 0; i < 8; i++) '${Tuning.ranks[i]}=${rankReached[i]}'].join(' ')}
Dynasties reaching King: ${kingGen.length}/600, avg generation ${kingGen.isEmpty ? '-' : (kingGen.reduce((a, b) => a + b) / kingGen.length).toStringAsFixed(1)}
Repeated events per life: ${(repeatsPerLife / lives).toStringAsFixed(1)}
Never fired: ${never.join(', ')}
Epithets: ${(epithets.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => '${e.key}=${e.value}').join(', ')}
''');
  });
}
