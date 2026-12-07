import 'dart:convert';

/// One possible result of a choice. [p] is the base chance; [mod] adds
/// `coef * (value - 50)` per stat (or 'luck' / 'prestige'). An outcome without
/// [p] always fires, so put it last as the fallback.
class OutcomeDef {
  final double? p;
  final Map<String, double> mod;
  final String text;
  final Map<String, dynamic> effects;

  OutcomeDef({this.p, this.mod = const {}, this.text = '', this.effects = const {}});

  factory OutcomeDef.fromJson(Map<String, dynamic> j) => OutcomeDef(
        p: (j['p'] as num?)?.toDouble(),
        mod: (j['mod'] as Map?)?.map((k, v) => MapEntry(k as String, (v as num).toDouble())) ?? const {},
        text: j['text'] as String? ?? '',
        effects: Map<String, dynamic>.from(j['effects'] as Map? ?? const {}),
      );
}

class ChoiceDef {
  final String text;
  final Map<String, dynamic> req;
  final int cost;
  final List<OutcomeDef> outcomes;

  ChoiceDef({required this.text, this.req = const {}, this.cost = 0, required this.outcomes});

  factory ChoiceDef.fromJson(Map<String, dynamic> j) => ChoiceDef(
        text: j['text'] as String,
        req: Map<String, dynamic>.from(j['req'] as Map? ?? const {}),
        cost: (j['cost'] as num?)?.toInt() ?? 0,
        outcomes: _outcomes(j),
      );
}

List<OutcomeDef> _outcomes(Map<String, dynamic> j) {
  if (j['outcomes'] is List) {
    return (j['outcomes'] as List).map((o) => OutcomeDef.fromJson(Map<String, dynamic>.from(o as Map))).toList();
  }
  // Shorthand: effects/result directly on the choice.
  return [OutcomeDef(text: j['result'] as String? ?? '', effects: Map<String, dynamic>.from(j['effects'] as Map? ?? const {}))];
}

/// A yearly event or an activity. Activities have a [title] and [icon] and
/// appear in the Actions menu instead of firing at random.
class EventDef {
  final String id;
  final bool activity;
  final String title;
  final String icon;

  /// Activity group shown on the Activities page.
  final String category;
  final String text;
  final int minAge;
  final int maxAge;
  final int rankMin;
  final int rankMax;
  final int weight;
  final int? cooldown;
  final bool once;
  final Map<String, dynamic> req;
  final List<ChoiceDef> choices;

  /// True when the event has no real decision: it resolves on "Continue".
  final bool auto;

  EventDef({
    required this.id,
    required this.activity,
    required this.title,
    required this.icon,
    required this.category,
    required this.text,
    required this.minAge,
    required this.maxAge,
    required this.rankMin,
    required this.rankMax,
    required this.weight,
    required this.cooldown,
    required this.once,
    required this.req,
    required this.choices,
    required this.auto,
  });

  factory EventDef.fromJson(Map<String, dynamic> j, {required bool activity}) {
    final hasChoices = j['choices'] is List;
    final title = j['title'] as String? ?? '';
    return EventDef(
      id: j['id'] as String,
      activity: activity,
      title: title,
      icon: j['icon'] as String? ?? '',
      category: j['cat'] as String? ?? 'Other',
      text: j['text'] as String? ?? '',
      minAge: (j['min_age'] as num?)?.toInt() ?? 0,
      maxAge: (j['max_age'] as num?)?.toInt() ?? 200,
      rankMin: (j['rank_min'] as num?)?.toInt() ?? 0,
      rankMax: (j['rank_max'] as num?)?.toInt() ?? 7,
      weight: (j['weight'] as num?)?.toInt() ?? 10,
      cooldown: (j['cooldown'] as num?)?.toInt(),
      once: j['once'] as bool? ?? false,
      req: Map<String, dynamic>.from(j['req'] as Map? ?? const {}),
      choices: hasChoices
          ? (j['choices'] as List).map((c) => ChoiceDef.fromJson(Map<String, dynamic>.from(c as Map))).toList()
          : [
              ChoiceDef(
                text: activity ? title : 'Continue',
                cost: (j['cost'] as num?)?.toInt() ?? 0,
                outcomes: _outcomes(j),
              ),
            ],
      auto: !hasChoices,
    );
  }
}

class Content {
  final Map<String, EventDef> events;
  final List<EventDef> activities;

  /// Royal decrees: what a reigning monarch can command, a few times a year.
  /// Same format as activities.
  final List<EventDef> decrees;

  Content(this.events, this.activities, [this.decrees = const []]);

  /// Each source is a JSON document: {"events": [...], "activities": [...], "decrees": [...]}.
  factory Content.parse(Iterable<String> sources) {
    final events = <String, EventDef>{};
    final activities = <EventDef>[];
    final decrees = <EventDef>[];
    for (final src in sources) {
      final j = jsonDecode(src) as Map<String, dynamic>;
      for (final e in (j['events'] as List? ?? const [])) {
        final def = EventDef.fromJson(Map<String, dynamic>.from(e as Map), activity: false);
        if (events.containsKey(def.id)) throw FormatException('Duplicate event id ${def.id}');
        events[def.id] = def;
      }
      for (final a in (j['activities'] as List? ?? const [])) {
        activities.add(EventDef.fromJson(Map<String, dynamic>.from(a as Map), activity: true));
      }
      for (final d in (j['decrees'] as List? ?? const [])) {
        decrees.add(EventDef.fromJson(Map<String, dynamic>.from(d as Map), activity: true));
      }
    }
    return Content(events, activities, decrees);
  }

  /// Every epithet that content can award, for the collection screen.
  Set<String> get contentEpithets {
    final out = <String>{};
    void scan(EventDef e) {
      for (final c in e.choices) {
        for (final o in c.outcomes) {
          final ep = o.effects['epithet'];
          if (ep is String) out.add(ep);
        }
      }
    }

    events.values.forEach(scan);
    activities.forEach(scan);
    decrees.forEach(scan);
    return out;
  }
}
