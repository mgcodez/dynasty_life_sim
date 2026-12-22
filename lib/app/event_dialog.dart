import 'package:material_ui/material_ui.dart';

import '../game/i18n.dart';
import '../game/engine.dart';
import 'store.dart';
import 'theme.dart';

/// Shows an event, lets the player choose, then shows what happened.
Future<void> showEventDialog(BuildContext context, GameStore store, EventInstance ev, {String? heading}) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0x99000000),
    transitionDuration: const Duration(milliseconds: 220),
    transitionBuilder: (ctx, a, _, child) => FadeTransition(
      opacity: a,
      child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOut)), child: child),
    ),
    pageBuilder: (ctx, _, _) => _EventDialog(store: store, ev: ev, heading: heading),
  );
}

class _EventDialog extends StatefulWidget {
  final GameStore store;
  final EventInstance ev;
  final String? heading;
  const _EventDialog({required this.store, required this.ev, this.heading});

  @override
  State<_EventDialog> createState() => _EventDialogState();
}

class _EventDialogState extends State<_EventDialog> {
  OutcomeResult? result;

  @override
  void initState() {
    super.initState();
    // Auto activities resolve immediately so the player sees the result.
    if (widget.ev.auto && widget.ev.def.activity) {
      result = widget.store.resolve(widget.ev, 0);
    }
  }

  void _choose(int i) => setState(() => result = widget.store.resolve(widget.ev, i));

  @override
  Widget build(BuildContext context) {
    final ev = widget.ev;
    final p = widget.store.state!.current;
    final heading = widget.heading ?? (ev.def.activity ? Engine.fill(ev.def.title, ev.vars) : tr('Age {n}', {'n': p.age}));
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Material(
          color: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Panel(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      heading,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontFamily: displayFont, fontSize: 17, fontWeight: FontWeight.w700, color: Palette.crimson),
                    ),
                    const _Divider(),
                    if (!(ev.auto && ev.def.activity))
                      Text(ev.text, style: Theme.of(context).textTheme.bodyLarge, textAlign: TextAlign.center),
                    const SizedBox(height: 14),
                    if (result == null) ..._choices(ev) else ..._result(result!),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _choices(EventInstance ev) {
    if (ev.auto) {
      return [FilledButton(onPressed: () => _choose(0), child: Text(tr('Continue')))];
    }
    return [
      for (final c in ev.choices)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: OutlinedButton(
            onPressed: c.enabled ? () => _choose(c.index) : null,
            style: OutlinedButton.styleFrom(backgroundColor: c.enabled ? Palette.parchment : null, alignment: Alignment.centerLeft),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.text, style: TextStyle(color: c.enabled ? Palette.ink : Palette.inkSoft.withValues(alpha: 0.6))),
                if (!c.enabled && c.lockReason != null)
                  Text('🔒 ${c.lockReason}', // already translated by the engine
                      style: const TextStyle(fontSize: 13, color: Palette.crimson, fontStyle: FontStyle.italic)),
                if (c.enabled && ev.def.choices[c.index].cost > 0)
                  Text(tr('Costs {n} gold', {'n': ev.def.choices[c.index].cost}),
                      style: const TextStyle(fontSize: 13, color: Palette.gold, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
    ];
  }

  List<Widget> _result(OutcomeResult r) {
    final died = r.died;
    return [
      if (r.text.isNotEmpty)
        Text(r.text,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge!.copyWith(fontStyle: FontStyle.italic, color: died ? Palette.crimson : Palette.ink)),
      if (r.deltas.isNotEmpty) ...[
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < r.deltas.length; i++)
              // Chips pop in one after another.
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: MediaQuery.maybeDisableAnimationsOf(context) ?? false ? 0 : 320 + 110 * i),
                curve: Curves.easeOutBack,
                builder: (_, v, child) => Opacity(
                  opacity: (v * 1.4).clamp(0.0, 1.0),
                  child: Transform.scale(scale: 0.5 + 0.5 * v, child: child),
                ),
                child: _DeltaChip(r.deltas[i]),
              ),
          ],
        ),
      ],
      if (died) ...[
        const SizedBox(height: 12),
        Text(tr('☠  You have died.'),
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: displayFont, fontSize: 18, color: Palette.crimson, fontWeight: FontWeight.w700)),
      ],
      const SizedBox(height: 16),
      FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Continue'))),
    ];
  }
}

class _DeltaChip extends StatelessWidget {
  final String text;
  const _DeltaChip(this.text);

  @override
  Widget build(BuildContext context) {
    // Chips are already translated; match the translated templates' fixed parts.
    bool ends(String t) => text.endsWith(t.substring(t.indexOf('}') + 1));
    bool starts(String t) => text.startsWith(t.substring(0, t.indexOf('{')));
    final neg = text.startsWith('-') || ends(tr('{name} died')) || ends(tr('{name} is gone'));
    final pos = text.startsWith('+') || starts(tr('Rank: {rank}')) || starts(tr('Married {name}')) || starts(tr('Child: {name}'));
    final color = neg ? Palette.crimson : (pos ? Palette.forest : Palette.inkSoft);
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

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          Expanded(child: Divider(color: Palette.border)),
          Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('❦', style: TextStyle(color: Palette.gold, fontSize: 16))),
          Expanded(child: Divider(color: Palette.border)),
        ]),
      );
}
