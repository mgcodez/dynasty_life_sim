import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/content.dart';
import '../game/engine.dart';
import '../game/i18n.dart';
import '../game/models.dart';
import '../game/tuning.dart';
import 'analytics.dart';

/// Progress that survives across dynasties: the epithet collection and records.
class Meta {
  Set<String> epithets;
  int lives;
  int dynasties;
  int bestGenerations;
  int bestRank;
  int crowns;
  int reviewAsks;
  int lastReviewDay; // days since epoch, 0 = never

  Meta({
    Set<String>? epithets,
    this.lives = 0,
    this.dynasties = 0,
    this.bestGenerations = 0,
    this.bestRank = 0,
    this.crowns = 0,
    this.reviewAsks = 0,
    this.lastReviewDay = 0,
  })
      : epithets = epithets ?? {};

  Map<String, dynamic> toJson() => {
        'epithets': epithets.toList(),
        'lives': lives,
        'dynasties': dynasties,
        'bestGen': bestGenerations,
        'bestRank': bestRank,
        'crowns': crowns,
        'reviewAsks': reviewAsks,
        'lastReviewDay': lastReviewDay,
      };

  factory Meta.fromJson(Map<String, dynamic> j) => Meta(
        epithets: Set<String>.from(j['epithets'] as List? ?? const []),
        lives: (j['lives'] as num?)?.toInt() ?? 0,
        dynasties: (j['dynasties'] as num?)?.toInt() ?? 0,
        bestGenerations: (j['bestGen'] as num?)?.toInt() ?? 0,
        bestRank: (j['bestRank'] as num?)?.toInt() ?? 0,
        crowns: (j['crowns'] as num?)?.toInt() ?? 0,
        reviewAsks: (j['reviewAsks'] as num?)?.toInt() ?? 0,
        lastReviewDay: (j['lastReviewDay'] as num?)?.toInt() ?? 0,
      );
}

class GameStore extends ChangeNotifier {
  static const _saveKey = 'save_v1';
  static const _metaKey = 'meta_v1';
  /// Every file in assets/events/ must be listed here (enforced by test/engine_test.dart).
  static const eventFiles = ['activities', 'childhood', 'youth', 'adult', 'world', 'v2_early', 'v2_adult', 'v2_late', 'v3_careers', 'v4_crown'];

  late final Content content;
  late final SharedPreferences _prefs;
  GameState? state;
  Engine? engine;
  Meta meta = Meta();

  // ---- Language. 'system' follows the phone; otherwise 'en' | 'es' | 'pt'.
  static const _langKey = 'lang_v1';

  /// The effective language; the app root listens to rebuild on change.
  final language = ValueNotifier<String>('en');

  /// The player's choice: 'system' or a language code.
  String get languageChoice => _prefs.getString(_langKey) ?? 'system';

  Future<void> _loadLanguage() async {
    final choice = languageChoice;
    final lang = choice == 'system' ? I18n.fromLocale(PlatformDispatcher.instance.locale.toLanguageTag()) : I18n.fromLocale(choice);
    var table = const <String, String>{};
    if (lang != 'en') {
      try {
        final raw = jsonDecode(await rootBundle.loadString('assets/i18n/$lang.json')) as Map<String, dynamic>;
        table = raw.map((k, v) => MapEntry(k, v as String));
      } catch (e) {
        debugPrint('Translations for $lang unavailable: $e');
      }
    }
    I18n.use(lang, table);
    language.value = I18n.lang;
  }

  /// Switch language ('system', 'en', 'es', 'pt'). Past chronicle lines keep
  /// the language they were written in.
  Future<void> setLanguage(String choice) async {
    await _prefs.setString(_langKey, choice);
    await _loadLanguage();
    Analytics.log('language_set', {'choice': choice, 'lang': I18n.lang});
    notifyListeners();
  }

  Future<void> init() async {
    final sources = await Future.wait(eventFiles.map((f) => rootBundle.loadString('assets/events/$f.json')));
    content = Content.parse(sources);
    _prefs = await SharedPreferences.getInstance();
    await _loadLanguage();
    final metaRaw = _prefs.getString(_metaKey);
    if (metaRaw != null) {
      try {
        meta = Meta.fromJson(jsonDecode(metaRaw) as Map<String, dynamic>);
      } catch (_) {}
    }
    final raw = _prefs.getString(_saveKey);
    if (raw != null) {
      try {
        state = GameState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        engine = Engine(content, state!);
        _lastRank = state!.current.rank;
      } catch (e, st) {
        debugPrint('Save could not be loaded: $e');
        Analytics.recordError(e, st, reason: 'save load failed');
        state = null;
      }
    }
  }

  Set<String> get allEpithets => {...engineEpithets, ...content.contentEpithets};

  bool get hasGame => state != null && !(state!.dynastyOver);

  Future<void> save() async {
    if (state == null) {
      await _prefs.remove(_saveKey);
    } else {
      await _prefs.setString(_saveKey, jsonEncode(state!.toJson()));
    }
    await _prefs.setString(_metaKey, jsonEncode(meta.toJson()));
  }

  void newDynasty({String? house, String? name, String? sex}) {
    final seed = DateTime.now().microsecondsSinceEpoch & 0x7FFFFFFF;
    state = Engine.newDynasty(content, seed, houseName: house, firstName: name, sex: sex);
    engine = Engine(content, state!);
    _lastRank = state!.current.rank;
    meta.dynasties++;
    Analytics.dynastyStarted(
      customHouse: (house ?? '').trim().isNotEmpty,
      customName: (name ?? '').trim().isNotEmpty,
      sex: state!.current.sex,
      rank: state!.current.rank,
    );
    save();
    notifyListeners();
  }

  List<EventInstance> ageUp() {
    final evs = engine!.ageUp();
    final p = state!.current;
    if (p.alive && const {1, 6, 16, 30, 50, 70}.contains(p.age)) Analytics.yearsPlayed(p.age, state!.generation);
    _afterChange();
    return evs;
  }

  OutcomeResult resolve(EventInstance ev, int choice) {
    // Event and decree choices show which content lands with players.
    if (!ev.auto && (!ev.def.activity || ev.def.category == 'Crown')) Analytics.eventChoice(ev.def.id, choice);
    final r = engine!.resolve(ev, choice);
    _afterChange();
    return r;
  }

  EventInstance? startActivity(ActivityView a) {
    final inst = engine!.startActivity(a.def);
    if (inst != null) Analytics.activity(a.def.id, state!.current.age, state!.current.rankName);
    _afterChange();
    return inst;
  }

  int? _lastRank;

  /// Set at a happy moment (a rank-up); the game screen asks for a rating once
  /// the current dialog has closed. See ReviewPrompt.
  String? pendingReviewReason;

  /// The new rank after a rank-up, celebrated once the current dialog closes.
  int? pendingRankUp;

  int? takePendingRankUp() {
    final r = pendingRankUp;
    pendingRankUp = null;
    return r;
  }

  String? takePendingReview() {
    final r = pendingReviewReason;
    pendingReviewReason = null;
    return r;
  }

  void grantExtraAction() {
    engine!.grantExtraAction();
    _afterChange();
  }

  OutcomeResult grantBounty() {
    final r = engine!.grantBounty();
    _afterChange();
    return r;
  }

  void grantRoyalFavour() {
    engine!.grantRoyalFavour();
    _afterChange();
  }

  void grantBlessing() {
    engine!.grantBlessing();
    _afterChange();
  }

  /// Undo the death that was just recorded, for a rewarded "second chance".
  void secondChance() {
    final s = state!;
    final wasKing = s.current.rank == 7;
    engine!.secondChance();
    if (s.current.alive) {
      meta.lives = (meta.lives - 1).clamp(0, 1 << 30);
      if (wasKing) meta.crowns = (meta.crowns - 1).clamp(0, 1 << 30);
      _deathRecorded = false;
    }
    _afterChange();
  }

  OutcomeResult buyEstate(String id) {
    final r = engine!.buyEstate(id);
    if (r.deltas.isNotEmpty) Analytics.log('estate_buy', {'item': id, 'rank_name': state!.current.rankName});
    _afterChange();
    return r;
  }

  OutcomeResult sellEstate(String id) {
    final r = engine!.sellEstate(id);
    Analytics.log('estate_sell', {'item': id});
    _afterChange();
    return r;
  }

  OutcomeResult interact(Relative person, String action) {
    final r = engine!.interact(person, action);
    final role = identical(person, state!.current.spouse) ? 'spouse' : 'child';
    Analytics.log('people_interact', {'action': action, 'role': role});
    _afterChange();
    return r;
  }

  OutcomeResult applyForJob(String id) {
    final r = engine!.applyForJob(id);
    Analytics.log('job_apply', {'job': id, 'hired': state!.current.job == id ? 1 : 0});
    _afterChange();
    return r;
  }

  OutcomeResult careerAction(String id) {
    final job = state!.current.job ?? '';
    final r = engine!.careerAction(id);
    Analytics.log('career_action', {'action': id, 'job': job});
    _afterChange();
    return r;
  }

  OutcomeResult enrol(String id) {
    final r = engine!.enrol(id);
    Analytics.log('school_enrol', {'program': id});
    _afterChange();
    return r;
  }

  OutcomeResult dropOut() {
    final r = engine!.dropOut();
    _afterChange();
    return r;
  }

  /// Issues a royal decree; returns the event to resolve (null if not allowed).
  EventInstance? issueDecree(ActivityView d) {
    final inst = engine!.issueDecree(d.def);
    if (inst != null) Analytics.log('royal_decree', {'decree': d.def.id, 'loyalty': state!.loyalty, 'love': state!.love});
    _afterChange();
    return inst;
  }

  OutcomeResult honourAncestor(Ancestor a, String action) {
    final r = engine!.honour(a, action);
    Analytics.log('ancestor_honour', {'action': action, 'generations_back': state!.generation - a.generation});
    _afterChange();
    return r;
  }

  void _afterChange() {
    final s = state!;
    final rank = s.current.rank;
    if (_lastRank != null && rank > _lastRank!) {
      Analytics.rankUp(rank, s.current.rankName, s.generation, s.current.age);
      pendingReviewReason = 'rank_up';
      pendingRankUp = rank;
    }
    _lastRank = rank;
    if (s.current.rank > meta.bestRank) meta.bestRank = s.current.rank;
    if (!s.current.alive) _recordDeath();
    save();
    notifyListeners();
  }

  bool _deathRecorded = false;

  void _recordDeath() {
    if (_deathRecorded) return;
    _deathRecorded = true;
    final s = state!;
    meta.lives++;
    meta.epithets.add(s.ancestors.last.epithet);
    if (s.generation > meta.bestGenerations) meta.bestGenerations = s.generation;
    if (s.current.rank == 7) meta.crowns++;
    final a = s.ancestors.last;
    Analytics.lifeEnded(
      age: a.age,
      rankName: a.rankName,
      cause: a.cause,
      epithet: a.epithet,
      generation: a.generation,
      children: a.children,
    );
    if (s.dynastyOver) {
      Analytics.dynastyEnded(generations: s.generation, highestRank: Tuning.ranks[s.highestRank]);
    }
  }

  void succeed(Relative heir) {
    engine!.succeed(heir);
    _lastRank = state!.current.rank;
    Analytics.heirChosen(generation: state!.generation, heirAge: heir.age, cousin: false);
    _deathRecorded = false;
    save();
    notifyListeners();
  }

  void succeedCousin() {
    engine!.succeedCousin();
    _lastRank = state!.current.rank;
    Analytics.heirChosen(generation: state!.generation, heirAge: state!.current.age, cousin: true);
    _deathRecorded = false;
    save();
    notifyListeners();
  }

  void abandon() {
    final s = state;
    // A dynasty that already ended was logged at death; this covers walking away.
    if (s != null && !s.dynastyOver) {
      Analytics.dynastyEnded(generations: s.generation, highestRank: Tuning.ranks[s.highestRank]);
    }
    state = null;
    engine = null;
    _deathRecorded = false;
    save();
    notifyListeners();
  }
}
