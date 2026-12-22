// Translation coverage. Collects every translatable English key (content JSON,
// every string inside a tr(...) call in lib/, catalogs and dynamic keys) and
// checks each shipped language has them all with matching {placeholders}.
//
// I18N_DUMP=1 flutter test test/i18n_test.dart
//   writes build/i18n/keys.json and build/i18n/missing_<lang>.json.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:medieval_life_simulator/app/family_tree.dart';
import 'package:medieval_life_simulator/app/tabs.dart';
import 'package:medieval_life_simulator/game/careers.dart';
import 'package:medieval_life_simulator/game/engine.dart';
import 'package:medieval_life_simulator/game/estate.dart';
import 'package:medieval_life_simulator/game/i18n.dart';
import 'package:medieval_life_simulator/game/models.dart';
import 'package:medieval_life_simulator/game/tuning.dart';

const _contentFields = {'text', 'result', 'title', 'epithet', 'death', 'cat'};

void _walk(Object? o, Set<String> out) {
  if (o is Map) {
    o.forEach((k, v) {
      if (_contentFields.contains(k) && v is String && v.trim().isNotEmpty) out.add(v);
      _walk(v, out);
    });
  } else if (o is List) {
    for (final x in o) {
      _walk(x, out);
    }
  }
}

/// Every string literal inside each tr(...) call (map keys excluded; adjacent
/// literals joined, as Dart does).
Set<String> scanTrCalls(String src) {
  final out = <String>{};
  var i = 0;
  while (true) {
    final m = RegExp(r'(?<![\w.])tr\(').firstMatch(src.substring(i));
    if (m == null) break;
    var j = i + m.end;
    var depth = 1;
    final lits = <(int, int, String)>[]; // start, end, value
    while (j < src.length && depth > 0) {
      final c = src[j];
      if (c == "'" || c == '"') {
        final q = c;
        final start = j;
        final buf = StringBuffer();
        j++;
        while (j < src.length && src[j] != q) {
          if (src[j] == r'\') {
            buf.write(src[j + 1]);
            j += 2;
            continue;
          }
          buf.write(src[j]);
          j++;
        }
        lits.add((start, j + 1, buf.toString()));
        j++;
        continue;
      }
      if (c == '(' || c == '[' || c == '{') depth++;
      if (c == ')' || c == ']' || c == '}') depth--;
      j++;
    }
    // Join adjacent literals; drop map keys ('n': ...).
    for (var k = 0; k < lits.length; k++) {
      var (start, end, value) = lits[k];
      while (k + 1 < lits.length && src.substring(end, lits[k + 1].$1).trim().isEmpty) {
        k++;
        value += lits[k].$3;
        end = lits[k].$2;
      }
      final after = src.substring(end).trimLeft();
      final before = src.substring(0, start).trimRight();
      // A map key ({'n': ...}) sits after '{' or ',' and before ':'. A ternary's
      // then-branch (c ? 'a' : 'b') also precedes ':', but sits after '?'.
      bool isKeyAt(int litStart) {
        final b = src.substring(0, litStart).trimRight();
        return b.endsWith('{') || b.endsWith(',');
      }
      if (after.startsWith(':') && isKeyAt(start)) continue;
      // A map value ('n': '-$x') follows a quoted key and a colon; a ternary's
      // else-branch follows a colon after the then-branch.
      if (before.endsWith(':') && k > 0 && isKeyAt(lits[k - 1].$1)) {
        final pre = before.substring(0, before.length - 1).trimRight();
        if (pre.endsWith("'") || pre.endsWith('"')) continue;
      }
      // Code, not text: comparisons (x == 'en'), index lookups (st['wits']),
      // and .contains('flag') arguments.
      if (RegExp(r'(==|!=)\s*$').hasMatch(before) || after.startsWith('==') || after.startsWith('!=')) continue;
      if (before.endsWith('[') && after.startsWith(']')) continue;
      if (before.endsWith('contains(')) continue;
      // Interpolated literals are dynamic keys, covered by the extras list.
      if (value.contains(r'$')) continue;
      if (RegExp('[A-Za-z]').hasMatch(value)) out.add(value);
    }
    i = i + m.end;
  }
  return out;
}

Set<String> allKeys() {
  final keys = <String>{};
  for (final f in Directory('assets/events').listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
    _walk(jsonDecode(f.readAsStringSync()), keys);
  }
  for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
    keys.addAll(scanTrCalls(f.readAsStringSync()));
  }
  keys
    ..addAll(Tuning.ranks)
    ..addAll(Tuning.ranksFemale)
    ..addAll(statLabels.values)
    ..addAll(credentialNames.values)
    ..addAll(trackNames.values)
    ..addAll(engineEpithets)
    ..addAll(engineEpithets.map((e) => '♀$e'))
    ..addAll(Engine.naturalCauses)
    ..addAll(Engine.rankFamilies)
    ..addAll(activityCategoryOrder)
    ..addAll(familyFounders)
    ..addAll(['son', 'daughter', 'husband', 'wife'])
    ..addAll(['father', 'mother', 'grandfather', 'grandmother', 'great-grandfather', 'great-grandmother'])
    ..addAll(['great-great-grandfather', 'great-great-grandmother', 'ancestor'])
    ..addAll(['the Younger', 'the Elder', '♀the Younger', '♀the Elder'])
    ..addAll(['♀Serf', '♀Peasant'])
    ..addAll(['in battle against {enemy}', 'holding a bridge against {enemy}'])
    ..addAll(['King', 'Queen', 'Lord', 'Lady', 'Sir', 'Dame', 'Count', 'Countess', 'Duke', 'Duchess', 'House'].map((w) => '$w {name}'));
  for (final j in jobs) {
    keys..add(j.title)..add(j.description);
  }
  for (final p in programs) {
    keys..add(p.name)..add(p.description);
  }
  for (final e in estateCatalog) {
    keys..add(e.name)..add(e.description);
  }
  // Feminine forms of content epithets ("♀the Bold").
  final contentEpithets = <String>{};
  for (final f in Directory('assets/events').listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
    for (final m in RegExp(r'"epithet":\s*"([^"]+)"').allMatches(f.readAsStringSync())) {
      contentEpithets.add(m[1]!);
    }
  }
  keys.addAll(contentEpithets.map((e) => '♀$e'));
  // Implicit choice text of auto events is 'Continue' (already a UI key).
  keys.removeWhere((k) => k.trim().isEmpty);
  return keys;
}

Map<String, String> table(String lang) {
  final f = File('assets/i18n/$lang.json');
  return (jsonDecode(f.readAsStringSync()) as Map<String, dynamic>).map((k, v) => MapEntry(k, v as String));
}

void main() {
  final keys = allKeys();

  test('keys look sane', () {
    if (Platform.environment['I18N_DUMP'] == '1') {
      Directory('build/i18n').createSync(recursive: true);
      final sorted = keys.toList()..sort();
      File('build/i18n/keys.json').writeAsStringSync(const JsonEncoder.withIndent(' ').convert(sorted));
      for (final lang in ['es', 'pt']) {
        final t = table(lang);
        final missing = sorted.where((k) => !t.containsKey(k)).toList();
        File('build/i18n/missing_$lang.json').writeAsStringSync(const JsonEncoder.withIndent(' ').convert(missing));
      }
    }
    // ignore: avoid_print
    print('translatable keys: ${keys.length}, words: ${keys.fold(0, (a, k) => a + k.split(' ').length)}');
  });

  for (final lang in ['es', 'pt']) {
    test('$lang: every key translated, placeholders intact', () {
      final t = table(lang);
      final missing = keys.where((k) => !t.containsKey(k)).toList();
      final broken = <String>[];
      t.forEach((k, v) {
        if (I18n.placeholders(k).difference(I18n.placeholders(v)).isNotEmpty ||
            I18n.placeholders(v).difference(I18n.placeholders(k)).isNotEmpty) {
          broken.add('$k  →  $v');
        }
        if (v.trim().isEmpty) broken.add('EMPTY: $k');
      });
      expect(broken, isEmpty, reason: broken.take(20).join('\n'));
      expect(missing, isEmpty, reason: '${missing.length} missing, e.g. ${missing.take(10).join(' | ')}');
    });
  }

  test('tr fills placeholders and falls back to English', () {
    I18n.use('es', {'Hello {name}': 'Hola {name}'});
    expect(tr('Hello {name}', {'name': 'Ana'}), 'Hola Ana');
    expect(tr('Untranslated {x}', {'x': 1}), 'Untranslated 1');
    expect(trTitled('House Vane'), 'House {name}'.replaceAll('{name}', 'Vane')); // no table entry → English template
    I18n.use('en', const {});
    expect(trTitled('King Harald the Younger'), 'King Harald the Younger');
  });

  test('titled names take an article that merges with the preposition', () {
    String f(String text, Map<String, String> v) => Engine.fill(text, v);
    I18n.use('es', table('es'));
    expect(f('Ruled by {monarch}', {'monarch': trRef('King Casimir')}), 'Gobernado por el Rey Casimir');
    expect(f('{old} is dead. Long live {monarch}!', {'old': trRef('King Aldo'), 'monarch': trRef('Queen Joan')}),
        'El Rey Aldo ha muerto. ¡Larga vida a la Reina Joan!');
    expect(fixRefs('Robar del granero de ${trRef('Lord Ravel')}'), 'Robar del granero del Señor Ravel');
    expect(trRank('Serf', 'f'), 'Sierva');
    expect(trRank('Serf', 'm'), 'Siervo');
    I18n.use('pt', table('pt'));
    expect(f('Ruled by {monarch}', {'monarch': trRef('King Casimir')}), 'Governado pelo Rei Casimir');
    expect(f('Ruled by {monarch}', {'monarch': trRef('Queen Joan')}), 'Governado pela Rainha Joan');
    expect(fixRefs('Vida longa a ${trRef('King Aldo')}!'), 'Vida longa ao Rei Aldo!');
    expect(fixRefs('${trRef('Lord Ravel')} fica furioso.'), 'O Senhor Ravel fica furioso.');
    expect(trRank('Peasant', 'f'), 'Camponesa');
    I18n.use('en', const {});
    expect(f('Ruled by {monarch}', {'monarch': trRef('King Casimir')}), 'Ruled by King Casimir');
    expect(trRank('Serf', 'f'), 'Serf');
  });
}
