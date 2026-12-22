import 'package:material_ui/material_ui.dart';

import '../game/i18n.dart';
import '../game/models.dart';
import 'ads.dart';
import '../game/tuning.dart';
import 'family_tree.dart';
import 'portrait.dart';
import 'game_screen.dart';
import 'heraldry.dart';
import 'store.dart';
import 'theme.dart';

class HomeScreen extends StatelessWidget {
  final GameStore store;
  const HomeScreen({super.key, required this.store});

  void _play(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(settings: const RouteSettings(name: 'game'), builder: (_) => GameScreen(store: store)));
  }

  Future<void> _pickLanguage(BuildContext context) async {
    final current = store.languageChoice;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(tr('Language'), style: const TextStyle(fontFamily: displayFont)),
        children: [
          for (final (code, label) in [('system', tr('Phone language')), ('en', 'English'), ('es', 'Español'), ('pt', 'Português')])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, code),
              child: Row(children: [
                Icon(code == current ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 20, color: Palette.crimson),
                const SizedBox(width: 12),
                Flexible(child: Text(label, style: const TextStyle(fontSize: 17))),
              ]),
            ),
        ],
      ),
    );
    if (choice != null && choice != current) await store.setLanguage(choice);
  }

  Future<void> _new(BuildContext context) async {
    if (store.hasGame) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('Abandon your dynasty?'), style: const TextStyle(fontFamily: displayFont)),
          content: Text(tr('House {house} will be lost forever.', {'house': store.state!.house})),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Keep it'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Abandon'))),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
    }
    final started = await Navigator.of(context).push<bool>(MaterialPageRoute(settings: const RouteSettings(name: 'new_dynasty'), builder: (_) => NewDynastyScreen(store: store)));
    if (started == true && context.mounted) _play(context);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final s = store.state;
        final has = store.hasGame;
        return Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Palette.parchmentDark, Palette.parchment, Palette.parchmentDark],
              ),
            ),
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(child: Shield(s?.heraldry ?? const Heraldry(0, 0, 3, 9), size: 110)),
                        const SizedBox(height: 18),
                        const Text('DYNASTY',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontFamily: displayFont, fontSize: 46, fontWeight: FontWeight.w900, color: Palette.crimson, letterSpacing: 4)),
                        Text(tr('Medieval Life Sim'),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontFamily: displayFont, fontSize: 20, color: Palette.ink, letterSpacing: 2)),
                        const SizedBox(height: 8),
                        Text(tr('From serf to sovereign, one generation at a time.'),
                            textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontStyle: FontStyle.italic, color: Palette.inkSoft)),
                        const SizedBox(height: 32),
                        if (has) ...[
                          FilledButton(
                            onPressed: () => _play(context),
                            child: Column(
                              children: [
                                Text(tr('CONTINUE')),
                                Text(tr('{title} of House {house} · Gen {gen}', {'title': s!.current.title, 'house': s.house, 'gen': s.generation}),
                                    style: const TextStyle(fontFamily: bodyFont, fontSize: 14, fontWeight: FontWeight.w400)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        has
                            ? OutlinedButton(onPressed: () => _new(context), child: Text(tr('Found a New Dynasty')))
                            : FilledButton(onPressed: () => _new(context), child: Text(tr('FOUND A DYNASTY'))),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute(settings: const RouteSettings(name: 'hall_of_ancestors'), builder: (_) => HallScreen(store: store))),
                          child: Text(tr('Hall of Ancestors')),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          tr('Lives lived {lives} · Crowns won {crowns} · Epithets {got}/{all}',
                              {'lives': store.meta.lives, 'crowns': store.meta.crowns, 'got': store.meta.epithets.length, 'all': store.allEpithets.length}),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 14, color: Palette.inkSoft),
                        ),
                        TextButton.icon(
                          onPressed: () => _pickLanguage(context),
                          icon: const Icon(Icons.language, size: 18),
                          label: Text(I18n.names[I18n.lang]!),
                        ),
                        // Required by Google's consent rules where they apply (EEA/UK).
                        FutureBuilder<bool>(
                          future: Ads.privacyOptionsRequired(),
                          builder: (_, snap) => snap.data == true
                              ? TextButton(onPressed: Ads.showPrivacyOptions, child: Text(tr('Privacy settings')))
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class NewDynastyScreen extends StatefulWidget {
  final GameStore store;
  const NewDynastyScreen({super.key, required this.store});

  @override
  State<NewDynastyScreen> createState() => _NewDynastyScreenState();
}

class _NewDynastyScreenState extends State<NewDynastyScreen> {
  final _house = TextEditingController();
  final _name = TextEditingController();
  String? _sex;

  @override
  void dispose() {
    _house.dispose();
    _name.dispose();
    super.dispose();
  }

  void _start() {
    widget.store.newDynasty(house: _house.text, name: _name.text, sex: _sex);
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    InputDecoration deco(String label, String hint) => InputDecoration(
          labelText: label,
          hintText: hint,
          filled: true,
          fillColor: Palette.vellum,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
        );
    return Scaffold(
      appBar: AppBar(title: Text(tr('Found a Dynasty'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              tr('You will be born into a humble family: most likely serfs or peasants. '
                  'Live, marry, scheme and survive. When you die, play on as your heir. '
                  'Can your house rise to the throne?'),
              style: TextStyle(fontSize: 17),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _house,
              textCapitalization: TextCapitalization.words,
              maxLength: 18,
              decoration: deco(tr('House name'), tr('Leave blank for a random house')),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              maxLength: 14,
              decoration: deco(tr('Your first name'), tr('Leave blank for a random name')),
            ),
            const SizedBox(height: 8),
            SegmentedButton<String?>(
              // No check icon: at 360dp it squeezed "Aleatório" onto two lines.
              showSelectedIcon: false,
              segments: [
                for (final (v, l) in [(null, tr('Random')), ('m', tr('Male')), ('f', tr('Female'))])
                  ButtonSegment(value: v, label: FittedBox(fit: BoxFit.scaleDown, child: Text(l, maxLines: 1))),
              ],
              selected: {_sex},
              onSelectionChanged: (v) => setState(() => _sex = v.first),
            ),
            const SizedBox(height: 28),
            FilledButton(onPressed: _start, child: Text(tr('BEGIN YOUR LIFE'))),
          ],
        ),
      ),
    );
  }
}

class HallScreen extends StatelessWidget {
  final GameStore store;
  const HallScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final s = store.state;
    final ancestors = s?.ancestors.reversed.toList() ?? const <Ancestor>[];
    final all = store.allEpithets.toList()..sort();
    final m = store.meta;
    Widget heading(String t) => Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 8),
          child: Text(t, style: const TextStyle(fontFamily: displayFont, fontSize: 18, fontWeight: FontWeight.w700, color: Palette.crimson)),
        );
    return Scaffold(
      appBar: AppBar(title: Text(tr('Hall of Ancestors'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Panel(
              child: Column(
                children: [
                  Text(tr('Lives lived: {lives}   ·   Dynasties founded: {d}', {'lives': m.lives, 'd': m.dynasties}), style: const TextStyle(fontSize: 16)),
                  Text(tr('Longest dynasty: {g} generations   ·   Crowns won: {c}', {'g': m.bestGenerations, 'c': m.crowns}),
                      style: const TextStyle(fontSize: 16)),
                  Text(tr('Highest rank: {rank}', {'rank': tr(Tuning.ranks[m.bestRank])}), style: const TextStyle(fontSize: 16)),
                ],
              ),
            ),
            if (s != null) ...[
              heading(tr('House {name}', {'name': s.house})),
              if (ancestors.isEmpty)
                Text(tr('No ancestors yet. Your story has only begun.'), style: const TextStyle(color: Palette.inkSoft))
              else
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OutlinedButton.icon(
                    onPressed: () => openFamilyTree(context, store),
                    icon: const Icon(Icons.account_tree),
                    label: Text(tr('View the family tree')),
                  ),
                ),
              for (final a in ancestors)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: GestureDetector(
                    onTap: () => showAncestorSheet(context, store, a),
                    child: Panel(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 30,
                            child: Text('${a.generation}',
                                style: const TextStyle(fontFamily: displayFont, fontSize: 20, fontWeight: FontWeight.w700, color: Palette.gold)),
                          ),
                          Portrait(portraitOfAncestor(a), size: 44),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${a.name} ${trEpithet(a.epithet, a.sex)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                                Text(tr('{rank} · {born}–{died} · died {cause}', {'rank': trRank(a.rankTitle, a.sex), 'born': a.birthYear, 'died': a.deathYear, 'cause': trCause(a.cause)}),
                                    style: const TextStyle(fontSize: 14, color: Palette.inkSoft)),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right, color: Palette.border),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
            heading(tr('Epithets collected ({got}/{all})', {'got': m.epithets.length, 'all': all.length})),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in all)
                  Chip(
                    label: Text(m.epithets.contains(e) ? tr(e) : '???'),
                    backgroundColor: m.epithets.contains(e) ? Palette.gold.withValues(alpha: 0.25) : Palette.parchmentDark,
                    side: const BorderSide(color: Palette.border),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
