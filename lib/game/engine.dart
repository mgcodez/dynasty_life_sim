import 'careers.dart';
import 'content.dart';
import 'estate.dart';
import 'i18n.dart';
import 'models.dart';
import 'names.dart';
import 'rng.dart';
import 'tuning.dart';

class ChoiceView {
  final int index;
  final String text;
  final bool enabled;
  final String? lockReason;
  ChoiceView(this.index, this.text, this.enabled, this.lockReason);
}

/// An event ready to show: text filled in, choices checked against the player.
class EventInstance {
  final EventDef def;
  final String text;
  final List<ChoiceView> choices;
  final Map<String, String> vars;
  final int? childIndex;
  EventInstance(this.def, this.text, this.choices, this.vars, this.childIndex);

  bool get auto => def.auto;
}

class OutcomeResult {
  final String text;
  final List<String> deltas;
  final bool died;
  OutcomeResult(this.text, this.deltas, this.died);
}

class InteractionView {
  final String id;
  final String label;
  final bool enabled;
  final String? reason;
  InteractionView(this.id, this.label, this.enabled, this.reason);
}

class ActivityView {
  final EventDef def;
  final bool enabled;
  final String? lockReason;
  ActivityView(this.def, this.enabled, this.lockReason);
}

/// All epithets the engine can award at death (content adds more).
const engineEpithets = [
  'the Headless', 'the Fallen', 'the Peasant King', 'the Crowned', 'the Brief', 'the Ancient', 'the Mighty',
  'the Wise', 'the Fair', 'the Pious', 'the Godless', 'the Miserable', 'the Merry', 'the Fruitful', 'the Rich',
  'the Penniless', 'the Climber', 'the Kinslayer', 'the Outlaw', 'the Unremarkable', 'the Sickly', 'the Hale',
  'the Lonely', 'the Faithful',
];

class Engine {
  final Content content;
  final GameState s;
  final Rng rng;

  Engine(this.content, this.s) : rng = Rng(s.rngState);

  Person get p => s.current;

  void _sync() => s.rngState = rng.state;

  // ---------------------------------------------------------------- creation

  static GameState newDynasty(Content content, int seed,
      {String? houseName, String? firstName, String? sex, int? startRank, Map<String, int>? stats}) {
    final rng = Rng(seed);
    final rank = startRank ?? _weighted(rng, Tuning.startRankWeights);
    final house = (houseName == null || houseName.trim().isEmpty) ? rng.pick(Names.houses) : houseName.trim();
    final kingdom = rng.pick(Names.kingdoms);
    final enemy = rng.pick(Names.kingdoms.where((k) => k != kingdom).toList());
    final theSex = sex ?? (rng.chance(0.5) ? 'm' : 'f');
    final year = rng.range(1180, 1260);
    final person = Person(
      name: (firstName == null || firstName.trim().isEmpty)
          ? rng.pick(theSex == 'm' ? Names.male : Names.female)
          : firstName.trim(),
      sex: theSex,
      age: 0,
      birthYear: year,
      stats: stats ?? {for (final k in statKeys) k: k == 'health' ? rng.range(60, 100) : rng.range(15, 85)},
      luck: rng.range(10, 90),
      rank: rank,
      fatherName: rng.pick(Names.male),
      motherName: rng.pick(Names.female),
    );
    final state = GameState(
      rngState: rng.state,
      house: house,
      rivalHouse: 'House ${rng.pick(Names.rivalHouses)}',
      lordName: rng.pick(Names.lords),
      heraldry: Heraldry(rng.range(0, 5), rng.range(0, 5), rng.range(0, 5), rng.range(0, 11)),
      prestige: rank * 3,
      gold: Tuning.startGoldByRank[rank],
      generation: 1,
      year: year,
      world: World(kingdom: kingdom, enemyKingdom: enemy, monarch: _newMonarchName(rng), monarchAge: rng.range(20, 60)),
      current: person,
      foundingRank: rank,
    );
    final e = Engine(content, state);
    e._log(
        tr(person.sex == 'm'
                ? 'You are born a son of House {house}, to {father} and {mother}, {family} in the kingdom of {kingdom}.'
                : 'You are born a daughter of House {house}, to {father} and {mother}, {family} in the kingdom of {kingdom}.',
            {'house': house, 'father': person.fatherName, 'mother': person.motherName, 'family': tr(_rankArticle(rank)), 'kingdom': kingdom}),
        major: true);
    e._sync();
    return state;
  }

  /// "...born to X and Y, {family} in the kingdom of Z" by starting rank.
  static const rankFamilies = ['serfs', 'peasants', 'free townsfolk', 'a knightly family', 'lords', 'nobles', 'nobles', 'royalty'];

  /// Natural death causes (stored in English; translated for display).
  static const naturalCauses = [
    'of old age', 'of illness', 'of the plague', 'of a failing heart', 'of a winter chill', 'of a childhood fever',
    'of the coughing sickness', 'of a fever', 'of a festering wound', 'of the bloody flux', 'after a fall from a horse',
    'of a bad oyster', 'of their wounds',
  ];

  static String _rankArticle(int rank) {
    return rankFamilies[rank];
  }

  static String _newMonarchName(Rng rng) => rng.chance(0.75)
      ? 'King ${rng.pick(Names.kingNames)} ${rng.pick(Names.regnal)}'
      : 'Queen ${rng.pick(Names.queenNames)} ${rng.pick(Names.regnal)}';

  static int _weighted(Rng rng, List<int> weights) {
    final total = weights.fold(0, (a, b) => a + b);
    var roll = rng.range(0, total - 1);
    for (var i = 0; i < weights.length; i++) {
      roll -= weights[i];
      if (roll < 0) return i;
    }
    return weights.length - 1;
  }

  // ---------------------------------------------------------------- year

  int get actionsPerYear {
    if (p.age < Tuning.actionsMinAge) return 0;
    if (p.age < 14) return Tuning.actionsChild;
    return Tuning.actionsAdult;
  }

  /// Advances one year. Returns the events to show, in order. If the player
  /// dies of natural causes this returns an empty list and `p.alive` is false.
  List<EventInstance> ageUp() {
    if (!p.alive) return const [];
    s.year++;
    p.age++;
    _worldTick();
    _familyTick();

    if (p.age >= Tuning.adultAge) {
      var income = Tuning.incomeByRank[p.rank];
      if (s.world.famine > 0) income = (income * 0.6).round();
      s.gold += income;
      s.prestige += Tuning.prestigeByRank[p.rank];
    }
    _estateTick();
    _careerTick();
    _bondTick();
    _reignTick();
    p.addStat('health', -Tuning.healthDecay(p.age));
    if (s.world.famine > 0 && p.rank <= 1) p.addStat('health', -2);
    // Happiness drifts slowly toward the middle.
    final h = p.stats['happiness']!;
    if (h > 60) p.addStat('happiness', -1);
    if (h < 40) p.addStat('happiness', 1);

    if (_mortalityCheck()) {
      _sync();
      return const [];
    }

    s.actionsLeft = actionsPerYear;
    final out = <EventInstance>[];
    final queued = List<String>.from(s.followups);
    s.followups.clear();
    for (final id in queued) {
      final def = content.events[id];
      if (def == null) continue;
      final inst = _instantiate(def, ignoreReq: true);
      if (inst != null) out.add(inst);
    }
    if (out.length < 2 && p.age >= 1) {
      final first = _pickRandomEvent(exclude: out.map((e) => e.def.id).toSet());
      if (first != null) out.add(first);
      if (p.age >= 12 && out.length < 2 && rng.chance(0.3)) {
        final second = _pickRandomEvent(exclude: out.map((e) => e.def.id).toSet());
        if (second != null) out.add(second);
      }
    }
    _sync();
    return out;
  }

  void _worldTick() {
    final w = s.world;
    if (w.war > 0) {
      w.war--;
      if (w.war == 0) _log(tr('The war with {enemy} ends with an uneasy peace.', {'enemy': w.enemyKingdom}));
    } else if (rng.chance(Tuning.warStartChance)) {
      w.war = rng.range(2, 6);
      _log(tr('War! {kingdom} and {enemy} take up arms.', {'kingdom': w.kingdom, 'enemy': w.enemyKingdom}), major: true);
    }
    if (w.plague > 0) {
      w.plague--;
      if (w.plague == 0) _log(tr('The plague finally burns itself out.'));
    } else if (rng.chance(Tuning.plagueStartChance)) {
      w.plague = rng.range(1, 3);
      _log(tr('Plague sweeps through {kingdom}. The bells toll day and night.', {'kingdom': w.kingdom}), major: true);
    }
    if (w.famine > 0) {
      w.famine--;
    } else if (rng.chance(Tuning.famineStartChance)) {
      w.famine = rng.range(1, 2);
      _log(tr('The harvest fails. Famine grips the land.'), major: true);
    }
    if (p.rank == Tuning.rankKing) {
      w.monarch = p.titleEn;
      return;
    }
    w.monarchAge++;
    if (rng.chance(Tuning.baseMortality(w.monarchAge) * 1.2 + (w.war > 0 ? 0.01 : 0))) {
      final old = w.monarch;
      w.monarch = _newMonarchName(rng);
      w.monarchAge = rng.range(16, 45);
      _log(fixRefs(tr('{old} is dead. Long live {monarch}!', {'old': trRef(old), 'monarch': trRef(w.monarch)})));
    }
  }

  void _familyTick() {
    final sp = p.spouse;
    if (sp != null && sp.alive) {
      sp.age++;
      final risk = Tuning.baseMortality(sp.age) * Tuning.healthFactor(sp.stats['health']!) +
          (s.world.plague > 0 ? Tuning.plagueMortality : 0);
      if (rng.chance(risk)) {
        sp.alive = false;
        p.addStat('happiness', -20);
        _log(
            tr(
                s.world.plague > 0
                    ? (sp.sex == 'm' ? 'Your husband {name} dies of the plague. You grieve.' : 'Your wife {name} dies of the plague. You grieve.')
                    : (sp.sex == 'm' ? 'Your husband {name} dies. You grieve.' : 'Your wife {name} dies. You grieve.'),
                {'name': sp.name}),
            major: true);
      } else if (sp.age >= 45) {
        sp.stats['health'] = (sp.stats['health']! - Tuning.healthDecay(sp.age)).clamp(0, 100);
      }
    }
    for (final c in p.children.where((c) => c.alive)) {
      c.age++;
      final risk = Tuning.baseMortality(c.age) + (s.world.plague > 0 ? Tuning.plagueMortality * 0.7 : 0);
      if (rng.chance(risk * 0.8)) {
        c.alive = false;
        p.addStat('happiness', -18);
        _log(
            tr(
                s.world.plague > 0
                    ? (c.sex == 'm' ? 'Your son {name} dies at {age} of the plague.' : 'Your daughter {name} dies at {age} of the plague.')
                    : (c.sex == 'm' ? 'Your son {name} dies at {age} of a fever.' : 'Your daughter {name} dies at {age} of a fever.'),
                {'name': c.name, 'age': c.age}),
            major: true);
      } else if (c.age < 18) {
        // Children grow into their potential.
        for (final k in ['wits', 'strength', 'charm']) {
          if (rng.chance(0.4)) c.stats[k] = (c.stats[k]! + 1).clamp(0, 100);
        }
      }
    }
    if (p.married && _fertile && rng.chance(Tuning.passiveBirthChance)) {
      _birth();
    }
  }

  bool get _fertile {
    final sp = p.spouse;
    if (sp == null || !sp.alive) return false;
    final motherAge = p.sex == 'f' ? p.age : sp.age;
    return motherAge >= Tuning.fertileMin && motherAge <= Tuning.fertileMax && p.livingChildren.length < 12;
  }

  bool _mortalityCheck() {
    final health = p.stats['health']!;
    if (health <= 0) {
      _die(p.age > 55 ? 'of old age' : 'of illness');
      return true;
    }
    var risk = Tuning.baseMortality(p.age) * Tuning.healthFactor(health);
    if (s.world.plague > 0) risk += Tuning.plagueMortality * (p.rank >= 4 ? 0.5 : 1.0);
    risk *= 1.15 - p.luck / 200; // luck shaves up to ~35%
    if (rng.chance(risk)) {
      String cause;
      if (s.world.plague > 0 && rng.chance(0.6)) {
        cause = 'of the plague';
      } else if (p.age >= 60) {
        cause = rng.pick(['of old age', 'of old age', 'of a failing heart', 'of a winter chill']);
      } else if (p.age < 5) {
        cause = rng.pick(['of a childhood fever', 'of the coughing sickness']);
      } else {
        cause = rng.pick(['of a fever', 'of a festering wound', 'of the bloody flux', 'after a fall from a horse', 'of a bad oyster']);
      }
      _die(cause);
      return true;
    }
    return false;
  }

  // ---------------------------------------------------------------- events

  EventInstance? _pickRandomEvent({Set<String> exclude = const {}}) {
    final pool = <EventInstance>[];
    final weights = <int>[];
    for (final def in content.events.values) {
      if (def.weight <= 0 || exclude.contains(def.id)) continue;
      final inst = _instantiate(def);
      if (inst != null) {
        pool.add(inst);
        weights.add(def.weight);
      }
    }
    if (pool.isEmpty) return null;
    final picked = pool[_weighted(rng, weights)];
    _markFired(picked.def);
    return picked;
  }

  void _markFired(EventDef def) {
    p.cooldowns[def.id] = p.age;
    if (def.once) p.fired.add(def.id);
  }

  bool _eligible(EventDef def) {
    if (p.age < def.minAge || p.age > def.maxAge) return false;
    if (p.rank < def.rankMin || p.rank > def.rankMax) return false;
    if (def.once && p.fired.contains(def.id)) return false;
    final last = p.cooldowns[def.id];
    if (last != null && p.age - last < (def.cooldown ?? Tuning.defaultCooldown)) return false;
    return lockReason(def.req) == null;
  }

  EventInstance? _instantiate(EventDef def, {bool ignoreReq = false}) {
    if (!ignoreReq && !_eligible(def)) return null;
    final usesSpouse = def.text.contains('{spouse}');
    if (usesSpouse && !p.married) return null;
    int? childIndex;
    if (def.text.contains('{child}')) {
      final minAge = (def.req['child_min_age'] as num?)?.toInt() ?? 0;
      final maxAge = (def.req['child_max_age'] as num?)?.toInt() ?? 200;
      final idx = <int>[];
      for (var i = 0; i < p.children.length; i++) {
        final c = p.children[i];
        if (c.alive && c.age >= minAge && c.age <= maxAge) idx.add(i);
      }
      if (idx.isEmpty) return null;
      childIndex = rng.pick(idx);
    }
    final vars = _vars(childIndex);
    final choices = <ChoiceView>[];
    for (var i = 0; i < def.choices.length; i++) {
      final c = def.choices[i];
      var reason = lockReason(c.req);
      if (reason == null && c.cost > s.gold) reason = tr('Needs {n} gold', {'n': c.cost});
      choices.add(ChoiceView(i, fill(c.text, vars), reason == null, reason));
    }
    return EventInstance(def, fill(def.text, vars), choices, vars, childIndex);
  }

  Map<String, String> _vars(int? childIndex) {
    final child = childIndex == null ? null : p.children[childIndex];
    final heir = p.livingChildren.isEmpty ? null : (p.livingChildren..sort((a, b) => b.age.compareTo(a.age))).first;
    return {
      'name': p.name,
      'title': p.title,
      'house': tr('House {name}', {'name': s.house}),
      'rival': trTitled(s.rivalHouse),
      'lord': trRef(s.lordName),
      'monarch': trRef(s.world.monarch),
      'kingdom': s.world.kingdom,
      'enemy': s.world.enemyKingdom,
      'father': p.fatherName,
      'mother': p.motherName,
      'spouse': p.spouse?.name ?? '',
      'child': child?.name ?? '',
      'child_son': child == null ? '' : tr(child.sex == 'm' ? 'son' : 'daughter'),
      'heir': heir?.name ?? '',
      'rank': p.rankName,
      'spouse_word': p.spouse == null ? '' : tr(p.spouse!.sex == 'm' ? 'husband' : 'wife'),
    };
  }

  /// An activity or decree title with its placeholders filled in.
  String titleOf(EventDef def) => fill(def.title, _vars(null));

  /// Translates content text (English is the key) and fills its placeholders.
  static String fill(String text, Map<String, String> vars) =>
      fixRefs(tr(text).replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => vars[m[1]] ?? m[0]!));

  /// Null when [req] is met, otherwise a short human-readable reason.
  String? lockReason(Map<String, dynamic> req) {
    for (final e in req.entries) {
      final k = e.key;
      final v = e.value;
      switch (k) {
        case 'gold_min':
          if (s.gold < (v as num)) return tr('Needs {n} gold', {'n': v});
        case 'gold_max':
          if (s.gold > (v as num)) return tr('Too wealthy');
        case 'prestige_min':
          if (s.prestige < (v as num)) return tr('Needs {n} prestige', {'n': v});
        case 'married':
          if (p.married != v) return tr(v == true ? 'Must be married' : 'Must be unmarried');
        case 'has_child':
          if (p.livingChildren.isNotEmpty != v) return tr(v == true ? 'Needs a child' : 'Must be childless');
        case 'fertile':
          if (_fertile != v) return tr('Not possible now');
        case 'flag':
          for (final f in (v is List ? v : [v])) {
            if (!p.flags.contains(f)) return tr('Not available');
          }
        case 'not_flag':
          for (final f in (v is List ? v : [v])) {
            if (p.flags.contains(f)) return tr('Not available');
          }
        case 'world':
          final w = s.world;
          final ok = switch (v) {
            'war' => w.war > 0,
            'plague' => w.plague > 0,
            'famine' => w.famine > 0,
            'peace' => w.war == 0,
            _ => true,
          };
          if (!ok) {
            return switch (v) {
              'war' => tr('Only in time of war'),
              'plague' => tr('Only during a plague'),
              'famine' => tr('Only during a famine'),
              'peace' => tr('Only in peacetime'),
              _ => tr('Not now'),
            };
          }
        case 'sex':
          if (p.sex != v) return tr('Not available');
        case 'rank_min':
          if (p.rank < (v as num)) return tr('Requires {rank}', {'rank': tr(Tuning.ranks[v.toInt()])});
        case 'rank_max':
          if (p.rank > (v as num)) return tr('Beneath your station');
        case 'age_min':
          if (p.age < (v as num)) return tr('Requires age {n}', {'n': v});
        case 'has_job':
          if ((p.job != null) != v) return tr(v == true ? 'Needs an occupation' : 'Must be without work');
        case 'track':
          if (p.job == null || jobById[p.job]?.track != v) return tr('Not in your line of work');
        case 'credential':
          if (!p.credentials.contains(v)) return tr('Requires {rank}', {'rank': tr(credentialNames[v] ?? '$v')});
        case 'not_king':
          if (p.rank == Tuning.rankKing) return tr('Not for a monarch');
        case 'loyalty_min':
          if (s.loyalty < (v as num)) return tr('The lords will not stand for it');
        case 'loyalty_max':
          if (s.loyalty > (v as num)) return tr('Not now');
        case 'love_min':
          if (s.love < (v as num)) return tr('The people will not stand for it');
        case 'love_max':
          if (s.love > (v as num)) return tr('Not now');
        case 'child_min_age':
        case 'child_max_age':
          final minA = (req['child_min_age'] as num?)?.toInt() ?? 0;
          final maxA = (req['child_max_age'] as num?)?.toInt() ?? 200;
          if (!p.livingChildren.any((c) => c.age >= minA && c.age <= maxA)) return tr('Needs a child of age');
        default:
          if (k.endsWith('_min') || k.endsWith('_max')) {
            final stat = k.substring(0, k.length - 4);
            if (statKeys.contains(stat)) {
              final val = p.stats[stat]!;
              if (k.endsWith('_min') && val < (v as num)) return tr('Requires {stat} {n}', {'stat': tr(statLabels[stat]!), 'n': v});
              if (k.endsWith('_max') && val > (v as num)) return tr('Too much {stat}', {'stat': tr(statLabels[stat]!)});
            }
          }
      }
    }
    return null;
  }

  /// Applies the chosen option. For auto events pass index 0.
  OutcomeResult resolve(EventInstance ev, int choiceIndex) {
    final choice = ev.def.choices[choiceIndex];
    // Gold may have changed since the event was shown; never go below zero.
    final paid = choice.cost > s.gold ? s.gold : choice.cost;
    s.gold -= paid;
    final deltas = <String>[if (paid > 0) tr('{n} Gold', {'n': '-$paid'})];
    final outcome = _rollOutcome(choice.outcomes);
    final text = fill(outcome.text, ev.vars);
    final died = _apply(outcome.effects, ev, deltas);
    final logText = text.isNotEmpty ? text : ev.text;
    if (!died) _log(logText, major: outcome.effects.containsKey('rank') || outcome.effects.containsKey('marry'));
    _sync();
    return OutcomeResult(text, deltas, died);
  }

  OutcomeDef _rollOutcome(List<OutcomeDef> outcomes) {
    for (final o in outcomes) {
      if (o.p == null) return o;
      var prob = o.p!;
      o.mod.forEach((k, coef) {
        final v = switch (k) {
          'luck' => p.luck,
          'prestige' => s.prestige.clamp(0, 150),
          'loyalty' => s.loyalty,
          'love' => s.love,
          _ => p.stats[k] ?? 50,
        };
        prob += coef * (v - 50);
      });
      if (rng.chance(prob.clamp(0.02, 0.97))) return o;
    }
    return outcomes.last;
  }

  /// Returns true if the player died.
  bool _apply(Map<String, dynamic> fx, EventInstance? ev, List<String> deltas) {
    String sign(int n) => n >= 0 ? '+$n' : '$n';
    for (final e in fx.entries) {
      final k = e.key;
      final v = e.value;
      if (statKeys.contains(k)) {
        final before = p.stats[k]!;
        var gain = (v as num).toInt();
        if (gain > 0 && k != 'health' && k != 'happiness' && before > 40) {
          // Gains shrink as the stat climbs: full at 40, ~half at 70, ~none near 100.
          final scaled = gain * (100 - before) / 60;
          gain = scaled.floor() + (rng.chance(scaled - scaled.floor()) ? 1 : 0);
        }
        p.addStat(k, gain);
        final d = p.stats[k]! - before;
        if (d != 0) deltas.add('${sign(d)} ${tr(statLabels[k]!)}');
        continue;
      }
      if (k.startsWith('child_') && statKeys.contains(k.substring(6)) && ev?.childIndex != null) {
        final c = p.children[ev!.childIndex!];
        final st = k.substring(6);
        c.stats[st] = (c.stats[st]! + (v as num).toInt()).clamp(0, 100);
        continue;
      }
      switch (k) {
        case 'gold':
          final before = s.gold;
          s.gold = (s.gold + (v as num).toInt()).clamp(0, 1 << 40);
          if (s.gold != before) deltas.add(tr('{n} Gold', {'n': sign(s.gold - before)}));
        case 'gold_pct':
          final d = (s.gold * (v as num)).round();
          s.gold = (s.gold + d).clamp(0, 1 << 40);
          if (d != 0) deltas.add(tr('{n} Gold', {'n': sign(d)}));
        case 'prestige':
          s.prestige = (s.prestige + (v as num).toInt()).clamp(0, 1 << 30);
          deltas.add(tr('{n} Prestige', {'n': sign(v.toInt())}));
        case 'rank':
          final before = p.rank;
          p.rank = (p.rank + (v as num).toInt()).clamp(0, Tuning.rankKing);
          if (p.rank != before) {
            deltas.add(tr('Rank: {rank}', {'rank': trRank(p.rankTitle, p.sex)}));
            if (p.rank == Tuning.rankKing) {
              // A new reign: the realm takes the measure of its monarch.
              s.world.monarch = p.titleEn;
              s.loyalty = Tuning.reignStart;
              s.love = Tuning.reignStart;
            } else if (before == Tuning.rankKing) {
              // Deposed: someone else takes the throne.
              s.world.monarch = _newMonarchName(rng);
              s.world.monarchAge = rng.range(25, 50);
            }
          }
        case 'loyalty':
          final before = s.loyalty;
          s.loyalty = (s.loyalty + (v as num).toInt()).clamp(0, 100);
          if (s.loyalty != before) deltas.add("${sign(s.loyalty - before)} Lords' loyalty");
        case 'love':
          final before = s.love;
          s.love = (s.love + (v as num).toInt()).clamp(0, 100);
          if (s.love != before) deltas.add("${sign(s.love - before)} People's love");
        case 'new_rival':
          final old = s.rivalHouse;
          final pool = Names.rivalHouses.map((h) => 'House $h').where((h) => h != old && h != 'House ${s.house}').toList();
          s.rivalHouse = rng.pick(pool);
          deltas.add(tr('New rival: {house}', {'house': trTitled(s.rivalHouse)}));
        case 'flag':
          for (final f in (v is List ? v : [v])) {
            p.flags.add(f as String);
          }
        case 'unflag':
          for (final f in (v is List ? v : [v])) {
            p.flags.remove(f);
          }
        case 'marry':
          if (!p.married) _marry();
          deltas.add(tr('Married {name}', {'name': p.spouse!.name}));
        case 'birth':
          if (_fertile) {
            final c = _birth();
            deltas.add(tr('Child: {name}', {'name': c.name}));
          }
        case 'spouse_dies':
          if (p.married) {
            p.spouse!.alive = false;
            deltas.add(tr('{name} died', {'name': p.spouse!.name}));
          }
        case 'spouse_leaves':
          if (p.married) {
            deltas.add(tr('{name} is gone', {'name': p.spouse!.name}));
            p.spouse = null;
          }
        case 'child_dies':
          if (ev?.childIndex != null) {
            final c = p.children[ev!.childIndex!];
            c.alive = false;
            deltas.add(tr('{name} died', {'name': c.name}));
          }
        case 'epithet':
          p.epithetHints.add(v as String);
        case 'followup':
          for (final f in (v is List ? v : [v])) {
            s.followups.add(f as String);
          }
        case 'world':
          if (v == 'war' && s.world.war == 0) s.world.war = rng.range(2, 5);
          if (v == 'peace') s.world.war = 0;
          if (v == 'plague' && s.world.plague == 0) s.world.plague = 2;
          if (v == 'end_famine') s.world.famine = 0;
          if (v == 'end_plague') s.world.plague = 0;
        case 'job_perf':
          if (p.job != null) {
            p.jobPerformance = (p.jobPerformance + (v as num).toInt()).clamp(0, 100);
            deltas.add('${v >= 0 ? '+' : ''}$v Performance');
          }
        case 'lose_job':
          if (p.job != null) {
            deltas.add(tr('Lost job: {job}', {'job': tr(jobById[p.job]?.title ?? '${p.job}')}));
            p.job = null;
          }
        case 'credential':
          p.credentials.add(v as String);
          deltas.add(tr('Learned: {what}', {'what': tr(credentialNames[v] ?? v)}));
        case 'luck':
          p.luck = (p.luck + (v as num).toInt()).clamp(0, 100);
        case 'death':
          _die(fill(v as String, ev?.vars ?? const {}));
          return true;
      }
    }
    if (p.stats['health']! <= 0) {
      _die('of their wounds');
      return true;
    }
    return false;
  }

  void _marry() {
    final spouseSex = p.sex == 'm' ? 'f' : 'm';
    p.spouse = Relative(
      name: rng.pick(spouseSex == 'm' ? Names.male : Names.female),
      sex: spouseSex,
      age: (p.age + rng.range(-5, 4)).clamp(Tuning.adultAge, 80),
      stats: {for (final k in statKeys) k: rng.range(25, 85)}..['health'] = rng.range(55, 95),
      bond: rng.range(62, 82),
    );
  }

  Relative _birth() {
    final sex = rng.chance(0.5) ? 'm' : 'f';
    final used = p.children.map((c) => c.name).toSet()..add(p.name);
    if (p.spouse != null) used.add(p.spouse!.name);
    final pool = (sex == 'm' ? Names.male : Names.female).where((n) => !used.contains(n)).toList();
    final name = pool.isEmpty ? rng.pick(sex == 'm' ? Names.male : Names.female) : rng.pick(pool);
    int inherit(String k) {
      final parentAvg = ((p.stats[k]! + (p.spouse?.stats[k] ?? 50)) / 2).round();
      return ((parentAvg + 50) / 2 + rng.range(-18, 18)).round().clamp(5, 95);
    }

    final child = Relative(
      name: name,
      sex: sex,
      age: 0,
      stats: {
        'health': rng.range(55, 100),
        'happiness': rng.range(40, 80),
        'wits': inherit('wits'),
        'charm': inherit('charm'),
        'strength': inherit('strength'),
        'piety': inherit('piety'),
      },
    );
    child.bond = rng.range(72, 90);
    p.children.add(child);
    p.addStat('happiness', 8);
    _log(
        tr(sex == 'm' ? 'A son, {name}, is born to you and {spouse}.' : 'A daughter, {name}, is born to you and {spouse}.',
            {'name': name, 'spouse': p.spouse?.name ?? tr('your spouse')}),
        major: true);
    return child;
  }

  /// Builds a specific event without eligibility checks (store screenshots, tests).
  EventInstance? eventById(String id) {
    final def = content.events[id];
    return def == null ? null : _instantiate(def, ignoreReq: true);
  }

  // ---------------------------------------------------------------- activities

  List<ActivityView> activities() {
    final out = <ActivityView>[];
    for (final a in content.activities) {
      if (p.age < a.minAge || p.age > a.maxAge) continue;
      if (p.rank < a.rankMin || p.rank > a.rankMax) continue;
      if (a.once && p.fired.contains(a.id)) continue;
      var reason = lockReason(a.req);
      final last = p.cooldowns[a.id];
      final cd = a.cooldown ?? 1; // by default each activity once per year
      if (reason == null && last != null && p.age - last < cd) {
        reason = cd == 1 ? tr('Done this year') : tr('Again in {n} yr', {'n': cd - (p.age - last)});
      }
      if (reason == null && a.auto && a.choices.first.cost > s.gold) reason = tr('Needs {n} gold', {'n': a.choices.first.cost});
      if (reason == null && s.actionsLeft <= 0) reason = tr('No actions left this year');
      out.add(ActivityView(a, reason == null, reason));
    }
    return out;
  }

  /// Spends an action and returns the activity as an event to resolve.
  EventInstance? startActivity(EventDef def) {
    if (s.actionsLeft <= 0) return null;
    final inst = _instantiate(def, ignoreReq: true);
    if (inst == null) return null;
    s.actionsLeft--;
    _markFired(def);
    _sync();
    return inst;
  }

  // ---------------------------------------------------------------- death & succession

  void _die(String cause) {
    p.alive = false;
    p.causeOfDeath = cause;
    final epithet = computeEpithet();
    final sp = p.spouse;
    s.ancestors.add(Ancestor(
      name: p.name,
      sex: p.sex,
      epithet: epithet,
      rank: p.rank,
      birthYear: p.birthYear,
      deathYear: s.year,
      cause: cause,
      generation: s.generation,
      children: p.livingChildren.length,
      startRank: p.startRank,
      spouseName: sp?.name,
      spouseSex: sp?.sex,
      kin: [for (final c in p.children) Kin(c.name, c.sex, alive: c.alive)],
      deeds: lifeHighlights(),
      job: p.job == null ? null : jobById[p.job]?.title,
    ));
    _log(tr('{title} dies {cause}, aged {age}.', {'title': p.title, 'cause': trCause(cause), 'age': p.age}), major: true);
    if (heirs().isEmpty && !canCallCousin) s.dynastyOver = true;
    _sync();
  }

  /// The big moments of the current life, for the life card and the family
  /// tree: the first two and the last three major chronicle entries.
  List<String> lifeHighlights() {
    final majors = p.log.where((e) => e.major).map((e) => e.text).toList();
    return majors.length <= 5 ? majors : [...majors.take(2), ...majors.skip(majors.length - 3)];
  }

  String computeEpithet() {
    final st = p.stats;
    final cause = p.causeOfDeath ?? '';
    if (cause.contains('executioner') || cause.contains('headsman')) return 'the Headless';
    if (cause.contains('battle')) return 'the Fallen';
    if (p.epithetHints.isNotEmpty) return p.epithetHints.last;
    if (p.rank == Tuning.rankKing && p.startRank <= 2) return 'the Peasant King';
    if (p.flags.contains('kinslayer')) return 'the Kinslayer';
    if (p.flags.contains('outlaw')) return 'the Outlaw';
    if (p.rank - p.startRank >= 2) return 'the Climber';
    if (p.age <= 20) return 'the Brief';
    if (p.age >= 85) return 'the Ancient';
    if (p.rank == Tuning.rankKing && p.startRank < Tuning.rankKing) return 'the Crowned';
    if (st['strength']! >= 85) return 'the Mighty';
    if (st['wits']! >= 85) return 'the Wise';
    if (st['charm']! >= 85) return 'the Fair';
    if (st['piety']! >= 85) return 'the Pious';
    if (st['piety']! <= 10) return 'the Godless';
    if (p.children.length >= 7) return 'the Fruitful';
    if (s.gold >= Tuning.incomeByRank[p.rank] * 25) return 'the Rich';
    if (s.gold < 5 && p.rank >= 3) return 'the Penniless';
    if (st['happiness']! <= 15) return 'the Miserable';
    if (st['happiness']! >= 85) return 'the Merry';
    if (p.spouse == null && p.age >= 40) return 'the Lonely';
    if (st['health']! >= 80 && p.age >= 60) return 'the Hale';
    if (st['health']! <= 15 && p.age < 45) return 'the Sickly';
    if (p.spouse != null && p.spouse!.alive && p.age >= 60) return 'the Faithful';
    return 'the Unremarkable';
  }

  List<Relative> heirs() =>
      p.children.where((c) => c.alive).toList()..sort((a, b) => b.age.compareTo(a.age));

  /// Noble houses (Knight and above) can pass to a distant cousin when there
  /// are no children, at the cost of one rank and half the house's prestige.
  bool get canCallCousin => heirs().isEmpty && p.rank >= 3;

  Relative cousinHeir() {
    final sex = rng.chance(0.5) ? 'm' : 'f';
    return Relative(
      name: rng.pick(sex == 'm' ? Names.male : Names.female),
      sex: sex,
      age: rng.range(16, 32),
      stats: {for (final k in statKeys) k: rng.range(25, 70)}..['health'] = rng.range(60, 95),
    );
  }

  /// Continue the dynasty through a distant cousin. Call only after death.
  void succeedCousin() {
    final rank = p.rank - 1;
    s.prestige = (s.prestige / 2).round();
    succeed(cousinHeir());
    s.ancestors.last.heirCousin = true;
    p.rank = rank;
    p.startRank = rank;
    p.flags.addAll(['father_dead', 'mother_dead']);
    _log(tr("With no children to inherit, a distant cousin claims the name of House {house}. Lesser lords mock the house's fall.", {'house': s.house}),
        major: true);
    _sync();
  }

  /// Continue the dynasty as [heir]. Call only after death.
  void succeed(Relative heir) {
    final old = p;
    if (s.ancestors.isNotEmpty && s.ancestors.last.name == old.name) s.ancestors.last.heir = heir.name;
    final siblings = old.children.where((c) => c.alive && c != heir).length;
    s.gold = (s.gold * Tuning.inheritanceShare).round();
    s.generation++;
    final next = Person(
      name: heir.name,
      sex: heir.sex,
      age: heir.age,
      birthYear: s.year - heir.age,
      stats: Map<String, int>.from(heir.stats)..['happiness'] = (heir.stats['happiness']! - 10).clamp(0, 100),
      luck: rng.range(10, 90),
      rank: old.rank,
      fatherName: old.sex == 'm' ? old.name : (old.spouse?.name ?? tr('an unknown man')),
      motherName: old.sex == 'f' ? old.name : (old.spouse?.name ?? tr('an unknown woman')),
    );
    next.flags.add(old.sex == 'm' ? 'father_dead' : 'mother_dead');
    if (old.spouse == null || !old.spouse!.alive) next.flags.add(old.sex == 'm' ? 'mother_dead' : 'father_dead');
    s.current = next;
    s.dynastyOver = false;
    final ancestor = s.ancestors.isNotEmpty ? s.ancestors.last : null;
    _log(
        tr('You inherit the leadership of House {house} from {who}.',
            {'house': s.house, 'who': ancestor == null ? old.title : '${old.title} ${trEpithet(ancestor.epithet, ancestor.sex)}'}),
        major: true);
    if (siblings > 0 && old.rank >= 3) s.followups.add('inheritance_dispute');
    if (heir.age < Tuning.adultAge) s.followups.add('regency');
    if (heir.bond >= 75) {
      next.addStat('happiness', 10);
      _log(tr("Your parent's love stays with you. You face the world with a full heart."));
    } else if (heir.bond < 30) {
      next.addStat('happiness', -8);
      _log(tr('Your parent was a stranger to you. You feel little grief, and that troubles you.'));
    }
    s.actionsLeft = actionsPerYear;
    _sync();
  }

  void _log(String text, {bool major = false}) {
    p.log.add(LogEntry(p.age, text, major: major));
    if (p.log.length > 400) p.log.removeAt(0);
  }

  // ---------------------------------------------------------------- estate

  int itemIncome(EstateItem item) {
    var inc = item.incomePerYear;
    if (item.farm && s.world.famine > 0) inc = (inc * 0.5).round();
    return inc;
  }

  int get estateIncome {
    var total = 0;
    s.estate.forEach((id, n) {
      final item = estateById[id];
      if (item != null) total += itemIncome(item) * n;
    });
    return total;
  }

  int get estatePrestige {
    var total = 0;
    s.estate.forEach((id, n) => total += (estateById[id]?.prestigePerYear ?? 0) * n);
    return total;
  }

  /// Prestige a year from the stone effigies raised to ancestors.
  int get effigyPrestige => s.ancestors.where((a) => a.effigy).length;

  void _estateTick() {
    final income = estateIncome;
    s.gold += income;
    s.prestige += estatePrestige + effigyPrestige;
    var joy = 0;
    s.estate.forEach((id, n) => joy += (estateById[id]?.happinessPerYear ?? 0) * n);
    if (joy > 0) p.addStat('happiness', joy);
  }

  int owned(String id) => s.estate[id] ?? 0;

  /// Null when [item] can be bought now, otherwise why not.
  String? estateBuyBlock(EstateItem item) {
    if (!p.alive) return tr('Not now');
    if (p.age < Tuning.adultAge) return tr('Too young to own property');
    if (p.rank < item.rankMin) return tr('Requires {rank}', {'rank': tr(Tuning.ranks[item.rankMin])});
    if (owned(item.id) >= item.max) return tr(item.max == 1 ? 'Already owned' : 'Own the most allowed');
    if (s.gold < item.cost) return tr('Needs {n} gold', {'n': item.cost});
    return null;
  }

  OutcomeResult buyEstate(String id) {
    final item = estateById[id]!;
    final block = estateBuyBlock(item);
    if (block != null) return OutcomeResult(block, const [], false);
    s.gold -= item.cost;
    s.estate[id] = owned(id) + 1;
    final deltas = <String>[tr('{n} Gold', {'n': '-${item.cost}'})];
    _apply(item.onBuy, null, deltas);
    if (item.incomePerYear > 0) deltas.add(tr('+{n} gold/yr', {'n': item.incomePerYear}));
    if (item.prestigePerYear > 0) deltas.add(tr('+{n} prestige/yr', {'n': item.prestigePerYear}));
    final text = item.property
        ? tr('You buy a {item}. {desc}', {'item': _lc(item.name), 'desc': tr(item.description)})
        : tr('You acquire {item}. {desc}', {'item': _a(item.name), 'desc': tr(item.description)});
    _log(text, major: item.cost >= 1000);
    _sync();
    return OutcomeResult(text, deltas, false);
  }

  OutcomeResult sellEstate(String id) {
    final item = estateById[id]!;
    if (owned(id) <= 0) return OutcomeResult(tr('You do not own that.'), const [], false);
    final n = owned(id) - 1;
    if (n == 0) {
      s.estate.remove(id);
    } else {
      s.estate[id] = n;
    }
    s.gold += item.sellPrice;
    final text = tr('You sell the {item} for {n} gold.', {'item': _lc(item.name), 'n': item.sellPrice});
    _log(text);
    _sync();
    return OutcomeResult(text, [tr('{n} Gold', {'n': '+${item.sellPrice}'})], false);
  }

  /// A job/estate/rank name as it sits mid-sentence: English adds "a"/"an" and
  /// lowercases; other languages use the translated name as-is.
  static String _a(String name) => I18n.lang == 'en' ? _article(name) : tr(name);
  static String _lc(String name) => I18n.lang == 'en' ? name.toLowerCase() : tr(name);

  static String _article(String name) {
    final lower = name.toLowerCase();
    return '${'aeiou'.contains(lower[0]) ? 'an' : 'a'} $lower';
  }

  // ---------------------------------------------------------------- people

  int get giftCost => (Tuning.incomeByRank[p.rank] ~/ 3).clamp(3, 1500);

  /// What the player can do with [r] this year. Each person: once per year.
  List<InteractionView> interactionsFor(Relative r) {
    final out = <InteractionView>[];
    final usedThisYear = r.lastInteractionYear == s.year;
    final busy = usedThisYear ? tr('Already spent time together this year') : null;
    final adultPlayer = p.age >= 14;
    void add(String id, String label, {String? block}) =>
        out.add(InteractionView(id, label, (busy ?? block) == null, busy ?? block));
    if (!r.alive || !p.alive) return out;
    add('time', tr(r.age < 6 ? 'Play together' : 'Spend time together'));
    add('gift', tr('Give a gift ({n} gold)', {'n': giftCost}),
        block: !adultPlayer ? tr('Too young') : (s.gold < giftCost ? tr('Needs {n} gold', {'n': giftCost}) : null));
    if (r.age >= 6) add('talk', tr('Have a heart-to-heart'));
    if (r.age >= 16) {
      add('money', tr('Ask for money'), block: !adultPlayer ? tr('Too young') : null);
      add('argue', tr('Air your grievances'));
    }
    return out;
  }

  OutcomeResult interact(Relative r, String id) {
    final allowed = interactionsFor(r).where((i) => i.id == id && i.enabled);
    if (allowed.isEmpty) return OutcomeResult(tr('Not now.'), const [], false);
    r.lastInteractionYear = s.year;
    final deltas = <String>[];
    void bond(int d) {
      final before = r.bond;
      r.bond = (r.bond + d).clamp(0, 100);
      final diff = r.bond - before;
      if (diff != 0) deltas.add(tr('{n} Bond', {'n': '${diff > 0 ? '+' : ''}$diff'}));
    }

    String text;
    final n = r.name;
    final young = r.age < 6;
    switch (id) {
      case 'time':
        bond(rng.range(7, 12));
        _apply({'happiness': 3}, null, deltas);
        text = young
            ? tr(rng.pick(['You and {n} build a tower of blocks. {n} knocks it over, shrieking with joy.',
                'You carry {n} on your shoulders to see the geese. {n} names every one of them.']), {'n': n})
            : tr(rng.pick(['You and {n} walk by the river until the sun goes down.',
                'You spend an afternoon with {n} at the fair. Honey cakes are eaten. Laughter is had.',
                'You and {n} sit by the fire and talk about nothing in particular. It is perfect.']), {'n': n});
      case 'gift':
        s.gold -= giftCost;
        deltas.add(tr('{n} Gold', {'n': '-$giftCost'}));
        bond(rng.range(12, 18));
        _apply({'happiness': 1}, null, deltas);
        text = young
            ? tr('You give {n} a carved wooden horse. It is never put down again.', {'n': n})
            : tr(rng.pick(['You give {n} a silver brooch. They wear it every day after.',
                'You surprise {n} with a fine new cloak. They pretend not to cry.',
                'You give {n} a book of ballads. They read it aloud to everyone, badly.']), {'n': n});
      case 'talk':
        final chance = (0.55 + (r.bond - 50) * 0.006 + (p.stats['charm']! - 50) * 0.004).clamp(0.15, 0.95);
        if (rng.chance(chance)) {
          bond(rng.range(5, 9));
          _apply({'wits': 1, 'happiness': 2}, null, deltas);
          text = tr(rng.pick(['A long heart-to-heart with {n}. You understand each other better now.',
              '{n} confides a secret fear. You listen. Something between you mends.']), {'n': n});
        } else {
          bond(-rng.range(4, 8));
          _apply({'happiness': -2}, null, deltas);
          text = tr(rng.pick(['Your talk with {n} turns into an argument about the goat. It is always the goat.',
              '{n} says you never listen. You were not listening, so you are not sure.']), {'n': n});
        }
      case 'money':
        final chance = (r.bond / 130).clamp(0.1, 0.8);
        if (rng.chance(chance)) {
          final amount = (Tuning.incomeByRank[p.rank] * 0.5).round().clamp(5, 3000);
          s.gold += amount;
          deltas.add(tr('{n} Gold', {'n': '+$amount'}));
          bond(-6);
          text = tr('{n} sighs and hands over a purse. "Don\'t spend it all on dice."', {'n': n});
        } else {
          bond(-8);
          text = tr('{n} refuses. "Ask your rich friends," they say, coldly.', {'n': n});
        }
      default: // argue
        bond(-rng.range(12, 18));
        _apply({'happiness': 2}, null, deltas);
        text = tr(rng.pick(['You tell {n} every single thing that has annoyed you for years. You feel lighter. They do not.',
            'A shouting match with {n}. The dog hides under the table.']), {'n': n});
    }
    _log(text);
    _sync();
    return OutcomeResult(text, deltas, false);
  }

  void _bondTick() {
    final family = [if (p.spouse != null && p.spouse!.alive) p.spouse!, ...p.livingChildren];
    for (final r in family) {
      // Neglect slowly cools a relationship.
      if (r.lastInteractionYear < s.year - 1) r.bond = (r.bond - 2).clamp(0, 100);
    }
    final sp = p.spouse;
    if (sp != null && sp.alive && sp.bond < 15 && rng.chance(0.25)) {
      p.spouse = null;
      p.addStat('happiness', -15);
      _log(tr('{name} has had enough. They pack their things and leave you for good.', {'name': sp.name}), major: true);
    }
    if (family.isNotEmpty) {
      final avg = family.fold(0, (a, r) => a + r.bond) / family.length;
      if (avg >= 75) p.addStat('happiness', 2);
      if (avg < 25) p.addStat('happiness', -2);
    }
  }

  // ---------------------------------------------------------------- careers & schooling

  bool get careerActionUsed => p.lastCareerYear == s.year;

  /// Null if [j] is open to the player right now (ignoring the ladder rule).
  String? jobRequirementBlock(Job j) {
    if (p.age < j.minAge) return tr('Requires age {n}', {'n': j.minAge});
    if (p.rank < j.rankMin) return tr('Requires {rank}', {'rank': tr(Tuning.ranks[j.rankMin])});
    if (p.rank > j.rankMax) return tr('Beneath your station');
    if (j.credential != null && !p.credentials.contains(j.credential)) return tr('Requires {rank}', {'rank': tr(credentialNames[j.credential]!)});
    if (p.stats[j.stat]! < j.statMin) return tr('Requires {stat} {n}', {'stat': tr(statLabels[j.stat]!), 'n': j.statMin});
    return null;
  }

  /// Null if the player may apply for [j] this year.
  String? jobApplyBlock(Job j) {
    if (p.job == j.id) return tr('Your current job');
    if (j.level > 1) return tr('Earned by promotion');
    if (p.age < 16 && p.enrolled != null) return tr('Finish your schooling first');
    final req = jobRequirementBlock(j);
    if (req != null) return req;
    if (careerActionUsed) return tr('Already made a career move this year');
    return null;
  }

  OutcomeResult applyForJob(String id) {
    final j = jobById[id]!;
    final block = jobApplyBlock(j);
    if (block != null) return OutcomeResult(block, const [], false);
    p.lastCareerYear = s.year;
    final chance = (0.55 + (p.stats[j.stat]! - 50) * 0.01 + (p.stats['charm']! - 50) * 0.004 + (p.luck - 50) * 0.002).clamp(0.15, 0.95);
    if (rng.chance(chance)) {
      final old = p.job == null ? null : jobById[p.job];
      p.job = id;
      p.jobYears = 0;
      p.jobPerformance = 50;
      p.addStat('happiness', 5);
      final text = old == null
        ? tr('You are taken on as {job}. {desc}', {'job': _a(j.title), 'desc': tr(j.description)})
        : tr('You leave your post as {old} to become {job}.', {'old': _a(old.title), 'job': _a(j.title)});
      _log(text, major: true);
      _sync();
      return OutcomeResult(text, [tr('New job: {job}', {'job': tr(j.title)}), tr('+{n} gold/yr', {'n': j.salary})], false);
    }
    p.addStat('happiness', -3);
    final text = rng.pick([
      tr("They hire someone else: the master's nephew, naturally."),
      tr('You stammer through the interview and are shown the door.'),
      tr('"We\'ll send word," they say. They do not send word.'),
    ]);
    _log(tr('You apply to be {job}. {text}', {'job': _a(j.title), 'text': text}));
    _sync();
    return OutcomeResult(text, ['-3 Happiness'], false);
  }

  /// Things to do in the current job this year.
  List<InteractionView> careerActions() {
    final out = <InteractionView>[];
    final j = p.job == null ? null : jobById[p.job];
    if (j == null || !p.alive) return out;
    final used = careerActionUsed ? tr('Already made a career move this year') : null;
    out.add(InteractionView('work_hard', tr('Work hard'), used == null, used));
    final next = nextJobInTrack(j);
    if (next != null) {
      final block = used ??
          (p.jobYears < 2 ? tr('Serve at least 2 years first') : null) ??
          jobRequirementBlock(next);
      out.add(InteractionView('promotion', tr('Seek promotion to {job}', {'job': tr(next.title)}), block == null, block));
    }
    out.add(InteractionView('raise', tr('Ask for a raise'), used == null, used));
    out.add(InteractionView('slack', tr('Slack off'), used == null, used));
    out.add(InteractionView(p.age >= 55 ? 'retire' : 'quit', tr(p.age >= 55 ? 'Retire' : 'Quit your job'), true, null));
    return out;
  }

  OutcomeResult careerAction(String id) {
    final allowed = careerActions().where((a) => a.id == id && a.enabled);
    if (allowed.isEmpty) return OutcomeResult(tr('Not now.'), const [], false);
    final j = jobById[p.job]!;
    final deltas = <String>[];
    void perf(int d) {
      final before = p.jobPerformance;
      p.jobPerformance = (p.jobPerformance + d).clamp(0, 100);
      final diff = p.jobPerformance - before;
      if (diff != 0) deltas.add(tr('{n} Performance', {'n': '${diff > 0 ? '+' : ''}$diff'}));
    }

    String text;
    var major = false;
    switch (id) {
      case 'work_hard':
        p.lastCareerYear = s.year;
        perf(rng.range(10, 16));
        _apply({'health': -2, 'happiness': -1}, null, deltas);
        text = rng.pick([
          tr('You are first in and last out every day. People notice.'),
          tr('You throw yourself into the work. Your back aches; your reputation grows.'),
          tr('You do the work of two and complain about it to no one. Mostly.'),
        ]);
      case 'slack':
        p.lastCareerYear = s.year;
        perf(-rng.range(8, 14));
        _apply({'happiness': 4, 'health': 1}, null, deltas);
        text = rng.pick([
          tr('Long lunches, short days. Life is good, for now.'),
          tr('You discover that nobody checks the storeroom after noon. You have a lovely nap.'),
        ]);
      case 'raise':
        p.lastCareerYear = s.year;
        final chance = ((p.jobPerformance - 30) / 100 + (p.stats['charm']! - 50) * 0.005).clamp(0.05, 0.85);
        if (rng.chance(chance)) {
          final bonus = (j.salary * 0.6).round().clamp(2, 5000);
          s.gold += bonus;
          deltas.add(tr('{n} Gold', {'n': '+$bonus'}));
          perf(2);
          text = tr('Your employer grumbles, then pays you a handsome bonus.');
        } else {
          perf(-4);
          _apply({'happiness': -3}, null, deltas);
          text = tr('"A raise? In THIS economy?" You leave empty-handed.');
        }
      case 'promotion':
        p.lastCareerYear = s.year;
        final next = nextJobInTrack(j)!;
        final chance = ((p.jobPerformance - 40) / 70 + (p.stats[next.stat]! - 50) * 0.006).clamp(0.05, 0.9);
        if (rng.chance(chance)) {
          _promote(next, deltas);
          text = tr('You are promoted to {job}! {desc}', {'job': tr(next.title), 'desc': tr(next.description)});
          major = true;
        } else {
          perf(-5);
          _apply({'happiness': -3}, null, deltas);
          text = tr('The post goes to someone else. "Next year, perhaps."');
        }
      case 'retire':
        p.job = null;
        p.flags.add('retired');
        _apply({'happiness': 6}, null, deltas);
        text = tr('You hang up your tools and retire. Mornings are yours again.');
        major = true;
      default: // quit
        p.job = null;
        _apply({'happiness': 2}, null, deltas);
        text = tr('You quit your post as {job}. Freedom tastes of uncertainty.', {'job': _a(j.title)});
        major = true;
    }
    _log(text, major: major);
    _sync();
    return OutcomeResult(text, deltas, false);
  }

  void _promote(Job next, List<String> deltas) {
    p.job = next.id;
    p.jobYears = 0;
    p.jobPerformance = 55;
    _apply({'happiness': 8, 'prestige': 2}, null, deltas);
    deltas.add(tr('New job: {job}', {'job': tr(next.title)}));
  }

  /// Schools the player could enrol in now (with a reason if not).
  List<(Program, String?)> schoolOptions() {
    final out = <(Program, String?)>[];
    for (final pr in programs) {
      if (p.credentials.contains(pr.credential)) continue;
      if (p.age > pr.maxAge) continue;
      String? block;
      if (p.enrolled != null) {
        block = tr(p.enrolled == pr.id ? 'Currently enrolled' : 'Already studying');
      } else if (p.age < pr.minAge) {
        block = tr('From age {n}', {'n': pr.minAge});
      } else if (p.rank < pr.rankMin) {
        block = tr('Requires {rank}', {'rank': tr(Tuning.ranks[pr.rankMin])});
      } else if (pr.requires != null && !p.credentials.contains(pr.requires)) {
        block = tr('Requires {rank}', {'rank': tr(credentialNames[pr.requires]!)});
      } else if (p.stats[pr.statReq]! < pr.statMin) {
        block = tr('Requires {stat} {n}', {'stat': tr(statLabels[pr.statReq]!), 'n': pr.statMin});
      } else if (s.gold < pr.costPerYear) {
        block = tr('Needs {n} gold', {'n': pr.costPerYear});
      }
      out.add((pr, block));
    }
    return out;
  }

  OutcomeResult enrol(String id) {
    final opt = schoolOptions().where((o) => o.$1.id == id);
    if (opt.isEmpty || opt.first.$2 != null) return OutcomeResult(opt.isEmpty ? tr('Not available.') : opt.first.$2!, const [], false);
    final pr = opt.first.$1;
    p.enrolled = id;
    p.enrollYearsLeft = pr.years;
    p.flags.add('studying');
    final text = tr('You enrol at the {school}. {desc}', {'school': _lc(pr.name), 'desc': tr(pr.description)});
    _log(text, major: true);
    _sync();
    return OutcomeResult(text, [tr('{n} years', {'n': pr.years}), tr('{n} gold/yr', {'n': pr.costPerYear})], false);
  }

  OutcomeResult dropOut() {
    final pr = p.enrolled == null ? null : programById[p.enrolled];
    if (pr == null) return OutcomeResult(tr('Not enrolled.'), const [], false);
    p.enrolled = null;
    p.enrollYearsLeft = 0;
    p.flags.remove('studying');
    p.addStat('happiness', 2);
    final text = tr('You leave the {school} without finishing.', {'school': _lc(pr.name)});
    _log(text);
    _sync();
    return OutcomeResult(text, const ['+2 Happiness'], false);
  }

  void _careerTick() {
    // Schooling.
    final pr = p.enrolled == null ? null : programById[p.enrolled];
    if (pr != null) {
      if (s.gold < pr.costPerYear) {
        p.enrolled = null;
        p.flags.remove('studying');
        _log(tr('You can no longer pay for the {school} and must leave.', {'school': _lc(pr.name)}), major: true);
      } else {
        s.gold -= pr.costPerYear;
        _apply({pr.stat: pr.gainPerYear}, null, []);
        p.enrollYearsLeft--;
        if (p.enrollYearsLeft <= 0) {
          p.enrolled = null;
          p.flags.remove('studying');
          p.credentials.add(pr.credential);
          if (pr.credential == 'scholar') p.flags.add('scholar');
          if (pr.credential == 'arms') p.flags.add('was_squire');
          _log(tr('You complete the {school}: {what}.', {'school': _lc(pr.name), 'what': tr(credentialNames[pr.credential]!)}), major: true);
        }
      }
    }
    // Work.
    final j = p.job == null ? null : jobById[p.job];
    if (j == null) return;
    s.gold += j.salary;
    s.prestige += j.prestigePerYear;
    if (j.strain > 0) p.addStat('health', -j.strain);
    p.jobYears++;
    final drift = ((p.stats[j.stat]! - 50) / 12).round() + rng.range(-4, 3);
    p.jobPerformance = (p.jobPerformance + drift).clamp(0, 100);
    if (p.jobPerformance < 20 && rng.chance(0.35)) {
      p.job = null;
      p.addStat('happiness', -10);
      _log(tr('You are dismissed from your post as {job}. Your work has been "disappointing".', {'job': _a(j.title)}), major: true);
      return;
    }
    final next = nextJobInTrack(j);
    if (next != null && p.jobPerformance >= 80 && p.jobYears >= 3 && jobRequirementBlock(next) == null && rng.chance(0.25)) {
      _promote(next, []);
      _log(tr('Your superiors take notice: you are promoted to {job}!', {'job': tr(next.title)}), major: true);
    }
  }

  // ---------------------------------------------------------------- the crown

  /// A crowned monarch of age rules in their own name (a child has a regent).
  bool get rulesInOwnName => p.alive && p.rank == Tuning.rankKing && p.age >= Tuning.adultAge;

  /// Decrees allowed this year: the usual two, plus one from a royal favour.
  int get decreeAllowance => Tuning.decreesPerYear + (p.cooldowns['ad_decree'] == p.age ? 1 : 0);

  int get decreesLeft {
    if (!rulesInOwnName) return 0;
    final used = content.decrees.where((d) => p.cooldowns[d.id] == p.age).length;
    return (decreeAllowance - used).clamp(0, decreeAllowance);
  }

  /// The royal decrees, each with why it cannot be issued now (if so).
  List<ActivityView> decrees() {
    if (!rulesInOwnName) return const [];
    final left = decreesLeft;
    final out = <ActivityView>[];
    for (final d in content.decrees) {
      if (p.age < d.minAge || p.age > d.maxAge) continue;
      var reason = lockReason(d.req);
      final last = p.cooldowns[d.id];
      final cd = d.cooldown ?? 1;
      if (reason == null && last != null && p.age - last < cd) {
        reason = last == p.age ? tr('Issued this year') : tr('Again in {n} yr', {'n': cd - (p.age - last)});
      }
      if (reason == null && !d.choices.any((c) => lockReason(c.req) == null && c.cost <= s.gold)) {
        final cheapest = d.choices.map((c) => c.cost).fold(1 << 30, (a, b) => a < b ? a : b);
        reason = cheapest > s.gold ? tr('Needs {n} gold', {'n': cheapest}) : tr('Not possible now');
      }
      if (reason == null && left <= 0) reason = tr('No decrees left this year');
      out.add(ActivityView(d, reason == null, reason));
    }
    return out;
  }

  /// Uses one of this year's decrees and returns it as an event to resolve.
  EventInstance? issueDecree(EventDef def) {
    if (!decrees().any((v) => v.def.id == def.id && v.enabled)) return null;
    final inst = _instantiate(def, ignoreReq: true);
    if (inst == null) return null;
    _markFired(def);
    _sync();
    return inst;
  }

  /// Each year of a reign: the meters settle toward the middle, hard times
  /// cost the people's love, and a monarch who neglects either side pays.
  void _reignTick() {
    if (p.rank != Tuning.rankKing || p.age < Tuning.adultAge) return;
    int settle(int v) => v > 50 ? v - 1 : (v < 50 ? v + 1 : v);
    s.loyalty = settle(s.loyalty);
    s.love = settle(s.love);
    final w = s.world;
    var hardship = 0;
    if (w.war > 0) hardship += 2;
    if (w.famine > 0) hardship += 3;
    if (w.plague > 0) hardship += 1;
    s.love = (s.love - hardship).clamp(0, 100);
    if (s.love >= Tuning.reignGlory) {
      p.addStat('happiness', 2);
      s.prestige += 2;
    }
    if (s.loyalty >= Tuning.reignGlory) s.gold += Tuning.incomeByRank[Tuning.rankKing] ~/ 10;
    if (s.love < Tuning.reignDanger && !s.followups.contains('crown_revolt') && rng.chance(0.35)) {
      s.followups.add('crown_revolt');
    }
    if (s.loyalty < Tuning.reignDanger && !s.followups.contains('crown_coup') && rng.chance(0.3)) {
      s.followups.add('crown_coup');
    }
  }

  // ---------------------------------------------------------------- remembrance

  /// An ancestral blessing (rewarded ad) allows a second honour this year.
  bool get _blessingOpen => p.cooldowns['ad_honour'] == p.age && p.cooldowns['ad_honour_used'] != p.age;

  bool get honouredThisYear => s.lastHonourYear == s.year && !_blessingOpen;

  /// Ways to honour [a] this year. One ancestor may be honoured each year.
  List<InteractionView> honourOptions(Ancestor a) {
    final out = <InteractionView>[];
    if (!p.alive) return out;
    final used = honouredThisYear ? tr('You have honoured an ancestor this year') : null;
    final young = p.age < Tuning.adultAge ? tr('When you come of age') : null;
    void add(String id, String label, {String? block}) => out.add(InteractionView(id, label, (used ?? block) == null, used ?? block));
    add('tomb', tr('Visit their tomb'), block: p.age < 6 ? tr('Too young') : null);
    final feast = Tuning.memorialFeastCost(p.rank);
    add('feast', tr('Hold a feast in their memory ({n} gold)', {'n': feast}), block: young ?? (s.gold < feast ? tr('Needs {n} gold', {'n': feast}) : null));
    add('tale', tr('Tell your children their story'),
        block: p.livingChildren.any((c) => c.age >= 4) ? null : tr('Needs a child aged 4 or more'));
    if (!a.effigy) {
      final cost = Tuning.effigyCost(p.rank);
      add('effigy', tr('Raise a stone effigy ({n} gold, +1 prestige a year)', {'n': cost}), block: young ?? (s.gold < cost ? tr('Needs {n} gold', {'n': cost}) : null));
    }
    return out;
  }

  OutcomeResult honour(Ancestor a, String id) {
    if (!honourOptions(a).any((o) => o.id == id && o.enabled)) return OutcomeResult(tr('Not now.'), const [], false);
    if (s.lastHonourYear == s.year) p.cooldowns['ad_honour_used'] = p.age;
    s.lastHonourYear = s.year;
    a.honours++;
    final deltas = <String>[];
    final who = '${a.name} ${trEpithet(a.epithet, a.sex)}';
    final kinWord = _kinWord(a);
    String text;
    switch (id) {
      case 'tomb':
        _apply({'happiness': 3, 'piety': 2}, null, deltas);
        text = tr(
            rng.pick([
              'You kneel at the tomb of {who} and light a candle. For a moment the world is very quiet.',
              'You lay fresh flowers on the grave of {who}, your {kin}. You tell them how the house fares.',
              'You sweep the leaves from the tomb of {who}. The stone remembers, and so do you.',
            ]),
            {'who': who, 'kin': kinWord});
      case 'feast':
        final cost = Tuning.memorialFeastCost(p.rank);
        s.gold -= cost;
        deltas.add(tr('{n} Gold', {'n': '-$cost'}));
        _apply({'happiness': 3, 'prestige': 2 + p.rank}, null, deltas);
        for (final r in [if (p.married) p.spouse!, ...p.livingChildren]) {
          r.bond = (r.bond + 4).clamp(0, 100);
        }
        deltas.add(tr('+4 Bond with family'));
        text = tr('The hall is hung with the banners of {who}. Toasts are drunk, old stories retold, and the guests leave talking of your house.', {'who': who});
      case 'tale':
        for (final c in p.livingChildren.where((c) => c.age >= 4)) {
          c.bond = (c.bond + 5).clamp(0, 100);
          c.stats['wits'] = (c.stats['wits']! + 1).clamp(0, 100);
        }
        _apply({'happiness': 2}, null, deltas);
        deltas.add(tr('+5 Bond with children'));
        text = rng.chance(0.5)
            ? (a.rank > (a.startRank ?? a.rank)
                ? tr('Your children listen wide-eyed as you tell how {who} rose to become {rank}. They ask for it again. And again.',
                    {'who': who, 'rank': I18n.lang == 'en' ? _article(a.rankTitle) : trRank(a.rankTitle, a.sex)})
                : tr('Your children listen wide-eyed as you tell how {who} lived and died. They ask for it again. And again.', {'who': who}))
            : tr('By the fire you tell your children of {who}. The youngest falls asleep; the eldest asks a great many questions.', {'who': who});
      default: // effigy
        final cost = Tuning.effigyCost(p.rank);
        s.gold -= cost;
        deltas.add(tr('{n} Gold', {'n': '-$cost'}));
        a.effigy = true;
        _apply({'prestige': 5, 'piety': 2}, null, deltas);
        deltas.add(tr('+1 prestige a year'));
        text = tr(
            a.rank >= 3
                ? 'Masons carve {who} in stone, hands folded, sword at their side. Pilgrims stop to look.'
                : 'Masons carve {who} in stone, hands folded, a sheaf of wheat at their feet. Pilgrims stop to look.',
            {'who': who});
    }
    _log(text);
    _sync();
    return OutcomeResult(text, deltas, false);
  }

  /// How [a] is related to the current player ("father", "great-grandmother").
  String _kinWord(Ancestor a) {
    final steps = s.generation - a.generation;
    final base = a.sex == 'm' ? 'father' : 'mother';
    if (steps <= 1) return tr(base);
    if (steps == 2) return tr('grand$base');
    if (steps == 3) return tr('great-grand$base');
    if (steps == 4) return tr('great-great-grand$base');
    // Deeper lines: English keeps counting; other languages say "ancestor".
    return I18n.lang == 'en' ? '${'great-' * (steps - 2)}grand$base' : tr('ancestor');
  }

  String kinWord(Ancestor a) => _kinWord(a);

  // ---------------------------------------------------------------- ad rewards

  /// +1 action when out of actions; once per year.
  bool get canGetExtraAction => p.alive && p.age >= Tuning.actionsMinAge && s.actionsLeft == 0 && p.cooldowns['ad_extra'] != p.age;

  void grantExtraAction() {
    if (!canGetExtraAction) return;
    s.actionsLeft++;
    p.cooldowns['ad_extra'] = p.age;
    _sync();
  }

  /// A gift of gold from a patron; once per year, adults only.
  bool get canGetBounty => p.alive && p.age >= Tuning.adultAge && p.cooldowns['ad_bounty'] != p.age;

  int get bountyAmount => (Tuning.incomeByRank[p.rank] + estateIncome ~/ 2).clamp(15, 5000);

  OutcomeResult grantBounty() {
    if (!canGetBounty) return OutcomeResult(tr('Not now.'), const [], false);
    final amount = bountyAmount;
    s.gold += amount;
    p.cooldowns['ad_bounty'] = p.age;
    final text = rng.pick([
      tr('A grateful patron sends a purse of silver with a note: "For services remembered."'),
      tr("A distant aunt dies and, to everyone's surprise, leaves you something."),
      tr('You find coins sewn into the lining of an old cloak. Lucky you.'),
    ]);
    _log(text);
    _sync();
    return OutcomeResult(text, [tr('{n} Gold', {'n': '+$amount'})], false);
  }

  /// One more royal decree this year, once every decree slot is used and a
  /// decree is held back only by the count; once a year.
  bool get canGetRoyalFavour =>
      rulesInOwnName &&
      decreesLeft == 0 &&
      p.cooldowns['ad_decree'] != p.age &&
      decrees().any((v) => v.lockReason == tr('No decrees left this year'));

  void grantRoyalFavour() {
    if (!canGetRoyalFavour) return;
    p.cooldowns['ad_decree'] = p.age;
    _log(tr('The court is in your debt. You may issue one more decree this year.'));
    _sync();
  }

  /// Honour a second ancestor this year, after the first; once a year.
  bool get canGetBlessing =>
      p.alive && p.age >= 6 && s.ancestors.isNotEmpty && s.lastHonourYear == s.year && p.cooldowns['ad_honour'] != p.age;

  void grantBlessing() {
    if (!canGetBlessing) return;
    p.cooldowns['ad_honour'] = p.age;
    _sync();
  }

  /// Once per life, survive a death that was not old age.
  bool get canSecondChance =>
      !p.alive &&
      !p.flags.contains('second_chance') &&
      !(p.causeOfDeath ?? '').contains('old age') &&
      p.age < 75 &&
      s.ancestors.isNotEmpty &&
      s.ancestors.last.birthYear == p.birthYear &&
      s.ancestors.last.name == p.name;

  void secondChance() {
    if (!canSecondChance) return;
    s.ancestors.removeLast();
    p.alive = true;
    p.causeOfDeath = null;
    p.flags.add('second_chance');
    p.stats['health'] = (p.stats['health']!).clamp(35, 100);
    s.dynastyOver = false;
    s.actionsLeft = actionsPerYear;
    _log(tr('Death reaches for you, and misses. You wake, weak but alive. Some call it a miracle.'), major: true);
    _sync();
  }

  // ---------------------------------------------------------------- progression

  /// The activity that raises the player to the next rank, if any.
  EventDef? nextRankActivity() {
    for (final a in content.activities) {
      if (a.rankMin != p.rank) continue;
      if (a.choices.any((c) => c.outcomes.any((o) => (o.effects['rank'] as num?) == 1))) return a;
    }
    return null;
  }

  // ---------------------------------------------------------------- simulation helper

  /// Plays one year choosing randomly among enabled options. Used by tests and
  /// the balance report.
  void autoYear({bool useActivities = true}) {
    final events = ageUp();
    for (final ev in events) {
      if (!p.alive) break;
      final enabled = ev.choices.where((c) => c.enabled).toList();
      if (enabled.isEmpty) continue;
      resolve(ev, ev.auto ? 0 : rng.pick(enabled).index);
    }
    if (p.alive && rng.chance(0.35)) {
      final buyable = estateCatalog.where((i) => i.property && estateBuyBlock(i) == null && s.gold > i.cost * 2).toList();
      if (buyable.isNotEmpty) buyEstate(rng.pick(buyable).id);
    }
    if (p.alive && p.enrolled == null && rng.chance(0.5)) {
      final open = schoolOptions().where((o) => o.$2 == null).toList();
      if (open.isNotEmpty) enrol(rng.pick(open).$1.id);
    }
    if (p.alive && p.job == null && p.age >= 14 && rng.chance(0.5)) {
      final open = jobs.where((j) => jobApplyBlock(j) == null).toList();
      if (open.isNotEmpty) applyForJob(rng.pick(open).id);
    } else if (p.alive && p.job != null && !careerActionUsed) {
      final acts = careerActions().where((a) => a.enabled && a.id != 'quit' && a.id != 'retire').toList();
      if (acts.isNotEmpty) {
        final promo = acts.where((a) => a.id == 'promotion');
        careerAction(promo.isNotEmpty && rng.chance(0.6) ? 'promotion' : (rng.chance(0.7) ? 'work_hard' : rng.pick(acts).id));
      }
    }
    if (p.alive && p.married && rng.chance(0.6)) {
      final acts = interactionsFor(p.spouse!).where((i) => i.enabled && i.id != 'argue').toList();
      if (acts.isNotEmpty) interact(p.spouse!, rng.pick(acts).id);
    }
    while (p.alive && decreesLeft > 0) {
      final open = decrees().where((d) => d.enabled).toList();
      if (open.isEmpty) break;
      final inst = issueDecree(rng.pick(open).def);
      if (inst == null) break;
      final enabled = inst.choices.where((c) => c.enabled).toList();
      if (enabled.isNotEmpty) resolve(inst, rng.pick(enabled).index);
    }
    if (p.alive && s.ancestors.isNotEmpty && !honouredThisYear && rng.chance(0.3)) {
      final a = rng.pick(s.ancestors);
      final opts = honourOptions(a).where((o) => o.enabled).toList();
      if (opts.isNotEmpty) honour(a, rng.pick(opts).id);
    }
    while (useActivities && p.alive && s.actionsLeft > 0) {
      final acts = activities().where((a) => a.enabled).toList();
      if (acts.isEmpty) break;
      final inst = startActivity(rng.pick(acts).def);
      if (inst == null) break;
      final enabled = inst.choices.where((c) => c.enabled).toList();
      if (enabled.isEmpty) continue;
      resolve(inst, rng.pick(enabled).index);
    }
  }
}
