import 'package:material_ui/material_ui.dart';

import '../game/i18n.dart';
import '../game/models.dart';
import '../game/tuning.dart';
import 'ads.dart';
import 'heraldry.dart';
import 'portrait.dart';
import 'store.dart';
import 'tabs.dart';
import 'theme.dart';

void openFamilyTree(BuildContext context, GameStore store) {
  Navigator.of(context).push(MaterialPageRoute(
    settings: const RouteSettings(name: 'family_tree'),
    builder: (_) => FamilyTreeScreen(store: store),
  ));
}

PortraitData portraitOfAncestor(Ancestor a) => PortraitData(
      seed: PortraitData.seedFor(a.name),
      sex: a.sex,
      age: a.age.clamp(0, 80),
      rank: a.rank,
      mood: 60,
      alive: false,
    );

PortraitData _portraitOfSpouse(Ancestor a) => PortraitData(
      seed: PortraitData.seedFor(a.spouseName!),
      sex: a.spouseSex ?? (a.sex == 'm' ? 'f' : 'm'),
      age: a.age.clamp(16, 80),
      rank: a.rank,
      mood: 60,
      alive: false,
    );

PortraitData _portraitOfKin(Kin k, int rank, {required int age}) =>
    PortraitData(seed: PortraitData.seedFor(k.name), sex: k.sex, age: age, rank: rank, alive: k.alive);

/// Every generation of the house, from the founder down to the living, with
/// spouses, children and the line of succession.
class FamilyTreeScreen extends StatelessWidget {
  final GameStore store;
  const FamilyTreeScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final s = store.state;
          return Scaffold(
            appBar: AppBar(title: Text(tr('Family Tree'))),
            body: SafeArea(
              child: s == null
                  ? Center(child: Text(tr('No house yet. Found a dynasty to begin your family tree.')))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
                      children: [
                        _TreeHeader(store: store),
                        const SizedBox(height: 14),
                        for (var i = 0; i < s.ancestors.length; i++) ...[
                          _GenerationCard(
                            store: store,
                            a: s.ancestors[i],
                            onTap: () => showAncestorSheet(context, store, s.ancestors[i]),
                          ),
                          if (i < s.ancestors.length - 1 || s.current.alive) _Link(ancestor: s.ancestors[i]),
                        ],
                        if (s.current.alive) _LivingCard(state: s),
                        if (s.dynastyOver)
                          Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: Text(tr('The line of House {house} ends here.', {'house': s.house}),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontFamily: displayFont, fontSize: 16, color: Palette.crimson)),
                          ),
                      ],
                    ),
            ),
          );
        },
      );
}

/// How each starting rank is described ("Founded 1203 by serfs").
const familyFounders = ['serfs', 'peasants', 'free townsfolk', 'a knight', 'a lord', 'a count', 'a duke', 'royalty'];

class _TreeHeader extends StatelessWidget {
  final GameStore store;
  const _TreeHeader({required this.store});

  @override
  Widget build(BuildContext context) {
    final s = store.state!;
    final founded = s.ancestors.isNotEmpty ? s.ancestors.first.birthYear : s.current.birthYear;
    final effigies = s.ancestors.where((a) => a.effigy).length;
    final living = s.current.alive;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Shield(s.heraldry, size: 54),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('House {name}', {'name': s.house}), style: const TextStyle(fontFamily: displayFont, fontSize: 19, fontWeight: FontWeight.w700)),
              Text(
                tr(s.generation == 1 ? 'Founded {year} by {founders} · 1 generation' : 'Founded {year} by {founders} · {n} generations',
                    {'year': founded, 'founders': tr(familyFounders[s.foundingRank]), 'n': s.generation}),
                style: const TextStyle(fontSize: 15, color: Palette.inkSoft),
              ),
              if (effigies > 0)
                Text(tr(effigies == 1 ? '1 stone effigy · +1 prestige a year' : '{n} stone effigies · +{n} prestige a year', {'n': effigies}),
                    style: const TextStyle(fontSize: 14, color: Palette.forest, fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
        if (living && s.ancestors.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            store.engine!.honouredThisYear
                ? tr('You have honoured an ancestor this year. Age up to honour another.')
                : tr('Tap an ancestor to read their story and honour their memory (once a year).'),
            style: const TextStyle(fontSize: 14, fontStyle: FontStyle.italic, color: Palette.inkSoft),
          ),
        ],
      ]),
    );
  }
}

class _GenerationCard extends StatelessWidget {
  final GameStore store;
  final Ancestor a;
  final VoidCallback onTap;
  const _GenerationCard({required this.store, required this.a, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final rose = a.startRank != null && a.rank != a.startRank;
    return Material(
      color: Palette.vellum,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: a.effigy ? Palette.gold : Palette.border, width: a.effigy ? 2 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Portrait(portraitOfAncestor(a), size: 56),
              if (a.spouseName != null)
                Padding(
                  padding: const EdgeInsets.only(left: 2, top: 22),
                  child: Portrait(_portraitOfSpouse(a), size: 34),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('GENERATION {n}', {'n': a.generation}),
                      style: const TextStyle(fontFamily: displayFont, fontSize: 11, letterSpacing: 1, color: Palette.crimson, fontWeight: FontWeight.w700)),
                  Text('${a.name} ${trEpithet(a.epithet, a.sex)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, height: 1.15)),
                  Text(tr('{rank} · {born}–{died} · died aged {age}', {'rank': trRank(a.rankTitle, a.sex), 'born': a.birthYear, 'died': a.deathYear, 'age': a.age}),
                      style: const TextStyle(fontSize: 14, color: Palette.inkSoft)),
                  if (a.spouseName != null)
                    Text(tr('Married {name}', {'name': a.spouseName}), style: const TextStyle(fontSize: 14, color: Palette.inkSoft)),
                  if (rose)
                    Text(
                      a.rank > a.startRank!
                          ? tr('Rose from {rank}', {'rank': trRank(Tuning.rankTitle(a.startRank!, a.sex), a.sex)})
                          : tr('Fell from {rank}', {'rank': trRank(Tuning.rankTitle(a.startRank!, a.sex), a.sex)}),
                      style: TextStyle(fontSize: 14, color: a.rank > a.startRank! ? Palette.forest : Palette.crimson, fontWeight: FontWeight.w600),
                    ),
                ]),
              ),
              const Icon(Icons.chevron_right, color: Palette.border),
            ]),
            if (a.kin.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final k in a.kin) _KinChip(k: k, rank: a.rank, heir: k.name == a.heir && !a.heirCousin),
              ]),
            ] else if (a.children > 0) ...[
              const SizedBox(height: 6),
              Text(tr(a.children == 1 ? '1 child survived them' : '{n} children survived them', {'n': a.children}),
                  style: const TextStyle(fontSize: 14, color: Palette.inkSoft)),
            ],
            if (a.effigy || a.honours > 0) ...[
              const SizedBox(height: 8),
              Row(children: [
                if (a.effigy) ...[
                  const Icon(Icons.account_balance, size: 16, color: Palette.gold),
                  const SizedBox(width: 4),
                  Text(tr('Effigy raised'), style: const TextStyle(fontSize: 13, color: Palette.gold, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 12),
                ],
                if (a.honours > 0) ...[
                  const Icon(Icons.local_fire_department, size: 16, color: Palette.crimson),
                  const SizedBox(width: 4),
                  Text(tr(a.honours == 1 ? 'Honoured 1 time' : 'Honoured {n} times', {'n': a.honours}), style: const TextStyle(fontSize: 13, color: Palette.inkSoft)),
                ],
              ]),
            ],
          ]),
        ),
      ),
    );
  }
}

class _KinChip extends StatelessWidget {
  final Kin k;
  final int rank;
  final bool heir;
  const _KinChip({required this.k, required this.rank, required this.heir});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(3, 3, 9, 3),
        decoration: BoxDecoration(
          color: heir ? Palette.gold.withValues(alpha: 0.18) : Palette.parchment,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: heir ? Palette.gold : Palette.border, width: heir ? 1.8 : 1),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Opacity(opacity: k.alive ? 1 : 0.55, child: Portrait(_portraitOfKin(k, rank, age: 20), size: 24)),
          const SizedBox(width: 5),
          Text(
            k.alive ? k.name : '${k.name} †',
            style: TextStyle(fontSize: 14, fontWeight: heir ? FontWeight.w700 : FontWeight.w500, color: k.alive ? Palette.ink : Palette.inkSoft),
          ),
          if (heir) ...[
            const SizedBox(width: 3),
            const Icon(Icons.star, size: 14, color: Palette.gold),
          ],
        ]),
      );
}

/// The line of succession between two generations.
class _Link extends StatelessWidget {
  final Ancestor ancestor;
  const _Link({required this.ancestor});

  @override
  Widget build(BuildContext context) {
    final heir = ancestor.heir;
    final label = heir == null ? null : (ancestor.heirCousin ? tr('A distant cousin, {name}, takes up the name', {'name': heir}) : tr('{name} inherits', {'name': heir}));
    return SizedBox(
      height: 34,
      child: Row(children: [
        const SizedBox(width: 39),
        CustomPaint(size: const Size(3, 34), painter: _LinePainter(dashed: ancestor.heirCousin)),
        const SizedBox(width: 10),
        if (label != null)
          Expanded(child: Text(label, style: const TextStyle(fontSize: 14, fontStyle: FontStyle.italic, color: Palette.inkSoft))),
      ]),
    );
  }
}

class _LinePainter extends CustomPainter {
  final bool dashed;
  _LinePainter({required this.dashed});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Palette.gold
      ..strokeWidth = size.width
      ..strokeCap = StrokeCap.round;
    final x = size.width / 2;
    if (!dashed) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      return;
    }
    for (var y = 0.0; y < size.height; y += 8) {
      canvas.drawLine(Offset(x, y), Offset(x, (y + 4).clamp(0, size.height)), paint);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.dashed != dashed;
}

/// The living head of the house, with their own family.
class _LivingCard extends StatelessWidget {
  final GameState state;
  const _LivingCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final p = state.current;
    final sp = p.spouse;
    final heirName = p.livingChildren.isEmpty ? null : (p.livingChildren..sort((a, b) => b.age.compareTo(a.age))).first.name;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Palette.gold.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Palette.gold, width: 2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Portrait(portraitOf(state), size: 56),
          if (sp != null)
            Padding(
              padding: const EdgeInsets.only(left: 2, top: 22),
              child: Portrait(portraitOfRelative(sp, p.rank), size: 34),
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('GENERATION {n} · YOU', {'n': state.generation}),
                  style: const TextStyle(fontFamily: displayFont, fontSize: 11, letterSpacing: 1, color: Palette.crimson, fontWeight: FontWeight.w700)),
              Text(p.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, height: 1.15)),
              Text(tr('{rank} · born {born} · age {age}', {'rank': trRank(p.rankTitle, p.sex), 'born': p.birthYear, 'age': p.age}), style: const TextStyle(fontSize: 14, color: Palette.inkSoft)),
              if (sp != null)
                Text(tr(sp.alive ? 'Married to {name}' : 'Widowed by {name}', {'name': sp.name}), style: const TextStyle(fontSize: 14, color: Palette.inkSoft)),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        if (p.children.isEmpty)
          Text(tr('No children yet. The house needs an heir!'), style: const TextStyle(fontSize: 14, fontStyle: FontStyle.italic, color: Palette.inkSoft))
        else
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final c in p.children)
              _KinChip(k: Kin(c.name, c.sex, alive: c.alive), rank: p.rank, heir: c.name == heirName),
          ]),
      ]),
    );
  }
}

/// An ancestor's story, and (while a descendant lives) ways to honour them.
Future<void> showAncestorSheet(BuildContext context, GameStore store, Ancestor a) async {
  final s = store.state;
  final engine = store.engine;
  final canHonour = s != null && engine != null && s.current.alive && s.ancestors.contains(a);
  final action = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Portrait(portraitOfAncestor(a), size: 84),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${a.name} ${trEpithet(a.epithet, a.sex)}',
                      style: const TextStyle(fontFamily: displayFont, fontSize: 20, fontWeight: FontWeight.w700, color: Palette.crimson)),
                  Text(s == null ? trRank(a.rankTitle, a.sex) : tr('{rank} of House {house}', {'rank': trRank(a.rankTitle, a.sex), 'house': s.house}), style: const TextStyle(fontSize: 16)),
                  Text(tr('{born}–{died} · died {cause}, aged {age}', {'born': a.birthYear, 'died': a.deathYear, 'cause': trCause(a.cause), 'age': a.age}),
                      style: const TextStyle(fontSize: 14, color: Palette.inkSoft)),
                  if (canHonour && s.generation > a.generation)
                    Text(tr('Your {kin}', {'kin': engine.kinWord(a)}), style: const TextStyle(fontSize: 14, fontStyle: FontStyle.italic, color: Palette.inkSoft)),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            if (a.spouseName != null) _fact(Icons.favorite, tr('Married {name}', {'name': a.spouseName})),
            if (a.kin.isNotEmpty)
              _fact(Icons.child_care, tr('Children: {list}', {'list': a.kin.map((k) => k.alive ? k.name : '${k.name} †').join(', ')}))
            else if (a.children > 0)
              _fact(Icons.child_care, tr(a.children == 1 ? '1 child survived them' : '{n} children survived them', {'n': a.children})),
            if (a.heir != null) _fact(Icons.star, tr(a.heirCousin ? 'Succeeded by a distant cousin, {name}' : 'Succeeded by {name}', {'name': a.heir})),
            if (a.job != null) _fact(Icons.work, tr('Last served as {job}', {'job': tr(a.job!)})),
            if (a.startRank != null && a.startRank != a.rank)
              _fact(Icons.trending_up, tr('Born {from}, died {to}', {'from': trRank(Tuning.rankTitle(a.startRank!, a.sex), a.sex).toLowerCase(), 'to': trRank(a.rankTitle, a.sex).toLowerCase()})),
            if (a.effigy) _fact(Icons.account_balance, tr('A stone effigy stands over their tomb')),
            if (a.deeds.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(tr('FROM THE CHRONICLE'),
                  style: TextStyle(fontFamily: displayFont, fontSize: 13, fontWeight: FontWeight.w700, color: Palette.crimson, letterSpacing: 1)),
              const SizedBox(height: 4),
              for (final d in a.deeds)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text('• $d', style: const TextStyle(fontSize: 15, height: 1.25)),
                ),
            ],
            if (canHonour)
              // Rebuilds when an ancestral blessing opens another honour.
              ListenableBuilder(
                listenable: store,
                builder: (_, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const SizedBox(height: 12),
                  Text(tr('HONOUR THEIR MEMORY'),
                      style: const TextStyle(fontFamily: displayFont, fontSize: 13, fontWeight: FontWeight.w700, color: Palette.crimson, letterSpacing: 1)),
                  const SizedBox(height: 6),
                  for (final o in engine.honourOptions(a))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: OutlinedButton(
                        onPressed: o.enabled ? () => Navigator.pop(ctx, o.id) : null,
                        style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(o.label),
                          if (!o.enabled && o.reason != null)
                            Text(o.reason!, style: const TextStyle(fontSize: 13, color: Palette.crimson, fontStyle: FontStyle.italic)),
                        ]),
                      ),
                    ),
                  RewardOffer(
                    placement: RewardPlacement.ancestralBlessing,
                    available: engine.canGetBlessing,
                    icon: Icons.local_fire_department,
                    title: tr('Ancestral blessing'),
                    subtitle: tr('Watch a short video to honour one more ancestor this year (once a year)'),
                    onEarned: () async => store.grantBlessing(),
                  ),
                  if (a.honours > 0)
                    Text(tr(a.honours == 1 ? 'Honoured 1 time by their descendants.' : 'Honoured {n} times by their descendants.', {'n': a.honours}),
                        style: const TextStyle(fontSize: 13, color: Palette.inkSoft, fontStyle: FontStyle.italic)),
                ]),
              ),
          ]),
        ),
      ),
    ),
  );
  if (action == null || !context.mounted) return;
  final result = store.honourAncestor(a, action);
  await showOutcomeSheet(context, title: '${a.name} ${trEpithet(a.epithet, a.sex)}', result: result);
}

Widget _fact(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 17, color: Palette.gold)),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 15))),
      ]),
    );
