import 'package:material_ui/material_ui.dart';

import '../game/careers.dart';
import '../game/content.dart';
import '../game/engine.dart';
import '../game/estate.dart';
import '../game/models.dart';
import '../game/tuning.dart';
import 'activity_icons.dart';
import 'ads.dart';
import 'effects.dart';
import 'family_tree.dart';
import 'heraldry.dart';
import 'home_screen.dart';
import 'portrait.dart';
import 'store.dart';
import 'theme.dart';

// ------------------------------------------------------------------ shared bits

class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final bool dim;
  const _Card({required this.child, this.padding = const EdgeInsets.all(12), this.onTap, this.dim = false});

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: dim ? 0.55 : 1,
        child: Material(
          color: Palette.vellum,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: Palette.border)),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      );
}

class _Section extends StatelessWidget {
  final String text;
  final String? trailing;
  const _Section(this.text, {this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(text.toUpperCase(),
                  style: const TextStyle(fontFamily: displayFont, fontSize: 14, fontWeight: FontWeight.w700, color: Palette.crimson, letterSpacing: 1)),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              // Flexible so long notes wrap instead of overflowing (large text sizes, narrow phones).
              Flexible(child: Text(trailing!, textAlign: TextAlign.right, style: const TextStyle(fontSize: 14, color: Palette.inkSoft))),
            ],
          ],
        ),
      );
}

/// A small sheet showing what just happened (gift given, field bought...).
Future<void> showOutcomeSheet(BuildContext context, {required String title, required OutcomeResult result}) {
  return showModalBottomSheet(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: const TextStyle(fontFamily: displayFont, fontSize: 18, fontWeight: FontWeight.w700, color: Palette.crimson)),
            const SizedBox(height: 10),
            Text(result.text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontStyle: FontStyle.italic)),
            if (result.deltas.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < result.deltas.length; i++)
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: Duration(milliseconds: reduceMotion(ctx) ? 0 : 300 + 100 * i),
                      curve: Curves.easeOutBack,
                      builder: (_, v, child) => Transform.scale(scale: 0.5 + 0.5 * v, child: child),
                      child: _Chip(result.deltas[i]),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Continue'))),
          ],
        ),
      ),
    ),
  );
}

class _Chip extends StatelessWidget {
  final String text;
  const _Chip(this.text);

  @override
  Widget build(BuildContext context) {
    final neg = text.startsWith('-');
    final color = neg ? Palette.crimson : Palette.forest;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 14)),
    );
  }
}

/// An opt-in rewarded-ad offer. Hidden unless an ad is loaded and [available].
class RewardOffer extends StatelessWidget {
  final RewardPlacement placement;
  final bool available;
  final IconData icon;
  final String title;
  final String subtitle;
  final Future<void> Function() onEarned;
  const RewardOffer({
    super.key,
    required this.placement,
    required this.available,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onEarned,
  });

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Set<RewardPlacement>>(
        valueListenable: Ads.ready,
        builder: (context, ready, _) {
          if (!available) return const SizedBox.shrink();
          if (!ready.contains(placement)) {
            Ads.want(placement);
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Material(
              color: Palette.gold.withValues(alpha: 0.16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: Palette.gold, width: 1.5)),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () async {
                  if (await Ads.showRewarded(placement)) await onEarned();
                },
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    Icon(icon, color: Palette.gold, size: 30),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                        Text(subtitle, style: const TextStyle(fontSize: 14, color: Palette.inkSoft)),
                      ]),
                    ),
                    const Icon(Icons.ondemand_video, color: Palette.gold),
                  ]),
                ),
              ),
            ),
          );
        },
      );
}

bool _ranksUp(EventDef d) => d.choices.any((c) => c.outcomes.any((o) => o.effects.containsKey('rank')));

// ------------------------------------------------------------------ Activities

const activityCategoryOrder = ['Ambition', 'Wealth', 'Mind & Body', 'Love & Family', 'Leisure', 'Faith', 'Other'];

const _categoryIcons = {
  'Ambition': Icons.military_tech,
  'Wealth': Icons.savings,
  'Mind & Body': Icons.self_improvement,
  'Love & Family': Icons.favorite,
  'Leisure': Icons.celebration,
  'Faith': Icons.church,
  'Other': Icons.more_horiz,
};

class ActivitiesTab extends StatelessWidget {
  final GameStore store;
  final void Function(ActivityView) onPick;
  const ActivitiesTab({super.key, required this.store, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final s = store.state!;
    final p = s.current;
    if (p.age < Tuning.actionsMinAge) {
      return const _Empty(
        icon: Icons.child_care,
        title: 'Too young for activities',
        body: 'Babies mostly sleep, eat and stare at geese. Age up to unlock things to do from age 6.',
      );
    }
    final acts = store.engine!.activities();
    final byCat = <String, List<ActivityView>>{};
    for (final a in acts) {
      byCat.putIfAbsent(a.def.category, () => []).add(a);
    }
    for (final list in byCat.values) {
      final order = {for (var i = 0; i < list.length; i++) list[i]: i};
      int score(ActivityView a) => (a.enabled ? 0 : 2) + (_ranksUp(a.def) ? 0 : 1);
      list.sort((a, b) {
        final d = score(a) - score(b);
        return d != 0 ? d : order[a]!.compareTo(order[b]!);
      });
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
      children: [
        _Section('Actions', trailing: '${s.actionsLeft} left this year'),
        if (s.actionsLeft == 0)
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Text('No actions left. Age up to get more.', style: TextStyle(color: Palette.inkSoft, fontStyle: FontStyle.italic)),
          ),
        RewardOffer(
          placement: RewardPlacement.extraAction,
          available: store.engine!.canGetExtraAction,
          icon: Icons.bolt,
          title: 'One more deed this year',
          subtitle: 'Watch a short video for +1 action (once a year)',
          onEarned: () async => store.grantExtraAction(),
        ),
        for (final cat in activityCategoryOrder)
          if (byCat[cat] case final list?) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
              child: Row(children: [
                Icon(_categoryIcons[cat], size: 18, color: Palette.gold),
                const SizedBox(width: 6),
                Text(cat, style: const TextStyle(fontFamily: displayFont, fontSize: 15, fontWeight: FontWeight.w700)),
              ]),
            ),
            for (final a in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _ActivityTile(a: a, onTap: a.enabled ? () => onPick(a) : null),
              ),
          ],
      ],
    );
  }
}

class _ActivityTile extends StatelessWidget {
  final ActivityView a;
  final VoidCallback? onTap;
  final String? title;

  /// Shown instead of the cost line when the tile is enabled.
  final String? note;
  const _ActivityTile({required this.a, this.onTap, this.title, this.note});

  @override
  Widget build(BuildContext context) {
    final cost = a.def.auto ? a.def.choices.first.cost : 0;
    final rank = _ranksUp(a.def);
    return _Card(
      dim: !a.enabled,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Icon(activityIcon(a.def.id), size: 28, color: rank ? Palette.gold : Palette.crimson),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title ?? a.def.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                Text(
                  (rank ? 'Rank up · ' : '') + (a.enabled ? (note ?? (cost > 0 ? 'Costs $cost gold' : 'Free')) : (a.lockReason ?? '')),
                  style: TextStyle(fontSize: 14, color: a.enabled ? Palette.inkSoft : Palette.crimson),
                ),
              ],
            ),
          ),
          if (a.enabled) const Icon(Icons.chevron_right, color: Palette.border),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  const _Empty({required this.icon, required this.title, required this.body});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 54, color: Palette.gold),
            const SizedBox(height: 12),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontFamily: displayFont, fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(body, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: Palette.inkSoft)),
          ]),
        ),
      );
}

// ------------------------------------------------------------------ People

String bondLabel(int b) => b >= 80
    ? 'Devoted'
    : b >= 60
        ? 'Close'
        : b >= 40
            ? 'Cordial'
            : b >= 20
                ? 'Distant'
                : 'Estranged';

Color bondColor(int b) => b >= 60 ? Palette.forest : (b >= 35 ? Palette.gold : Palette.crimson);

class PeopleTab extends StatelessWidget {
  final GameStore store;
  final VoidCallback onGoActivities;
  const PeopleTab({super.key, required this.store, required this.onGoActivities});

  Future<void> _open(BuildContext context, Relative r, String role) async {
    final engine = store.engine!;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Portrait(portraitOfRelative(r, store.state!.current.rank), size: 64),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(r.name, style: const TextStyle(fontFamily: displayFont, fontSize: 20, fontWeight: FontWeight.w700)),
                    Text('Your $role · age ${r.age}', style: const TextStyle(fontSize: 15, color: Palette.inkSoft)),
                    const SizedBox(height: 4),
                    _BondBar(r.bond),
                  ]),
                ),
              ]),
              const SizedBox(height: 14),
              for (final i in engine.interactionsFor(r))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: OutlinedButton(
                    onPressed: i.enabled ? () => Navigator.pop(ctx, i.id) : null,
                    style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(i.label),
                      if (!i.enabled && i.reason != null)
                        Text(i.reason!, style: const TextStyle(fontSize: 13, color: Palette.crimson, fontStyle: FontStyle.italic)),
                    ]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (action == null || !context.mounted) return;
    final result = store.interact(r, action);
    await showOutcomeSheet(context, title: r.name, result: result);
  }

  @override
  Widget build(BuildContext context) {
    final s = store.state!;
    final p = s.current;
    String roleOf(Relative c) => c.sex == 'm' ? 'son' : 'daughter';
    final living = p.children.where((c) => c.alive).toList()..sort((a, b) => b.age.compareTo(a.age));
    final dead = p.children.where((c) => !c.alive).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
      children: [
        const SizedBox(height: 10),
        _FamilyTreeCard(store: store),
        const _Section('Spouse'),
        if (p.married)
          _PersonCard(
            r: p.spouse!,
            role: p.spouse!.sex == 'm' ? 'husband' : 'wife',
            rank: p.rank,
            onTap: () => _open(context, p.spouse!, p.spouse!.sex == 'm' ? 'husband' : 'wife'),
          )
        else
          _Card(
            onTap: p.age >= 16 ? onGoActivities : null,
            child: Row(children: [
              const Icon(Icons.favorite_border, color: Palette.crimson, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  p.age >= 16 ? 'Unmarried. Court someone in Activities › Love & Family.' : 'Too young to marry.',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ]),
          ),
        _Section('Children', trailing: living.isEmpty ? null : '${living.length} living'),
        if (living.isEmpty)
          const _Card(
            child: Text('No children yet. The house needs an heir!', style: TextStyle(fontSize: 16, color: Palette.inkSoft)),
          ),
        for (final c in living)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _PersonCard(r: c, role: roleOf(c), rank: p.rank, onTap: () => _open(context, c, roleOf(c)), heir: c == living.first),
          ),
        for (final c in dead)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _PersonCard(r: c, role: roleOf(c), rank: p.rank),
          ),
        const _Section('Parents'),
        _Card(
          onTap: s.ancestors.isEmpty ? null : () => openFamilyTree(context, store),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${p.fatherName}, your father${p.flags.contains('father_dead') ? '  †' : ''}', style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 4),
            Text('${p.motherName}, your mother${p.flags.contains('mother_dead') ? '  †' : ''}', style: const TextStyle(fontSize: 16)),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 14, 4, 0),
          child: Text(
            'Spend time with your family once a year each. Strong bonds make you happier; a neglected spouse may leave, and a beloved heir inherits with a full heart.',
            style: TextStyle(fontSize: 14, color: Palette.inkSoft, fontStyle: FontStyle.italic),
          ),
        ),
      ],
    );
  }
}

class _BondBar extends StatelessWidget {
  final int bond;
  const _BondBar(this.bond);

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: bond / 100),
              duration: Duration(milliseconds: reduceMotion(context) ? 0 : 500),
              builder: (_, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 8,
                backgroundColor: Palette.parchmentDark,
                valueColor: AlwaysStoppedAnimation(bondColor(bond)),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(bondLabel(bond), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: bondColor(bond))),
      ]);
}

class _PersonCard extends StatelessWidget {
  final Relative r;
  final String role;
  final int rank;
  final VoidCallback? onTap;
  final bool heir;
  const _PersonCard({required this.r, required this.role, required this.rank, this.onTap, this.heir = false});

  @override
  Widget build(BuildContext context) => _Card(
        dim: !r.alive,
        onTap: r.alive ? onTap : null,
        child: Row(children: [
          Portrait(portraitOfRelative(r, rank), size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(r.name,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, decoration: r.alive ? null : TextDecoration.lineThrough)),
                ),
                if (heir) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(color: Palette.gold.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(8)),
                    child: const Text('HEIR', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Palette.ink)),
                  ),
                ],
              ]),
              Text(r.alive ? '${role[0].toUpperCase()}${role.substring(1)} · age ${r.age}' : '${role[0].toUpperCase()}${role.substring(1)} · deceased',
                  style: const TextStyle(fontSize: 14, color: Palette.inkSoft)),
              if (r.alive) ...[const SizedBox(height: 4), _BondBar(r.bond)],
            ]),
          ),
          if (r.alive && onTap != null) const Icon(Icons.chevron_right, color: Palette.border),
        ]),
      );
}

// ------------------------------------------------------------------ Estate

const _estateIcons = <String, IconData>{
  'farmland': Icons.agriculture,
  'cottage': Icons.cottage,
  'workshop': Icons.handyman,
  'mill': Icons.water,
  'townhouse': Icons.home_work,
  'vineyard': Icons.wine_bar,
  'manor': Icons.villa,
  'market_charter': Icons.storefront,
  'fleet': Icons.sailing,
  'castle': Icons.castle,
  'boots': Icons.hiking,
  'fine_clothes': Icons.checkroom,
  'book_of_hours': Icons.menu_book,
  'warhorse': Icons.pets,
  'plate_armour': Icons.shield,
  'tapestry': Icons.texture,
  'holy_relic': Icons.auto_awesome,
  'sceptre': Icons.diamond,
};

IconData estateIcon(String id) => _estateIcons[id] ?? Icons.inventory_2;

class EstateTab extends StatelessWidget {
  final GameStore store;
  const EstateTab({super.key, required this.store});

  Future<void> _buy(BuildContext context, EstateItem item) async {
    final r = store.buyEstate(item.id);
    await showOutcomeSheet(context, title: item.name, result: r);
  }

  Future<void> _sell(BuildContext context, EstateItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Sell ${item.name.toLowerCase()}?', style: const TextStyle(fontFamily: displayFont)),
        content: Text('You will receive ${item.sellPrice} gold.${item.property ? ' It will no longer earn for your house.' : ''}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep it')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sell')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final r = store.sellEstate(item.id);
    await showOutcomeSheet(context, title: item.name, result: r);
  }

  @override
  Widget build(BuildContext context) {
    final e = store.engine!;
    final s = store.state!;
    final owned = estateCatalog.where((i) => e.owned(i.id) > 0).toList();
    final props = estateCatalog.where((i) => i.property && i.rankMin <= s.current.rank + 1).toList();
    final items = estateCatalog.where((i) => !i.property && i.rankMin <= s.current.rank + 1).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
      children: [
        const SizedBox(height: 8),
        _Card(
          child: Row(children: [
            const Icon(Icons.account_balance, color: Palette.gold, size: 34),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Treasury of the house', style: TextStyle(fontFamily: displayFont, fontSize: 15, fontWeight: FontWeight.w700)),
                Text('${s.gold} gold · holdings earn ${e.estateIncome} gold and ${e.estatePrestige} prestige a year',
                    style: const TextStyle(fontSize: 15, color: Palette.inkSoft)),
              ]),
            ),
          ]),
        ),
        RewardOffer(
          placement: RewardPlacement.royalBounty,
          available: e.canGetBounty,
          icon: Icons.redeem,
          title: 'A patron\'s gift: +${e.bountyAmount} gold',
          subtitle: 'Watch a short video (once a year)',
          onEarned: () async {
            final r = store.grantBounty();
            if (context.mounted) await showOutcomeSheet(context, title: 'A patron\'s gift', result: r);
          },
        ),
        _Section('Your holdings', trailing: owned.isEmpty ? null : 'passed to your heir'),
        if (owned.isEmpty)
          const _Card(child: Text('Nothing yet. Every house starts somewhere: a strip of farmland, perhaps?', style: TextStyle(fontSize: 16, color: Palette.inkSoft))),
        for (final i in owned)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _EstateTile(
              item: i,
              count: e.owned(i.id),
              subtitle: i.property ? _yields(e, i) : 'Heirloom',
              action: TextButton(onPressed: () => _sell(context, i), child: Text('Sell ${i.sellPrice}')),
            ),
          ),
        const _Section('Property for sale', trailing: 'earns every year'),
        for (final i in props) _offer(context, e, i),
        const _Section('Possessions', trailing: 'one-time boost'),
        for (final i in items) _offer(context, e, i),
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 10, 4, 0),
          child: Text('Rise in rank to see grander estates.', style: TextStyle(fontSize: 14, color: Palette.inkSoft, fontStyle: FontStyle.italic)),
        ),
      ],
    );
  }

  /// What an owned property gives each year, e.g. "+10 gold/yr · +2 happiness/yr".
  static String _yields(Engine e, EstateItem i) {
    final n = e.owned(i.id);
    return [
      if (i.incomePerYear > 0) '+${e.itemIncome(i) * n} gold/yr',
      if (i.prestigePerYear > 0) '+${i.prestigePerYear * n} prestige/yr',
      if (i.happinessPerYear > 0) '+${i.happinessPerYear * n} happiness/yr',
    ].join(' · ');
  }

  Widget _offer(BuildContext context, Engine e, EstateItem i) {
    final block = e.estateBuyBlock(i);
    final perks = <String>[
      if (i.incomePerYear > 0) '+${i.incomePerYear} gold/yr',
      if (i.prestigePerYear > 0) '+${i.prestigePerYear} prestige/yr',
      if (i.happinessPerYear > 0) '+${i.happinessPerYear} happiness/yr',
      for (final en in i.onBuy.entries) '+${en.value} ${en.key == 'prestige' ? 'prestige' : statLabels[en.key]!.toLowerCase()}',
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: _EstateTile(
        item: i,
        count: e.owned(i.id),
        dim: block != null && block != 'Already owned',
        subtitle: '${i.description}\n${perks.join(' · ')}${block != null ? '\n$block' : ''}',
        blocked: block != null,
        action: FilledButton(
          onPressed: block == null ? () => _buy(context, i) : null,
          style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
          child: Text('${i.cost}', style: const TextStyle(fontSize: 14)),
        ),
      ),
    );
  }
}

class _EstateTile extends StatelessWidget {
  final EstateItem item;
  final int count;
  final String subtitle;
  final Widget action;
  final bool dim;
  final bool blocked;
  const _EstateTile({required this.item, required this.count, required this.subtitle, required this.action, this.dim = false, this.blocked = false});

  @override
  Widget build(BuildContext context) => _Card(
        dim: dim,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(estateIcon(item.id), size: 28, color: item.property ? Palette.forest : Palette.royal)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(count > 1 ? '${item.name} ×$count' : item.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              Text(subtitle, style: TextStyle(fontSize: 14, color: blocked ? Palette.crimson : Palette.inkSoft, height: 1.25)),
            ]),
          ),
          const SizedBox(width: 8),
          action,
        ]),
      );
}

// ------------------------------------------------------------------ Realm

class RealmTab extends StatelessWidget {
  final GameStore store;
  final VoidCallback onGoActivities;
  final void Function(ActivityView) onDecree;
  const RealmTab({super.key, required this.store, required this.onGoActivities, required this.onDecree});

  @override
  Widget build(BuildContext context) {
    final s = store.state!;
    final e = store.engine!;
    final p = s.current;
    final w = s.world;
    final next = e.nextRankActivity();
    final status = <(IconData, String, Color)>[
      if (w.war > 0) (Icons.local_fire_department, 'At war with ${w.enemyKingdom}', Palette.crimson) else (Icons.spa, 'At peace', Palette.forest),
      if (w.plague > 0) (Icons.coronavirus, 'Plague is spreading', const Color(0xFF4A5A2A)),
      if (w.famine > 0) (Icons.grass, 'Famine grips the land', Palette.gold),
    ];
    final king = p.rank == Tuning.rankKing;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
      children: [
        if (king) ..._reign(context, e, s),
        _Section('The kingdom of ${w.kingdom}'),
        _Card(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.account_balance, color: Palette.gold),
              const SizedBox(width: 8),
              Expanded(child: Text('Ruled by ${w.monarch}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: 8),
            for (final st in status)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Row(children: [
                  Icon(st.$1, size: 18, color: st.$3),
                  const SizedBox(width: 8),
                  Text(st.$2, style: TextStyle(fontSize: 15, color: st.$3, fontWeight: FontWeight.w600)),
                ]),
              ),
          ]),
        ),
        const _Section('Your rivals'),
        _Card(
          child: Row(children: [
            const Icon(Icons.gpp_maybe, color: Palette.crimson, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                p.flags.contains('rival_feud')
                    ? '${s.rivalHouse} is in open feud with your house. Expect raids, insults and worse.'
                    : '${s.rivalHouse} watches your house with jealous eyes.',
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ]),
        ),
        const _Section('Path to the throne'),
        _Card(
          child: Column(children: [
            for (var r = Tuning.rankKing; r >= 0; r--)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Icon(
                    r < p.rank ? Icons.check_circle : (r == p.rank ? Icons.radio_button_checked : Icons.radio_button_unchecked),
                    size: 20,
                    color: r <= p.rank ? Palette.gold : Palette.border,
                  ),
                  const SizedBox(width: 10),
                  Text(Tuning.ranks[r],
                      style: TextStyle(
                        fontSize: 16,
                        fontFamily: r == p.rank ? displayFont : bodyFont,
                        fontWeight: r == p.rank ? FontWeight.w800 : FontWeight.w400,
                        color: r > p.rank ? Palette.inkSoft : Palette.ink,
                      )),
                  if (r == p.rank) ...[
                    const SizedBox(width: 8),
                    const Text('you are here', style: TextStyle(fontSize: 13, color: Palette.crimson, fontStyle: FontStyle.italic)),
                  ],
                ]),
              ),
          ]),
        ),
        if (next != null) ...[
          const SizedBox(height: 8),
          _NextStep(store: store, def: next, onGo: onGoActivities),
          if (p.rank == Tuning.rankKing - 1)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: _Card(
                child: Row(children: [
                  Icon(Icons.workspace_premium, color: Palette.gold, size: 30),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'A crowned monarch wields royal powers: taxes, war and peace, justice, great works, and the fate of rival houses.',
                      style: TextStyle(fontSize: 15, fontStyle: FontStyle.italic),
                    ),
                  ),
                ]),
              ),
            ),
        ] else
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: _Card(child: Text('You wear the crown. Now keep it.', style: TextStyle(fontSize: 16, fontStyle: FontStyle.italic))),
          ),
        const _Section('Your dynasty'),
        _Card(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            settings: const RouteSettings(name: 'hall_of_ancestors'),
            builder: (_) => HallScreen(store: store),
          )),
          child: Row(children: [
            Shield(s.heraldry, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('House ${s.house}', style: const TextStyle(fontFamily: displayFont, fontSize: 16, fontWeight: FontWeight.w700)),
                Text('Generation ${s.generation} · ${s.ancestors.length} ancestors · ${s.prestige} prestige',
                    style: const TextStyle(fontSize: 14, color: Palette.inkSoft)),
                const Text('Open the Hall of Ancestors', style: TextStyle(fontSize: 14, color: Palette.crimson)),
              ]),
            ),
            const Icon(Icons.chevron_right, color: Palette.border),
          ]),
        ),
        const SizedBox(height: 6),
        _FamilyTreeCard(store: store),
      ],
    );
  }

  /// The monarch's panel: the realm's mood and this year's royal decrees.
  List<Widget> _reign(BuildContext context, Engine e, GameState s) {
    final p = s.current;
    if (!e.rulesInOwnName) {
      return [
        const _Section('Your reign'),
        const _Card(
          child: Row(children: [
            Icon(Icons.child_care, color: Palette.gold, size: 30),
            SizedBox(width: 12),
            Expanded(
              child: Text('A regent rules in your name. At 16 you will take up the royal powers yourself.',
                  style: TextStyle(fontSize: 16, fontStyle: FontStyle.italic)),
            ),
          ]),
        ),
      ];
    }
    final decrees = e.decrees()..sort((a, b) => (a.enabled ? 0 : 1) - (b.enabled ? 0 : 1));
    return [
      _Section('The reign of ${p.title}'),
      _Card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _ReignMeter(icon: Icons.shield, label: "Lords' loyalty", value: s.loyalty, words: const ['Rebellious', 'Restless', 'Loyal', 'Devoted']),
          const SizedBox(height: 8),
          _ReignMeter(icon: Icons.groups, label: "People's love", value: s.love, words: const ['Seething', 'Grumbling', 'Content', 'Adoring']),
          const SizedBox(height: 8),
          if (s.loyalty < Tuning.reignDanger)
            const _Warning('The great lords are plotting against you. Win them back before they march.'),
          if (s.love < Tuning.reignDanger) const _Warning('The villages seethe with unrest. A revolt is coming.'),
          Text(
            'Above ${Tuning.reignGlory}, the lords pay tribute and the people sing your name. Below ${Tuning.reignDanger}, expect rebellion.',
            style: const TextStyle(fontSize: 13, color: Palette.inkSoft, fontStyle: FontStyle.italic),
          ),
        ]),
      ),
      _Section('Royal decrees', trailing: '${e.decreesLeft} of ${e.decreeAllowance} left this year'),
      RewardOffer(
        placement: RewardPlacement.royalFavour,
        available: e.canGetRoyalFavour,
        icon: Icons.approval,
        title: 'Royal favour: one more decree',
        subtitle: 'Watch a short video to issue another decree this year (once a year)',
        onEarned: () async => store.grantRoyalFavour(),
      ),
      for (final d in decrees)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: _ActivityTile(a: d, title: e.titleOf(d.def), note: _decreeCost(d.def), onTap: d.enabled ? () => onDecree(d) : null),
        ),
      const Padding(
        padding: EdgeInsets.fromLTRB(4, 4, 4, 0),
        child: Text('Decrees are separate from your actions. Each can be issued again once its time has passed.',
            style: TextStyle(fontSize: 13, color: Palette.inkSoft, fontStyle: FontStyle.italic)),
      ),
    ];
  }
}

/// What a decree's choices cost, for its tile.
String _decreeCost(EventDef d) {
  final costs = d.choices.map((c) => c.cost).toList()..sort();
  final lo = costs.first, hi = costs.last;
  if (hi == 0) return 'No gold needed';
  if (lo == 0) return 'Some choices cost up to $hi gold';
  return lo == hi ? 'Costs $hi gold' : 'Costs $lo–$hi gold';
}

class _ReignMeter extends StatelessWidget {
  final IconData icon;
  final String label;
  final int value;
  final List<String> words; // <25, <50, <75, 75+
  const _ReignMeter({required this.icon, required this.label, required this.value, required this.words});

  @override
  Widget build(BuildContext context) {
    final color = value >= 50 ? Palette.forest : (value >= Tuning.reignDanger ? Palette.gold : Palette.crimson);
    final word = words[(value ~/ 25).clamp(0, 3)];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
        Text('$word · $value', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: color)),
      ]),
      const SizedBox(height: 4),
      ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: value / 100),
          duration: Duration(milliseconds: reduceMotion(context) ? 0 : 500),
          builder: (_, v, _) => LinearProgressIndicator(
            value: v,
            minHeight: 9,
            backgroundColor: Palette.parchmentDark,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ),
    ]);
  }
}

class _Warning extends StatelessWidget {
  final String text;
  const _Warning(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.warning_amber, size: 18, color: Palette.crimson),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14, color: Palette.crimson, fontWeight: FontWeight.w600))),
        ]),
      );
}

/// Opens the family tree; shown in the People and Realm tabs.
class _FamilyTreeCard extends StatelessWidget {
  final GameStore store;
  const _FamilyTreeCard({required this.store});

  @override
  Widget build(BuildContext context) {
    final s = store.state!;
    final n = s.ancestors.length;
    return _Card(
      onTap: () => openFamilyTree(context, store),
      child: Row(children: [
        const Icon(Icons.account_tree, color: Palette.gold, size: 34),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Family tree', style: TextStyle(fontFamily: displayFont, fontSize: 16, fontWeight: FontWeight.w700)),
            Text(
              n == 0 ? 'Your line begins with you.' : '$n ancestor${n == 1 ? '' : 's'} · honour their memory once a year',
              style: const TextStyle(fontSize: 14, color: Palette.inkSoft),
            ),
          ]),
        ),
        const Icon(Icons.chevron_right, color: Palette.border),
      ]),
    );
  }
}

class _NextStep extends StatelessWidget {
  final GameStore store;
  final EventDef def;
  final VoidCallback onGo;
  const _NextStep({required this.store, required this.def, required this.onGo});

  @override
  Widget build(BuildContext context) {
    final e = store.engine!;
    final s = store.state!;
    final p = s.current;
    final cost = def.choices.map((c) => c.cost).fold(0, (a, b) => a > b ? a : b);
    final reqs = <(String, bool)>[
      if (def.minAge > 0) ('Age ${def.minAge}+', p.age >= def.minAge),
      if (def.maxAge < 200) ('No older than ${def.maxAge}', p.age <= def.maxAge),
      if (cost > 0) ('$cost gold', s.gold >= cost),
      for (final r in def.req.entries)
        (_reqText(r.key, r.value), e.lockReason({r.key: r.value}) == null),
    ];
    return _Card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(activityIcon(def.id), color: Palette.gold),
          const SizedBox(width: 8),
          Expanded(child: Text('Next: ${def.title}', style: const TextStyle(fontFamily: displayFont, fontSize: 16, fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 6),
        for (final r in reqs)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(children: [
              Icon(r.$2 ? Icons.check : Icons.close, size: 18, color: r.$2 ? Palette.forest : Palette.crimson),
              const SizedBox(width: 6),
              Text(r.$1, style: const TextStyle(fontSize: 15)),
            ]),
          ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(onPressed: onGo, icon: const Icon(Icons.arrow_forward, size: 18), label: const Text('Go to Activities')),
        ),
      ]),
    );
  }

  static String _reqText(String key, Object? v) {
    if (key == 'prestige_min') return '$v prestige';
    if (key.endsWith('_min') && statLabels.containsKey(key.substring(0, key.length - 4))) {
      return '${statLabels[key.substring(0, key.length - 4)]} $v+';
    }
    return key.replaceAll('_', ' ');
  }
}

// ------------------------------------------------------------------ Career

const _trackIcons = {
  'farm': Icons.agriculture,
  'craft': Icons.handyman,
  'trade': Icons.storefront,
  'church': Icons.church,
  'letters': Icons.history_edu,
  'arms': Icons.shield,
  'court': Icons.account_balance,
};

const _programIcons = {
  'parish_school': Icons.menu_book,
  'cathedral_school': Icons.auto_stories,
  'university': Icons.school,
  'page_training': Icons.sports_martial_arts,
  'seminary': Icons.church,
};

class CareerTab extends StatelessWidget {
  final GameStore store;
  const CareerTab({super.key, required this.store});

  Future<void> _run(BuildContext context, String title, OutcomeResult Function() action) async {
    final r = action();
    await showOutcomeSheet(context, title: title, result: r);
  }

  @override
  Widget build(BuildContext context) {
    final e = store.engine!;
    final s = store.state!;
    final p = s.current;
    if (p.age < Tuning.actionsMinAge) {
      return const _Empty(
        icon: Icons.child_care,
        title: 'Too young for school or work',
        body: 'From age 6 you can go to school. From 12 to 16 you can start working.',
      );
    }
    final job = p.job == null ? null : jobById[p.job];
    final schooling = p.enrolled == null ? null : programById[p.enrolled];
    final schools = e.schoolOptions().where((o) => o.$1.id != p.enrolled).toList();
    // Entry rungs worth showing: open ones first, then locked ones not beneath you.
    final board = jobs.where((j) => j.level == 1 && j.id != p.job && p.rank <= j.rankMax).toList()
      ..sort((a, b) {
        final ab = e.jobApplyBlock(a) == null ? 0 : 1, bb = e.jobApplyBlock(b) == null ? 0 : 1;
        return ab != bb ? ab - bb : a.salary.compareTo(b.salary);
      });
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
      children: [
        _Section('Occupation', trailing: e.careerActionUsed ? 'career move made this year' : null),
        if (job == null)
          _Card(
            child: Row(children: [
              const Icon(Icons.work_off_outlined, color: Palette.inkSoft, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  p.flags.contains('retired') ? 'Retired. You have earned your rest.' : 'No occupation. Apply for a post on the job board below.',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ]),
          )
        else
          _JobCard(store: store, job: job, onAction: (id, label) => _run(context, label, () => store.careerAction(id))),
        if (p.credentials.isNotEmpty || schooling != null) ...[
          const _Section('Education'),
          _Card(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (schooling != null) ...[
                Row(children: [
                  Icon(_programIcons[schooling.id], color: Palette.royal),
                  const SizedBox(width: 8),
                  Expanded(child: Text(schooling.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
                  TextButton(onPressed: () => _run(context, schooling.name, store.dropOut), child: const Text('Drop out')),
                ]),
                Text('${p.enrollYearsLeft} of ${schooling.years} years left · ${schooling.costPerYear} gold a year',
                    style: const TextStyle(fontSize: 14, color: Palette.inkSoft)),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: 1 - p.enrollYearsLeft / schooling.years,
                    minHeight: 8,
                    backgroundColor: Palette.parchmentDark,
                    valueColor: const AlwaysStoppedAnimation(Palette.royal),
                  ),
                ),
                if (p.credentials.isNotEmpty) const SizedBox(height: 10),
              ],
              if (p.credentials.isNotEmpty)
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final c in p.credentials)
                    Chip(
                      avatar: const Icon(Icons.verified, size: 16, color: Palette.forest),
                      label: Text(credentialNames[c] ?? c),
                      backgroundColor: Palette.forest.withValues(alpha: 0.1),
                      side: const BorderSide(color: Palette.border),
                    ),
                ]),
            ]),
          ),
        ],
        if (schools.isNotEmpty) ...[
          const _Section('Schooling', trailing: 'years of study, lasting skills'),
          for (final (pr, block) in schools)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _OfferTile(
                icon: _programIcons[pr.id] ?? Icons.school,
                iconColor: Palette.royal,
                title: pr.name,
                body: '${pr.description}\n${pr.years} years · ${pr.costPerYear} gold/yr · +${pr.gainPerYear} ${statLabels[pr.stat]!.toLowerCase()}/yr · earns ${credentialNames[pr.credential]}',
                block: block,
                button: 'Enrol',
                onPressed: () => _run(context, pr.name, () => store.enrol(pr.id)),
              ),
            ),
        ],
        const _Section('Job board', trailing: 'one career move a year'),
        for (final j in board)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _OfferTile(
              icon: _trackIcons[j.track] ?? Icons.work,
              iconColor: Palette.forest,
              title: j.title,
              body: '${trackNames[j.track]} · ${j.salary} gold/yr\n${j.description}',
              block: e.jobApplyBlock(j),
              button: 'Apply',
              onPressed: () => _run(context, j.title, () => store.applyForJob(j.id)),
            ),
          ),
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 10, 4, 0),
          child: Text('Higher posts (merchant, abbot, marshal, chancellor…) are earned by promotion. Work hard and seek promotion each year.',
              style: TextStyle(fontSize: 14, color: Palette.inkSoft, fontStyle: FontStyle.italic)),
        ),
      ],
    );
  }
}

class _JobCard extends StatelessWidget {
  final GameStore store;
  final Job job;
  final void Function(String id, String label) onAction;
  const _JobCard({required this.store, required this.job, required this.onAction});

  @override
  Widget build(BuildContext context) {
    final e = store.engine!;
    final p = store.state!.current;
    final next = nextJobInTrack(job);
    final perf = p.jobPerformance;
    final perfColor = perf >= 65 ? Palette.forest : (perf >= 35 ? Palette.gold : Palette.crimson);
    return _Card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(_trackIcons[job.track], color: Palette.forest, size: 30),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(job.title, style: const TextStyle(fontFamily: displayFont, fontSize: 18, fontWeight: FontWeight.w700)),
              Text('${trackNames[job.track]} · ${job.salary} gold/yr${job.prestigePerYear > 0 ? ' · +${job.prestigePerYear} prestige/yr' : ''} · ${p.jobYears} yr${p.jobYears == 1 ? '' : 's'}',
                  style: const TextStyle(fontSize: 14, color: Palette.inkSoft)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          const SizedBox(width: 96, child: Text('Performance', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: perf / 100),
                duration: Duration(milliseconds: reduceMotion(context) ? 0 : 500),
                builder: (_, v, _) => LinearProgressIndicator(
                  value: v,
                  minHeight: 9,
                  backgroundColor: Palette.parchmentDark,
                  valueColor: AlwaysStoppedAnimation(perfColor),
                ),
              ),
            ),
          ),
          SizedBox(width: 34, child: Text('$perf', textAlign: TextAlign.right, style: const TextStyle(fontSize: 14))),
        ]),
        if (next != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Next rung: ${next.title} (${next.salary} gold/yr)',
                style: const TextStyle(fontSize: 13, color: Palette.inkSoft, fontStyle: FontStyle.italic)),
          ),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final a in e.careerActions())
            Tooltip(
              message: a.reason ?? '',
              child: a.id == 'promotion'
                  ? FilledButton(
                      onPressed: a.enabled ? () => onAction(a.id, a.label) : null,
                      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10)),
                      child: Text(a.label, style: const TextStyle(fontSize: 14)),
                    )
                  : OutlinedButton(
                      onPressed: a.enabled ? () => onAction(a.id, a.label) : null,
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                      child: Text(a.label, style: const TextStyle(fontSize: 15)),
                    ),
            ),
        ]),
        if (e.careerActionUsed)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('You have made your career move this year. Age up for another.',
                style: TextStyle(fontSize: 13, color: Palette.inkSoft, fontStyle: FontStyle.italic)),
          ),
      ]),
    );
  }
}

class _OfferTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String body;
  final String? block;
  final String button;
  final VoidCallback onPressed;
  const _OfferTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.body,
    required this.block,
    required this.button,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => _Card(
        dim: block != null,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 28, color: iconColor)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              Text(body, style: const TextStyle(fontSize: 14, color: Palette.inkSoft, height: 1.25)),
              if (block != null) Text(block!, style: const TextStyle(fontSize: 14, color: Palette.crimson, fontStyle: FontStyle.italic)),
            ]),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: block == null ? onPressed : null,
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
            child: Text(button, style: const TextStyle(fontSize: 14)),
          ),
        ]),
      );
}
