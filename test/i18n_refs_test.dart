// Plays whole dynasties in Spanish and Portuguese and checks that the article
// marker used for titled names ("del Señor X", "pelo Rei Y") never reaches text
// the player sees. Prints a few sample lines for eyeballing.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:medieval_life_simulator/game/content.dart';
import 'package:medieval_life_simulator/game/engine.dart';
import 'package:medieval_life_simulator/game/i18n.dart';

void main() {
  final files = Directory('assets/events').listSync().whereType<File>().where((f) => f.path.endsWith('.json'));
  final content = Content.parse(files.map((f) => f.readAsStringSync()));

  tearDown(() => I18n.use('en', const {}));

  for (final lang in ['es', 'pt']) {
    test('$lang: titled names never leak the article marker', () {
      final table = (jsonDecode(File('assets/i18n/$lang.json').readAsStringSync()) as Map<String, dynamic>).cast<String, String>();
      I18n.use(lang, table);
      final samples = <String>{};
      void check(String t) {
        expect(t.contains('\u0001'), isFalse, reason: t);
        if (samples.length < 6 && RegExp(r'\b(del|al|do|da|pelo|pela|ao|à|no|na) (Rey|Reina|Señor|Señora|Rei|Rainha|Senhor|Senhora)\b').hasMatch(t)) samples.add(t);
      }

      for (var seed = 1; seed <= 40; seed++) {
        final s = Engine.newDynasty(content, seed * 104729);
        var e = Engine(content, s);
        var safety = 0;
        while (!s.dynastyOver && s.generation <= 6 && safety++ < 1500) {
          while (s.current.alive && safety++ < 1500) {
            for (final ev in e.ageUp()) {
              check(ev.text);
              for (final c in ev.choices) {
                check(c.text);
              }
              if (!s.current.alive) break;
              final ok = ev.choices.where((c) => c.enabled).toList();
              if (ok.isNotEmpty) e.resolve(ev, ev.auto ? 0 : ok[e.rng.range(0, ok.length - 1)].index);
            }
            while (s.current.alive && s.actionsLeft > 0) {
              final acts = e.activities().where((a) => a.enabled).toList();
              if (acts.isEmpty) break;
              check(e.titleOf(acts.first.def));
              final inst = e.startActivity(acts[e.rng.range(0, acts.length - 1)].def);
              if (inst == null) break;
              final ok = inst.choices.where((c) => c.enabled).toList();
              if (ok.isEmpty) continue;
              e.resolve(inst, ok[e.rng.range(0, ok.length - 1)].index);
            }
          }
          for (final l in s.current.log) {
            check(l.text);
          }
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
      }
      // ignore: avoid_print
      print('$lang samples:\n  ${samples.join('\n  ')}');
      expect(samples, isNotEmpty);
    });
  }
}
