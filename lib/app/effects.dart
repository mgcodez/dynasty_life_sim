import '../game/i18n.dart';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'portrait.dart';
import 'theme.dart';

bool reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Full-screen celebration when the player rises in rank. Tap or wait to close.
Future<void> showRankUpCelebration(BuildContext context, {required String title, required String rankName, required PortraitData portrait}) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: tr('Close dialog'),
    barrierColor: const Color(0xCC1A0E05),
    transitionDuration: const Duration(milliseconds: 300),
    transitionBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    pageBuilder: (ctx, _, _) => _Celebration(title: title, rankName: rankName, portrait: portrait),
  );
}

class _Celebration extends StatefulWidget {
  final String title;
  final String rankName;
  final PortraitData portrait;
  const _Celebration({required this.title, required this.rankName, required this.portrait});

  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  late final List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    final rnd = math.Random();
    const colors = [Color(0xFFD9AE3A), Color(0xFFF2D27A), Color(0xFF8E1F1F), Color(0xFF26407A), Color(0xFFFAF3E3)];
    _particles = List.generate(90, (_) {
      final ang = -math.pi / 2 + (rnd.nextDouble() - 0.5) * math.pi * 1.1;
      final speed = 0.45 + rnd.nextDouble() * 0.75;
      return _Particle(
        dx: math.cos(ang) * speed,
        dy: math.sin(ang) * speed,
        color: colors[rnd.nextInt(colors.length)],
        size: 4 + rnd.nextDouble() * 6,
        spin: (rnd.nextDouble() - 0.5) * 18,
      );
    });
    _c.forward();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        Future.delayed(const Duration(milliseconds: 600), () {
          if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
        });
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = reduceMotion(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).maybePop(),
      child: Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            if (!still)
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (_, _) => CustomPaint(painter: _ConfettiPainter(_particles, _c.value)),
                ),
              ),
            Center(
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, child) {
                  final t = still ? 1.0 : Curves.elasticOut.transform((_c.value * 2.2).clamp(0.0, 1.0));
                  return Transform.scale(scale: 0.4 + 0.6 * t, child: Opacity(opacity: (_c.value * 4).clamp(0.0, 1.0), child: child));
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Portrait(widget.portrait, size: 150),
                    const SizedBox(height: 18),
                    Text(tr('YOU HAVE RISEN'),
                        style: TextStyle(fontFamily: displayFont, fontSize: 18, letterSpacing: 4, color: Palette.parchment)),
                    const SizedBox(height: 6),
                    Text(widget.rankName.toUpperCase(),
                        style: const TextStyle(fontFamily: displayFont, fontSize: 44, fontWeight: FontWeight.w900, color: Color(0xFFF2D27A), letterSpacing: 3)),
                    const SizedBox(height: 4),
                    Text(widget.title,
                        style: const TextStyle(fontFamily: bodyFont, fontSize: 20, fontStyle: FontStyle.italic, color: Palette.vellum)),
                    const SizedBox(height: 26),
                    Text(tr('Tap to continue'), style: const TextStyle(fontFamily: bodyFont, fontSize: 14, color: Color(0x99FAF3E3))),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Particle {
  final double dx, dy, size, spin;
  final Color color;
  _Particle({required this.dx, required this.dy, required this.color, required this.size, required this.spin});
}

class _ConfettiPainter extends CustomPainter {
  final List<_Particle> ps;
  final double t;
  _ConfettiPainter(this.ps, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width / 2, size.height * 0.42);
    final scale = size.shortestSide;
    for (final p in ps) {
      final x = origin.dx + p.dx * t * scale;
      final y = origin.dy + p.dy * t * scale + 0.9 * t * t * scale; // gravity
      final paint = Paint()..color = p.color.withValues(alpha: (1 - t).clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.spin * t);
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.55), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}

/// A number that counts up or down to its new value.
class AnimatedCount extends StatelessWidget {
  final int value;
  final String Function(int) format;
  final TextStyle style;
  const AnimatedCount({super.key, required this.value, required this.format, required this.style});

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return Text(format(value), style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.toDouble()),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text(format(v.round()), style: style),
    );
  }
}

/// Squashes its child slightly while pressed, for tactile buttons.
class PressScale extends StatefulWidget {
  final Widget child;
  const PressScale({super.key, required this.child});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => setState(() => _down = true),
        onPointerUp: (_) => setState(() => _down = false),
        onPointerCancel: (_) => setState(() => _down = false),
        child: AnimatedScale(
          scale: _down && !reduceMotion(context) ? 0.94 : 1,
          duration: const Duration(milliseconds: 90),
          child: widget.child,
        ),
      );
}
