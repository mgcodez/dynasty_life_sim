import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../game/i18n.dart';
import '../game/models.dart';
import 'ads.dart';
import 'analytics.dart';
import 'game_screen.dart';
import 'heraldry.dart';
import 'portrait.dart';
import 'home_screen.dart';
import 'store.dart';
import 'tabs.dart';
import 'theme.dart';

class DeathScreen extends StatefulWidget {
  final GameStore store;
  const DeathScreen({super.key, required this.store});

  @override
  State<DeathScreen> createState() => _DeathScreenState();
}

class _DeathScreenState extends State<DeathScreen> {
  final _cardKey = GlobalKey();
  bool _sharing = false;

  GameStore get store => widget.store;

  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    try {
      final boundary = _cardKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final s = store.state!;
      final a = s.ancestors.last;
      Analytics.shareLife(a.epithet); // analytics stays English
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(bytes!.buffer.asUint8List(), mimeType: 'image/png', name: 'dynasty.png')],
        text: tr('{who} of House {house}: {rank}, died aged {age}. Generation {gen} of my dynasty in Dynasty: Medieval Life Sim.',
            {'who': '${a.name} ${trEpithet(a.epithet, a.sex)}', 'house': s.house, 'rank': trRank(a.rankTitle, a.sex), 'age': a.age, 'gen': s.generation}),
        sharePositionOrigin: origin,
      ));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Could not share: {e}', {'e': e}))));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  bool _leaving = false;

  /// Interstitial between lives (capped); the other is on AGE +1 in play.
  Future<void> _betweenLives() async {
    _leaving = true;
    await Ads.maybeShowBetweenLives(livesLived: store.meta.lives);
  }

  Future<void> _continueAs(Relative heir) async {
    if (_leaving) return;
    await _betweenLives();
    if (!mounted) return;
    store.succeed(heir);
    Navigator.of(context).pushReplacement(MaterialPageRoute(settings: const RouteSettings(name: 'game'), builder: (_) => GameScreen(store: store)));
  }

  Future<void> _cousin() async {
    if (_leaving) return;
    await _betweenLives();
    if (!mounted) return;
    store.succeedCousin();
    Navigator.of(context).pushReplacement(MaterialPageRoute(settings: const RouteSettings(name: 'game'), builder: (_) => GameScreen(store: store)));
  }

  Future<void> _secondChance() async {
    if (_leaving) return;
    store.secondChance();
    if (!mounted || !store.state!.current.alive) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(settings: const RouteSettings(name: 'game'), builder: (_) => GameScreen(store: store)));
  }

  Future<void> _endDynasty() async {
    if (_leaving) return;
    await _betweenLives();
    if (!mounted) return;
    store.abandon();
    Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(settings: const RouteSettings(name: 'home'), builder: (_) => HomeScreen(store: store)), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final s = store.state!;
    final heirs = store.engine!.heirs();
    final canCousin = store.engine!.canCallCousin;
    return Scaffold(
      appBar: AppBar(title: Text(tr('A Life Ends')), automaticallyImplyLeading: false),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            RepaintBoundary(key: _cardKey, child: LifeCard(state: s)),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _sharing ? null : _share,
              icon: const Icon(Icons.ios_share),
              label: Text(tr('Share this life')),
            ),
            RewardOffer(
              placement: RewardPlacement.secondChance,
              available: store.engine!.canSecondChance,
              icon: Icons.favorite,
              title: tr('A second chance at life'),
              subtitle: tr('Watch a short video to survive (once per life)'),
              onEarned: _secondChance,
            ),
            const SizedBox(height: 18),
            if (heirs.isNotEmpty) ...[
              Text(tr('Choose your heir'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: displayFont, fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(tr('You will continue the dynasty as them.'),
                  textAlign: TextAlign.center, style: TextStyle(color: Palette.inkSoft)),
              const SizedBox(height: 10),
              for (final h in heirs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _HeirTile(heir: h, rank: s.current.rank, onTap: () => _continueAs(h)),
                ),
            ] else if (canCousin) ...[
              Text(tr('No children survive you.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: displayFont, fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(tr('A distant cousin can claim the name, but the house will fall one rank and lose half its prestige.'),
                  textAlign: TextAlign.center, style: TextStyle(color: Palette.inkSoft)),
              const SizedBox(height: 10),
              FilledButton(onPressed: _cousin, child: Text(tr('Summon a cousin'))),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: _endDynasty, child: Text(tr('Let the house end'))),
            ] else ...[
              Text(tr('The line of House {house} ends here.', {'house': s.house}),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontFamily: displayFont, fontSize: 18, fontWeight: FontWeight.w700, color: Palette.crimson)),
              const SizedBox(height: 4),
              Text(tr(s.generation == 1 ? 'House {house} lasted 1 generation.' : 'House {house} lasted {n} generations.', {'house': s.house, 'n': s.generation}),
                  textAlign: TextAlign.center, style: const TextStyle(color: Palette.inkSoft)),
              const SizedBox(height: 12),
              FilledButton(onPressed: _endDynasty, child: Text(tr('Found a new dynasty'))),
            ],
          ],
        ),
      ),
    );
  }
}

class _HeirTile extends StatelessWidget {
  final Relative heir;
  final int rank;
  final VoidCallback onTap;
  const _HeirTile({required this.heir, required this.rank, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final st = heir.stats;
    return Material(
      color: Palette.vellum,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: const BorderSide(color: Palette.border)),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Portrait(portraitOfRelative(heir, rank), size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('{name}, age {age}', {'name': heir.name, 'age': heir.age}), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    Text(tr('Wits {w} · Strength {s} · Charm {c} · Health {h}', {'w': st['wits'], 's': st['strength'], 'c': st['charm'], 'h': st['health']}),
                        style: const TextStyle(fontSize: 14, color: Palette.inkSoft)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Palette.crimson),
            ],
          ),
        ),
      ),
    );
  }
}

/// The shareable summary of the life that just ended.
class LifeCard extends StatelessWidget {
  final GameState state;
  const LifeCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final s = state;
    final a = s.ancestors.last;
    final p = s.current;
    final highlights = p.log.where((e) => e.major).map((e) => e.text).toList();
    final shown = highlights.length <= 5 ? highlights : [...highlights.take(2), ...highlights.skip(highlights.length - 3)];
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Palette.vellum,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Palette.gold, width: 3),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Portrait(portraitOf(s), size: 84),
              const SizedBox(width: 14),
              Shield(s.heraldry, size: 70),
            ],
          ),
          const SizedBox(height: 8),
          Text('${a.name} ${trEpithet(a.epithet, a.sex)}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: displayFont, fontSize: 24, fontWeight: FontWeight.w700, color: Palette.crimson)),
          Text(tr('{rank} of House {house}', {'rank': trRank(a.rankTitle, a.sex), 'house': s.house}),
              textAlign: TextAlign.center, style: const TextStyle(fontFamily: displayFont, fontSize: 15)),
          const SizedBox(height: 4),
          Text(tr('{born} – {died} · died {cause}, aged {age}', {'born': a.birthYear, 'died': a.deathYear, 'cause': trCause(a.cause), 'age': a.age}),
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontStyle: FontStyle.italic, color: Palette.inkSoft)),
          const Divider(color: Palette.border, height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _Fact(tr('Generation'), '${s.generation}'),
              _Fact(tr('Children'), '${p.children.length}'),
              _Fact(tr('Gold'), '${s.gold}'),
              _Fact(tr('Prestige'), '${s.prestige}'),
            ],
          ),
          if (shown.isNotEmpty) ...[
            const Divider(color: Palette.border, height: 24),
            for (final h in shown)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('• $h', style: const TextStyle(fontSize: 15, height: 1.2)),
              ),
          ],
          const SizedBox(height: 10),
          const Text('Dynasty: Medieval Life Sim', // brand, untranslated
              style: TextStyle(fontFamily: displayFont, fontSize: 11, color: Palette.inkSoft, letterSpacing: 1)),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  final String label;
  final String value;
  const _Fact(this.label, this.value);

  @override
  // Expanded + scaleDown: four facts share 360dp even in Spanish/Portuguese.
  Widget build(BuildContext context) => Expanded(
        child: Column(
          children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(fontFamily: displayFont, fontSize: 18, fontWeight: FontWeight.w700))),
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: const TextStyle(fontSize: 13, color: Palette.inkSoft))),
          ],
        ),
      );
}
