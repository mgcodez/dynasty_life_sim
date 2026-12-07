import 'package:material_ui/material_ui.dart';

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

  Future<void> _new(BuildContext context) async {
    if (store.hasGame) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Abandon your dynasty?', style: TextStyle(fontFamily: displayFont)),
          content: Text('House ${store.state!.house} will be lost forever.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep it')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Abandon')),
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
                        const Text('Medieval Life Sim',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontFamily: displayFont, fontSize: 20, color: Palette.ink, letterSpacing: 2)),
                        const SizedBox(height: 8),
                        const Text('From serf to sovereign, one generation at a time.',
                            textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontStyle: FontStyle.italic, color: Palette.inkSoft)),
                        const SizedBox(height: 32),
                        if (has) ...[
                          FilledButton(
                            onPressed: () => _play(context),
                            child: Column(
                              children: [
                                const Text('CONTINUE'),
                                Text('${s!.current.title} of House ${s.house} · Gen ${s.generation}',
                                    style: const TextStyle(fontFamily: bodyFont, fontSize: 14, fontWeight: FontWeight.w400)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        has
                            ? OutlinedButton(onPressed: () => _new(context), child: const Text('Found a New Dynasty'))
                            : FilledButton(onPressed: () => _new(context), child: const Text('FOUND A DYNASTY')),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute(settings: const RouteSettings(name: 'hall_of_ancestors'), builder: (_) => HallScreen(store: store))),
                          child: const Text('Hall of Ancestors'),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          'Lives lived ${store.meta.lives} · Crowns won ${store.meta.crowns} · Epithets ${store.meta.epithets.length}/${store.allEpithets.length}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 14, color: Palette.inkSoft),
                        ),
                        // Required by Google's consent rules where they apply (EEA/UK).
                        FutureBuilder<bool>(
                          future: Ads.privacyOptionsRequired(),
                          builder: (_, snap) => snap.data == true
                              ? TextButton(onPressed: Ads.showPrivacyOptions, child: const Text('Privacy settings'))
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
      appBar: AppBar(title: const Text('Found a Dynasty')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'You will be born into a humble family: most likely serfs or peasants. '
              'Live, marry, scheme and survive. When you die, play on as your heir. '
              'Can your house rise to the throne?',
              style: TextStyle(fontSize: 17),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _house,
              textCapitalization: TextCapitalization.words,
              maxLength: 18,
              decoration: deco('House name', 'Leave blank for a random house'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              maxLength: 14,
              decoration: deco('Your first name', 'Leave blank for a random name'),
            ),
            const SizedBox(height: 8),
            SegmentedButton<String?>(
              segments: const [
                ButtonSegment(value: null, label: Text('Random')),
                ButtonSegment(value: 'm', label: Text('Male')),
                ButtonSegment(value: 'f', label: Text('Female')),
              ],
              selected: {_sex},
              onSelectionChanged: (v) => setState(() => _sex = v.first),
            ),
            const SizedBox(height: 28),
            FilledButton(onPressed: _start, child: const Text('BEGIN YOUR LIFE')),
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
      appBar: AppBar(title: const Text('Hall of Ancestors')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Panel(
              child: Column(
                children: [
                  Text('Lives lived: ${m.lives}   ·   Dynasties founded: ${m.dynasties}', style: const TextStyle(fontSize: 16)),
                  Text('Longest dynasty: ${m.bestGenerations} generations   ·   Crowns won: ${m.crowns}',
                      style: const TextStyle(fontSize: 16)),
                  Text('Highest rank: ${Tuning.ranks[m.bestRank]}', style: const TextStyle(fontSize: 16)),
                ],
              ),
            ),
            if (s != null) ...[
              heading('House ${s.house}'),
              if (ancestors.isEmpty)
                const Text('No ancestors yet. Your story has only begun.', style: TextStyle(color: Palette.inkSoft))
              else
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OutlinedButton.icon(
                    onPressed: () => openFamilyTree(context, store),
                    icon: const Icon(Icons.account_tree),
                    label: const Text('View the family tree'),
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
                                Text('${a.name} ${a.epithet}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                                Text('${a.rankTitle} · ${a.birthYear}–${a.deathYear} · died ${a.cause}',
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
            heading('Epithets collected (${m.epithets.length}/${all.length})'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in all)
                  Chip(
                    label: Text(m.epithets.contains(e) ? e : '???'),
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
