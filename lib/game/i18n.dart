/// Gettext-style translation shared by the engine and the UI.
///
/// The English text is the key: `tr('Your wife {name} dies.', {'name': n})`.
/// Translations live in `assets/i18n/<lang>.json` as `{"English": "Translated"}`.
/// Anything missing falls back to English, so an incomplete table never breaks
/// the game (a test keeps the shipped tables complete).
///
/// `{placeholders}` are filled from [args]; any left unfilled stay as-is so the
/// content engine can fill them later (`{spouse}`, `{child}`...).
class I18n {
  I18n._();

  static const supported = ['en', 'es', 'pt'];
  static const names = {'en': 'English', 'es': 'Español', 'pt': 'Português'};

  static String _lang = 'en';
  static Map<String, String> _table = const {};

  static String get lang => _lang;

  static void use(String lang, Map<String, String> table) {
    _lang = supported.contains(lang) ? lang : 'en';
    _table = _lang == 'en' ? const {} : table;
  }

  /// Picks a supported language from a device locale tag ("es-MX" → "es").
  static String fromLocale(String? tag) {
    final code = (tag ?? '').toLowerCase().split(RegExp('[-_]')).first;
    return supported.contains(code) ? code : 'en';
  }

  static String tr(String source, [Map<String, Object?>? args]) {
    var s = _table[source] ?? source;
    if (args != null && args.isNotEmpty) {
      s = s.replaceAllMapped(_ph, (m) => args.containsKey(m[1]) ? '${args[m[1]]}' : m[0]!);
    }
    return s;
  }

  static final _ph = RegExp(r'\{(\w+)\}');

  /// Placeholder names in [s], for checking that translations keep them.
  static Set<String> placeholders(String s) => _ph.allMatches(s).map((m) => m[1]!).toSet();
}

/// Translate [source] (English) into the current language.
String tr(String source, [Map<String, Object?>? args]) => I18n.tr(source, args);

// ---------------------------------------------------------------- display helpers
// Saves keep English for anything logic or analytics reads (houses, titles,
// epithets, death causes); these translate such stored values for display.

const _titleWords = {'King', 'Queen', 'Lord', 'Lady', 'Sir', 'Dame', 'Count', 'Countess', 'Duke', 'Duchess', 'House'};
const _femaleTitleWords = {'Queen', 'Lady', 'Dame', 'Countess', 'Duchess'};
const _regnalWords = {'the Younger', 'the Elder'};

/// "House Vane" → "Casa Vane"; "King Harald the Younger" → "Rey Harald el Joven";
/// "Lord Ravel" → "Señor Ravel". Anything else is returned unchanged.
String trTitled(String english) {
  if (I18n.lang == 'en') return english;
  final space = english.indexOf(' ');
  if (space <= 0) return english;
  final word = english.substring(0, space);
  if (!_titleWords.contains(word)) return english;
  var rest = english.substring(space + 1);
  final female = _femaleTitleWords.contains(word);
  for (final r in _regnalWords) {
    if (rest.endsWith(' $r')) rest = '${rest.substring(0, rest.length - r.length - 1)} ${trEpithet(r, female ? 'f' : 'm')}';
  }
  return tr('$word {name}', {'name': rest});
}

/// Death causes are stored in English (logic checks them); a few carry a
/// kingdom name filled in from a template, which is recovered here.
String trCause(String english) {
  if (I18n.lang == 'en') return english;
  for (final t in const ['in battle against {enemy}', 'holding a bridge against {enemy}']) {
    final head = t.substring(0, t.indexOf('{'));
    if (english.startsWith(head)) return tr(t, {'enemy': english.substring(head.length)});
  }
  return tr(english);
}

/// Epithets agree with the bearer in Spanish/Portuguese ("el Audaz" / "la
/// Audaz"). Feminine forms are stored under "♀" + the English epithet.
String trEpithet(String english, String sex) {
  if (sex == 'f') {
    final f = I18n.tr('♀$english');
    if (f != '♀$english') return f;
  }
  return I18n.tr(english);
}

/// Ranks agree with the bearer where English doesn't mark it ("Serf" →
/// "Sierva"/"Serva"). Feminine forms are stored under "♀" + the English rank.
String trRank(String english, String sex) => trEpithet(english, sex);

// ---------------------------------------------------------------- titled references
// Inside a sentence Spanish/Portuguese put an article before a titled name
// ("del Señor Ravel", "pelo Rei Casimir"). [trRef] marks that article and
// [fixRefs] merges it with the preposition before it, or capitalizes it at the
// start of a sentence. English passes through untouched.

const _refMark = '\u0001';

/// "Lord Ravel" → "␁el Señor Ravel" (es) / "␁o Senhor Ravel" (pt); run the
/// finished sentence through [fixRefs]. Untitled names are left alone.
String trRef(String english) {
  if (I18n.lang == 'en') return english;
  final space = english.indexOf(' ');
  final word = space <= 0 ? '' : english.substring(0, space);
  if (!_titleWords.contains(word) || word == 'House') return trTitled(english);
  final female = _femaleTitleWords.contains(word);
  final art = I18n.lang == 'es' ? (female ? 'la' : 'el') : (female ? 'a' : 'o');
  return '$_refMark$art ${trTitled(english)}';
}

const _contractions = {
  'es': {'de el': 'del', 'a el': 'al'},
  'pt': {
    'de o': 'do', 'de a': 'da', 'em o': 'no', 'em a': 'na',
    'por o': 'pelo', 'por a': 'pela', 'a o': 'ao', 'a a': 'à',
  },
};

/// Resolves the articles [trRef] marked in [s].
String fixRefs(String s) {
  if (!s.contains(_refMark)) return s;
  final table = _contractions[I18n.lang] ?? const {};
  s = s.replaceAllMapped(RegExp('(^|[^\\p{L}])(\\p{L}+) $_refMark(\\p{L}+)', unicode: true), (m) {
    final prep = m[2]!;
    final merged = table['${prep.toLowerCase()} ${m[3]}'];
    if (merged == null) return '${m[1]}$prep $_refMark${m[3]}';
    final cap = prep[0] != prep[0].toLowerCase();
    return '${m[1]}${cap ? merged[0].toUpperCase() + merged.substring(1) : merged}';
  });
  s = s.replaceAllMapped(RegExp('(^|[.!?¡¿:]\\s*|\\n\\s*|[«"“]\\s*)$_refMark(\\p{L})', unicode: true),
      (m) => '${m[1]}${m[2]!.toUpperCase()}');
  return s.replaceAll(_refMark, '');
}
