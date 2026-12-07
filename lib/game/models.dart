import 'tuning.dart';

const statKeys = ['health', 'happiness', 'wits', 'charm', 'strength', 'piety'];

const statLabels = {
  'health': 'Health',
  'happiness': 'Happiness',
  'wits': 'Wits',
  'charm': 'Charm',
  'strength': 'Strength',
  'piety': 'Piety',
};

Map<String, int> _stats(dynamic j) => {for (final k in statKeys) k: ((j as Map?)?[k] as num?)?.toInt() ?? 50};

/// A family member who is not the player: spouse, child or parent.
class Relative {
  String name;
  String sex; // 'm' | 'f'
  int age;
  bool alive;
  Map<String, int> stats;

  /// How close this person is to the player, 0-100.
  int bond;

  /// Calendar year of the player's last interaction (one per person per year).
  int lastInteractionYear;

  Relative({
    required this.name,
    required this.sex,
    required this.age,
    this.alive = true,
    Map<String, int>? stats,
    this.bond = 65,
    this.lastInteractionYear = -1,
  }) : stats = stats ?? {for (final k in statKeys) k: 50};

  Map<String, dynamic> toJson() => {
        'name': name,
        'sex': sex,
        'age': age,
        'alive': alive,
        'stats': stats,
        'bond': bond,
        'lastInt': lastInteractionYear,
      };

  // Saves from v1.0/1.1 have no bond fields; they default sensibly.
  factory Relative.fromJson(Map<String, dynamic> j) => Relative(
        name: j['name'] as String,
        sex: j['sex'] as String,
        age: (j['age'] as num).toInt(),
        alive: j['alive'] as bool? ?? true,
        stats: _stats(j['stats']),
        bond: (j['bond'] as num?)?.toInt() ?? 65,
        lastInteractionYear: (j['lastInt'] as num?)?.toInt() ?? -1,
      );
}

class LogEntry {
  final int age;
  final String text;
  final bool major;
  LogEntry(this.age, this.text, {this.major = false});

  Map<String, dynamic> toJson() => {'a': age, 't': text, if (major) 'm': true};
  factory LogEntry.fromJson(Map<String, dynamic> j) =>
      LogEntry((j['a'] as num).toInt(), j['t'] as String, major: j['m'] as bool? ?? false);
}

/// The person currently being played.
class Person {
  String name;
  String sex;
  int age;
  int birthYear;
  Map<String, int> stats;
  int luck; // hidden, 0-100
  int rank;
  int startRank;
  bool alive = true;
  String? causeOfDeath;
  Relative? spouse;
  List<Relative> children;
  String fatherName;
  String motherName;
  Set<String> flags;
  Map<String, int> cooldowns; // event id -> age it last fired
  Set<String> fired; // once-only events already seen
  List<String> epithetHints;
  List<LogEntry> log;

  // Career and schooling (per life; an heir starts fresh).
  String? job;
  int jobYears = 0;
  int jobPerformance = 50;
  int lastCareerYear = -1;
  Set<String> credentials;
  String? enrolled;
  int enrollYearsLeft = 0;

  Person({
    required this.name,
    required this.sex,
    required this.age,
    required this.birthYear,
    required this.stats,
    required this.luck,
    required this.rank,
    required this.fatherName,
    required this.motherName,
    int? startRank,
    this.spouse,
    List<Relative>? children,
    Set<String>? flags,
    Map<String, int>? cooldowns,
    Set<String>? fired,
    List<String>? epithetHints,
    List<LogEntry>? log,
    Set<String>? credentials,
  })  : startRank = startRank ?? rank,
        children = children ?? [],
        flags = flags ?? {},
        cooldowns = cooldowns ?? {},
        fired = fired ?? {},
        epithetHints = epithetHints ?? [],
        log = log ?? [],
        credentials = credentials ?? {};

  String get rankName => Tuning.ranks[rank];
  String get rankTitle => Tuning.rankTitle(rank, sex);
  bool get married => spouse != null && spouse!.alive;
  List<Relative> get livingChildren => children.where((c) => c.alive).toList();

  String get title {
    if (rank < 3) return name;
    const m = ['', '', '', 'Sir', 'Lord', 'Count', 'Duke', 'King'];
    const f = ['', '', '', 'Dame', 'Lady', 'Countess', 'Duchess', 'Queen'];
    return '${sex == 'm' ? m[rank] : f[rank]} $name';
  }

  void addStat(String key, int delta) {
    stats[key] = (stats[key]! + delta).clamp(0, 100);
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'sex': sex,
        'age': age,
        'birthYear': birthYear,
        'stats': stats,
        'luck': luck,
        'rank': rank,
        'startRank': startRank,
        'alive': alive,
        'cause': causeOfDeath,
        'spouse': spouse?.toJson(),
        'children': children.map((c) => c.toJson()).toList(),
        'father': fatherName,
        'mother': motherName,
        'flags': flags.toList(),
        'cooldowns': cooldowns,
        'fired': fired.toList(),
        'hints': epithetHints,
        'log': log.map((e) => e.toJson()).toList(),
        'job': job,
        'jobYears': jobYears,
        'jobPerf': jobPerformance,
        'lastCareer': lastCareerYear,
        'creds': credentials.toList(),
        'enrolled': enrolled,
        'enrollLeft': enrollYearsLeft,
      };

  factory Person.fromJson(Map<String, dynamic> j) => Person(
        name: j['name'] as String,
        sex: j['sex'] as String,
        age: (j['age'] as num).toInt(),
        birthYear: (j['birthYear'] as num).toInt(),
        stats: _stats(j['stats']),
        luck: (j['luck'] as num).toInt(),
        rank: (j['rank'] as num).toInt(),
        startRank: (j['startRank'] as num?)?.toInt(),
        fatherName: j['father'] as String,
        motherName: j['mother'] as String,
        spouse: j['spouse'] == null ? null : Relative.fromJson(Map<String, dynamic>.from(j['spouse'] as Map)),
        children: (j['children'] as List).map((c) => Relative.fromJson(Map<String, dynamic>.from(c as Map))).toList(),
        flags: Set<String>.from(j['flags'] as List),
        cooldowns: Map<String, dynamic>.from(j['cooldowns'] as Map).map((k, v) => MapEntry(k, (v as num).toInt())),
        fired: Set<String>.from(j['fired'] as List),
        epithetHints: List<String>.from(j['hints'] as List),
        log: (j['log'] as List).map((e) => LogEntry.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
        credentials: Set<String>.from(j['creds'] as List? ?? const []),
      )
        ..alive = j['alive'] as bool? ?? true
        ..causeOfDeath = j['cause'] as String?
        // v1.3 career fields; absent in older saves.
        ..job = j['job'] as String?
        ..jobYears = (j['jobYears'] as num?)?.toInt() ?? 0
        ..jobPerformance = (j['jobPerf'] as num?)?.toInt() ?? 50
        ..lastCareerYear = (j['lastCareer'] as num?)?.toInt() ?? -1
        ..enrolled = j['enrolled'] as String?
        ..enrollYearsLeft = (j['enrollLeft'] as num?)?.toInt() ?? 0;
}

/// A finished life, kept in the Hall of Ancestors.
class Ancestor {
  final String name;
  final String sex;
  final String epithet;
  final int rank;
  final int birthYear;
  final int deathYear;
  final String cause;
  final int generation;
  final int children;

  Ancestor({
    required this.name,
    required this.sex,
    required this.epithet,
    required this.rank,
    required this.birthYear,
    required this.deathYear,
    required this.cause,
    required this.generation,
    required this.children,
  });

  int get age => deathYear - birthYear;
  String get rankName => Tuning.ranks[rank];
  String get rankTitle => Tuning.rankTitle(rank, sex);

  Map<String, dynamic> toJson() => {
        'name': name,
        'sex': sex,
        'epithet': epithet,
        'rank': rank,
        'born': birthYear,
        'died': deathYear,
        'cause': cause,
        'gen': generation,
        'children': children,
      };

  factory Ancestor.fromJson(Map<String, dynamic> j) => Ancestor(
        name: j['name'] as String,
        sex: j['sex'] as String? ?? 'm',
        epithet: j['epithet'] as String,
        rank: (j['rank'] as num).toInt(),
        birthYear: (j['born'] as num).toInt(),
        deathYear: (j['died'] as num).toInt(),
        cause: j['cause'] as String,
        generation: (j['gen'] as num).toInt(),
        children: (j['children'] as num?)?.toInt() ?? 0,
      );
}

class World {
  String kingdom;
  String enemyKingdom;
  String monarch; // e.g. "King Harald II"
  int monarchAge;
  int war; // years left, 0 = peace
  int plague;
  int famine;

  World({
    required this.kingdom,
    required this.enemyKingdom,
    required this.monarch,
    required this.monarchAge,
    this.war = 0,
    this.plague = 0,
    this.famine = 0,
  });

  Map<String, dynamic> toJson() => {
        'kingdom': kingdom,
        'enemy': enemyKingdom,
        'monarch': monarch,
        'monarchAge': monarchAge,
        'war': war,
        'plague': plague,
        'famine': famine,
      };

  factory World.fromJson(Map<String, dynamic> j) => World(
        kingdom: j['kingdom'] as String,
        enemyKingdom: j['enemy'] as String,
        monarch: j['monarch'] as String,
        monarchAge: (j['monarchAge'] as num).toInt(),
        war: (j['war'] as num).toInt(),
        plague: (j['plague'] as num).toInt(),
        famine: (j['famine'] as num).toInt(),
      );
}

class Heraldry {
  final int field; // background tincture index
  final int charge; // charge tincture index
  final int division; // 0 plain, 1 per pale, 2 per fess, 3 chevron, 4 bend, 5 quarterly
  final int symbol; // index into the symbol painter list

  const Heraldry(this.field, this.charge, this.division, this.symbol);

  Map<String, dynamic> toJson() => {'f': field, 'c': charge, 'd': division, 's': symbol};
  factory Heraldry.fromJson(Map<String, dynamic> j) =>
      Heraldry((j['f'] as num).toInt(), (j['c'] as num).toInt(), (j['d'] as num).toInt(), (j['s'] as num).toInt());
}

class GameState {
  static const saveVersion = 1;

  int rngState;
  String house;
  String rivalHouse;
  String lordName;
  Heraldry heraldry;
  int prestige;
  int gold;
  int generation;
  int year;
  World world;
  Person current;
  List<Ancestor> ancestors;
  int actionsLeft;
  List<String> followups;
  bool dynastyOver;
  int foundingRank;

  /// House holdings: estate item id -> how many owned. Passes to the heir.
  Map<String, int> estate;

  GameState({
    required this.rngState,
    required this.house,
    required this.rivalHouse,
    required this.lordName,
    required this.heraldry,
    required this.prestige,
    required this.gold,
    required this.generation,
    required this.year,
    required this.world,
    required this.current,
    required this.foundingRank,
    List<Ancestor>? ancestors,
    this.actionsLeft = 0,
    List<String>? followups,
    this.dynastyOver = false,
    Map<String, int>? estate,
  })  : ancestors = ancestors ?? [],
        followups = followups ?? [],
        estate = estate ?? {};

  int get highestRank => ancestors.fold(current.rank, (m, a) => a.rank > m ? a.rank : m);

  Map<String, dynamic> toJson() => {
        'v': saveVersion,
        'rng': rngState,
        'house': house,
        'rival': rivalHouse,
        'lord': lordName,
        'heraldry': heraldry.toJson(),
        'prestige': prestige,
        'gold': gold,
        'gen': generation,
        'year': year,
        'world': world.toJson(),
        'current': current.toJson(),
        'ancestors': ancestors.map((a) => a.toJson()).toList(),
        'actions': actionsLeft,
        'followups': followups,
        'over': dynastyOver,
        'foundingRank': foundingRank,
        'estate': estate,
      };

  factory GameState.fromJson(Map<String, dynamic> j) => GameState(
        rngState: (j['rng'] as num).toInt(),
        house: j['house'] as String,
        rivalHouse: j['rival'] as String,
        lordName: j['lord'] as String,
        heraldry: Heraldry.fromJson(Map<String, dynamic>.from(j['heraldry'] as Map)),
        prestige: (j['prestige'] as num).toInt(),
        gold: (j['gold'] as num).toInt(),
        generation: (j['gen'] as num).toInt(),
        year: (j['year'] as num).toInt(),
        world: World.fromJson(Map<String, dynamic>.from(j['world'] as Map)),
        current: Person.fromJson(Map<String, dynamic>.from(j['current'] as Map)),
        ancestors:
            (j['ancestors'] as List).map((a) => Ancestor.fromJson(Map<String, dynamic>.from(a as Map))).toList(),
        actionsLeft: (j['actions'] as num).toInt(),
        followups: List<String>.from(j['followups'] as List),
        dynastyOver: j['over'] as bool? ?? false,
        foundingRank: (j['foundingRank'] as num?)?.toInt() ?? 0,
        estate: (j['estate'] as Map?)?.map((k, v) => MapEntry(k as String, (v as num).toInt())) ?? {},
      );
}
