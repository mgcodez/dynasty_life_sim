import 'package:material_ui/material_ui.dart';

import '../game/i18n.dart';
import '../game/engine.dart';
import '../game/models.dart';
import '../game/tuning.dart';
import 'ads.dart';
import 'analytics.dart';
import 'death_screen.dart';
import 'event_dialog.dart';
import 'heraldry.dart';
import 'effects.dart';
import 'portrait.dart';
import 'review.dart';
import 'tabs.dart';
import 'store.dart';
import 'theme.dart';

class GameScreen extends StatefulWidget {
  final GameStore store;
  const GameScreen({super.key, required this.store});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  bool _busy = false;
  int _tab = 0;
  final _scroll = ScrollController();

  GameStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _afterTurn();
    });
  }

  Future<void> _ageUp() async {
    if (_busy) return;
    setState(() => _busy = true);
    await Ads.maybeShowDuringPlay();
    if (!mounted) return;
    final events = store.ageUp();
    for (final ev in events) {
      if (!mounted || !store.state!.current.alive) break;
      await showEventDialog(context, store, ev);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    _scrollToEnd();
    _afterTurn();
  }

  /// After a year or an action: death, then rank-up celebration, then (maybe)
  /// a rating request. Never celebrate or ask for a rating on a death.
  Future<void> _afterTurn() async {
    if (!store.state!.current.alive) {
      store.takePendingReview();
      store.takePendingRankUp();
      _goToDeath();
      return;
    }
    final rank = store.takePendingRankUp();
    if (rank != null) {
      final p = store.state!.current;
      await showRankUpCelebration(context, title: p.title, rankName: trRank(p.rankTitle, p.sex), portrait: portraitOf(store.state!));
      if (!mounted) return;
      if (rank == Tuning.rankKing) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          duration: const Duration(seconds: 6),
          content: Text(tr('The crown is yours. Royal decrees await in the Realm tab.')),
          action: SnackBarAction(label: tr('REALM'), onPressed: () => _setTab(5)),
        ));
      }
    }
    final reason = store.takePendingReview();
    if (reason != null) ReviewPrompt.maybeAsk(store, reason: reason);
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    });
  }

  void _goToDeath() {
    // A slow fade through black: a life has ended.
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      settings: const RouteSettings(name: 'life_end'),
      transitionDuration: Duration(milliseconds: reduceMotion(context) ? 0 : 1400),
      pageBuilder: (_, _, _) => DeathScreen(store: store),
      transitionsBuilder: (_, a, _, child) => ColoredBox(
        color: Colors.black,
        child: FadeTransition(
          opacity: CurvedAnimation(parent: a, curve: const Interval(0.45, 1, curve: Curves.easeIn)),
          child: child,
        ),
      ),
    ));
  }

  Future<void> _startActivity(ActivityView picked) async {
    if (_busy) return;
    final inst = store.startActivity(picked);
    if (inst == null) return;
    setState(() => _busy = true);
    await showEventDialog(context, store, inst);
    if (!mounted) return;
    setState(() => _busy = false);
    _scrollToEnd();
    _afterTurn();
  }

  Future<void> _issueDecree(ActivityView picked) async {
    if (_busy) return;
    final inst = store.issueDecree(picked);
    if (inst == null) return;
    setState(() => _busy = true);
    await showEventDialog(context, store, inst);
    if (!mounted) return;
    setState(() => _busy = false);
    _afterTurn();
  }

  static const _tabNames = ['life', 'career', 'activities', 'people', 'estate', 'realm'];

  void _setTab(int i) {
    if (i == _tab) return;
    setState(() => _tab = i);
    Analytics.screen('tab_${_tabNames[i]}');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final s = store.state!;
        final p = s.current;
        return Scaffold(
          appBar: AppBar(
            title: Text(tr('House {name}', {'name': s.house})),
            actions: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Text(tr('Gen {gen} · {year} AD', {'gen': s.generation, 'year': s.year}),
                      style: const TextStyle(fontFamily: bodyFont, fontSize: 15, color: Palette.inkSoft)),
                ),
              ),
            ],
          ),
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _Header(state: s),
                Expanded(
                  child: IndexedStack(
                    index: _tab,
                    children: [
                      Column(children: [
                        _StatsGrid(person: p),
                        Expanded(child: _Chronicle(person: p, controller: _scroll)),
                      ]),
                      CareerTab(store: store),
                      ActivitiesTab(store: store, onPick: _startActivity),
                      PeopleTab(store: store, onGoActivities: () => _setTab(2)),
                      EstateTab(store: store),
                      RealmTab(store: store, onGoActivities: () => _setTab(2), onDecree: _issueDecree),
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _AgeBar(
                busy: _busy,
                actionsLeft: s.actionsLeft,
                canAct: p.age >= 6,
                onAge: _ageUp,
                onActions: () => _setTab(2),
              ),
              NavigationBar(
                selectedIndex: _tab,
                onDestinationSelected: _setTab,
                height: 64,
                backgroundColor: Palette.parchmentDark,
                indicatorColor: Palette.gold.withValues(alpha: 0.35),
                // Six tabs on a 360dp phone: only the selected label shows.
                labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
                destinations: [
                  NavigationDestination(icon: const Icon(Icons.auto_stories_outlined), selectedIcon: const Icon(Icons.auto_stories), label: tr('Life')),
                  NavigationDestination(icon: const Icon(Icons.work_outline), selectedIcon: const Icon(Icons.work), label: tr('Career')),
                  NavigationDestination(icon: const Icon(Icons.explore_outlined), selectedIcon: const Icon(Icons.explore), label: tr('Activities')),
                  NavigationDestination(icon: const Icon(Icons.people_outline), selectedIcon: const Icon(Icons.people), label: tr('People')),
                  NavigationDestination(icon: const Icon(Icons.holiday_village_outlined), selectedIcon: const Icon(Icons.holiday_village), label: tr('Estate')),
                  // A monarch's unused decrees show as a badge on the Realm tab.
                  NavigationDestination(
                    icon: Badge(
                      isLabelVisible: store.engine!.decreesLeft > 0,
                      label: Text('${store.engine!.decreesLeft}'),
                      child: const Icon(Icons.fort_outlined),
                    ),
                    selectedIcon: const Icon(Icons.fort),
                    label: tr('Realm'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  final GameState state;
  const _Header({required this.state});

  @override
  Widget build(BuildContext context) {
    final p = state.current;
    final w = state.world;
    final banners = <(String, Color)>[
      if (w.war > 0) (tr('At war with {enemy}', {'enemy': w.enemyKingdom}), Palette.crimson),
      if (w.plague > 0) (tr('Plague'), const Color(0xFF4A5A2A)),
      if (w.famine > 0) (tr('Famine'), Palette.gold),
    ];
    return Container(
      color: Palette.parchmentDark,
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 66,
                height: 66,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Portrait(
                      portraitOf(state),
                      size: 62,
                      quips: quipsFor(
                        age: p.age,
                        rank: p.rank,
                        happiness: p.stats['happiness']!,
                        health: p.stats['health']!,
                        married: p.married,
                        children: p.livingChildren.length,
                      ),
                    ),
                    Positioned(right: -4, bottom: -4, child: IgnorePointer(child: Shield(state.heraldry, size: 24))),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.title,
                        style: const TextStyle(fontFamily: displayFont, fontSize: 19, fontWeight: FontWeight.w700),
                        overflow: TextOverflow.ellipsis),
                    Text(tr('Age {age} · {rank} · {sex}', {'age': p.age, 'rank': trRank(p.rankTitle, p.sex), 'sex': tr(p.sex == 'm' ? 'Male' : 'Female')}),
                        style: const TextStyle(fontSize: 15, color: Palette.inkSoft)),
                    Text(p.rank == Tuning.rankKing ? tr('Sovereign of {kingdom}', {'kingdom': w.kingdom}) : fixRefs(tr('Ruled by {monarch} of {kingdom}', {'monarch': trRef(w.monarch), 'kingdom': w.kingdom})),
                        style: const TextStyle(fontSize: 13, color: Palette.inkSoft, fontStyle: FontStyle.italic),
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _Pill.count(state.gold, tr('gold'), Palette.gold),
                  const SizedBox(height: 4),
                  _Pill.count(state.prestige, tr('prestige'), Palette.royal),
                ],
              ),
            ],
          ),
          if (banners.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(spacing: 6, children: [for (final b in banners) _Pill(b.$1, b.$2)]),
          ],
        ],
      ),
    );
  }
}

String _fmt(int n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n >= 10000) return '${(n / 1000).toStringAsFixed(1)}k';
  return '$n';
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  final int? value;
  final String unit;
  const _Pill(this.text, this.color)
      : value = null,
        unit = '';
  const _Pill.count(int this.value, this.unit, this.color) : text = '';

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Color.lerp(color, Palette.ink, 0.35));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: value == null
          ? Text(text, style: style)
          : AnimatedCount(value: value!, format: (v) => '${_fmt(v)} $unit', style: style),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  final Person person;
  const _StatsGrid({required this.person});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      decoration: const BoxDecoration(
        color: Palette.vellum,
        border: Border(bottom: BorderSide(color: Palette.border)),
      ),
      child: Column(
        children: [
          for (var row = 0; row < 3; row++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  for (var col = 0; col < 2; col++) ...[
                    if (col == 1) const SizedBox(width: 14),
                    Expanded(child: _StatBar(statKeys[row * 2 + col], person.stats[statKeys[row * 2 + col]]!)),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _StatBar extends StatefulWidget {
  final String stat;
  final int value;
  const _StatBar(this.stat, this.value);

  @override
  State<_StatBar> createState() => _StatBarState();
}

/// A stat bar that floats a "+3" / "-5" above itself whenever the value changes.
class _StatBarState extends State<_StatBar> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  int _delta = 0;

  @override
  void didUpdateWidget(_StatBar old) {
    super.didUpdateWidget(old);
    final d = widget.value - old.value;
    if (d != 0 && !reduceMotion(context)) {
      _delta = d;
      _float.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stat = widget.stat;
    final value = widget.value;
    final color = Palette.stat[stat]!;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _bar(stat, value, color),
        Positioned(
          right: 0,
          top: -2,
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _float,
              builder: (_, _) {
                final t = _float.value;
                if (t == 0 || t == 1 || _delta == 0) return const SizedBox.shrink();
                return Transform.translate(
                  offset: Offset(-34, -16 * t),
                  child: Opacity(
                    opacity: (1 - t).clamp(0.0, 1.0),
                    child: Text(
                      _delta > 0 ? '+$_delta' : '$_delta',
                      style: TextStyle(
                        fontFamily: displayFont,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        color: _delta > 0 ? Palette.forest : Palette.crimson,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _bar(String stat, int value, Color color) {
    return Row(
      children: [
        SizedBox(width: 74, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(tr(statLabels[stat]!), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)))),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: value / 100),
              duration: const Duration(milliseconds: 400),
              builder: (_, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 9,
                backgroundColor: Palette.parchmentDark,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ),
        ),
        SizedBox(width: 30, child: Text('$value', textAlign: TextAlign.right, style: const TextStyle(fontSize: 14))),
      ],
    );
  }
}

class _Chronicle extends StatelessWidget {
  final Person person;
  final ScrollController controller;
  const _Chronicle({required this.person, required this.controller});

  @override
  Widget build(BuildContext context) {
    // Group log lines by age, newest first.
    final groups = <int, List<LogEntry>>{};
    for (final e in person.log) {
      groups.putIfAbsent(e.age, () => []).add(e);
    }
    final ages = groups.keys.toList()..sort((a, b) => b.compareTo(a));
    if (ages.isEmpty) return const SizedBox.shrink();
    return ListView.builder(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      itemCount: ages.length,
      itemBuilder: (_, i) {
        final age = ages[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 56,
                child: Text(tr('Age {n}', {'n': age}),
                    style: const TextStyle(fontFamily: displayFont, fontSize: 13, fontWeight: FontWeight.w700, color: Palette.crimson)),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final e in groups[age]!)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(e.text,
                            style: TextStyle(fontSize: 16, fontWeight: e.major ? FontWeight.w700 : FontWeight.w400, height: 1.25)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Age +1 is always one tap away, on every tab.
class _AgeBar extends StatelessWidget {
  final bool busy;
  final int actionsLeft;
  final bool canAct;
  final VoidCallback onAge;
  final VoidCallback onActions;
  const _AgeBar({required this.busy, required this.actionsLeft, required this.canAct, required this.onAge, required this.onActions});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: const BoxDecoration(
        color: Palette.parchmentDark,
        border: Border(top: BorderSide(color: Palette.border, width: 1.5)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: TextButton(
              onPressed: busy || !canAct ? null : onActions,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(canAct ? '$actionsLeft' : '–',
                      style: const TextStyle(fontFamily: displayFont, fontSize: 22, fontWeight: FontWeight.w900, color: Palette.crimson)),
                  Text(tr(canAct ? 'actions left' : 'too young'), maxLines: 1, style: const TextStyle(fontSize: 12, color: Palette.inkSoft)),
                ]),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 54,
              child: PressScale(
                child: FilledButton(
                  onPressed: busy ? null : onAge,
                  child: Text(tr('AGE  +1'), style: const TextStyle(fontSize: 20, letterSpacing: 2)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
