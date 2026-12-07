// Store-screenshot poster: themed backdrop, headline, a phone mockup showing a
// real app screen, and chibi character stickers with speech bubbles.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:medieval_life_simulator/app/portrait.dart';
import 'package:medieval_life_simulator/app/theme.dart';

/// Logical poster size; rendered at 3x for 1080x1920.
const promoSize = Size(360, 640);

class PromoTheme {
  final Color top;
  final Color bottom;
  final Color accent;
  const PromoTheme(this.top, this.bottom, this.accent);

  static const crimson = PromoTheme(Color(0xFF9E2424), Color(0xFF3A0A0A), Color(0xFFF2D27A));
  static const royal = PromoTheme(Color(0xFF2F4E9A), Color(0xFF0E1838), Color(0xFFF2D27A));
  static const forest = PromoTheme(Color(0xFF2F7048), Color(0xFF0C2416), Color(0xFFF2D27A));
  static const purple = PromoTheme(Color(0xFF6D2D86), Color(0xFF1E0B2A), Color(0xFFF2D27A));
  static const amber = PromoTheme(Color(0xFFB0721C), Color(0xFF3A1F05), Color(0xFFFFF1C4));
  static const night = PromoTheme(Color(0xFF2A2F45), Color(0xFF07080F), Color(0xFFF2D27A));
}

/// A chibi character sticker placed around the phone.
class Sticker {
  final PortraitData who;
  final Offset at; // top-left, logical px
  final double size;
  final String? says;
  final bool bubbleLeft; // bubble extends to the left of the character
  final double tilt; // radians
  const Sticker(this.who, this.at, {this.size = 84, this.says, this.bubbleLeft = false, this.tilt = 0});
}

/// A floating decorative icon (crown, coin, heart, sparkle...).
class Deco {
  final IconData icon;
  final Offset at;
  final double size;
  final Color color;
  final double tilt;
  const Deco(this.icon, this.at, {this.size = 30, this.color = const Color(0xFFF2D27A), this.tilt = 0});
}

class PromoPoster extends StatelessWidget {
  final String headline;
  final String sub;
  final ui.Image screen;
  final PromoTheme theme;
  final List<Sticker> stickers;
  final List<Deco> decos;
  final double phoneTilt;
  final String? badge;

  const PromoPoster({
    super.key,
    required this.headline,
    required this.sub,
    required this.screen,
    required this.theme,
    this.stickers = const [],
    this.decos = const [],
    this.phoneTilt = -0.035,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    const phoneW = 212.0;
    final screenW = phoneW - 14;
    final screenH = screenW * screen.height / screen.width;
    final phoneH = screenH + 14;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox.fromSize(
        size: promoSize,
        child: Stack(clipBehavior: Clip.hardEdge, children: [
          // Backdrop: gradient, light rays, sparkles, castle silhouette.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [theme.top, theme.bottom]),
              ),
            ),
          ),
          Positioned.fill(child: CustomPaint(painter: _BackdropPainter(theme))),
          // Headline.
          Positioned(
            top: 26,
            left: 14,
            right: 14,
            child: Column(children: [
              Text(
                headline,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: displayFont,
                  fontSize: 30,
                  height: 1.05,
                  fontWeight: FontWeight.w900,
                  color: theme.accent,
                  letterSpacing: 0.5,
                  shadows: const [Shadow(color: Color(0x99000000), blurRadius: 8, offset: Offset(0, 3))],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                sub,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: bodyFont,
                  fontSize: 16.5,
                  fontStyle: FontStyle.italic,
                  color: Color(0xFFFAF3E3),
                  shadows: [Shadow(color: Color(0x99000000), blurRadius: 6, offset: Offset(0, 2))],
                ),
              ),
            ]),
          ),
          // Glow behind the phone.
          Positioned(
            top: 150,
            left: (promoSize.width - 320) / 2,
            child: Container(
              width: 320,
              height: 420,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [theme.accent.withValues(alpha: 0.35), theme.accent.withValues(alpha: 0)]),
              ),
            ),
          ),
          // Phone mockup.
          Positioned(
            top: 152,
            left: (promoSize.width - phoneW) / 2,
            child: Transform.rotate(
              angle: phoneTilt,
              child: _Phone(screen: screen, width: phoneW, height: phoneH),
            ),
          ),
          if (badge != null)
            Positioned(
              top: 140,
              right: 10,
              child: Transform.rotate(angle: 0.18, child: _Badge(text: badge!, color: theme.accent)),
            ),
          for (final d in decos)
            Positioned(
              left: d.at.dx,
              top: d.at.dy,
              child: Transform.rotate(
                angle: d.tilt,
                child: Icon(d.icon, size: d.size, color: d.color, shadows: const [Shadow(color: Color(0xAA000000), blurRadius: 6, offset: Offset(0, 2))]),
              ),
            ),
          for (final s in stickers)
            // bubbleLeft stickers are anchored by their right edge (at.dx = right margin).
            s.bubbleLeft
                ? Positioned(right: s.at.dx, top: s.at.dy, child: _StickerView(s))
                : Positioned(left: s.at.dx, top: s.at.dy, child: _StickerView(s)),
        ]),
      ),
    );
  }
}

class _Phone extends StatelessWidget {
  final ui.Image screen;
  final double width;
  final double height;
  const _Phone({required this.screen, required this.width, required this.height});

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: const Color(0xFF15161A),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: const Color(0xFF5B5E66), width: 1.6),
          boxShadow: const [
            BoxShadow(color: Color(0xAA000000), blurRadius: 26, offset: Offset(0, 14)),
            BoxShadow(color: Color(0x33FFFFFF), blurRadius: 1, offset: Offset(-1, -1)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(23),
          child: Stack(children: [
            Positioned.fill(child: RawImage(image: screen, fit: BoxFit.cover, filterQuality: FilterQuality.high)),
            // Punch-hole camera.
            Positioned(
              top: 6,
              left: 0,
              right: 0,
              child: Center(
                child: Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFF0A0A0C), shape: BoxShape.circle)),
              ),
            ),
            // Glass sheen.
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Colors.white.withValues(alpha: 0.10), Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: 0)],
                      stops: const [0, 0.35, 1],
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      );
}

class _StickerView extends StatelessWidget {
  final Sticker s;
  const _StickerView(this.s);

  @override
  Widget build(BuildContext context) {
    final face = Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 10, offset: Offset(0, 4))],
      ),
      padding: const EdgeInsets.all(3.5),
      child: Portrait(s.who, size: s.size),
    );
    if (s.says == null) return Transform.rotate(angle: s.tilt, child: face);
    final bubble = _Bubble(text: s.says!, tailLeft: !s.bubbleLeft);
    return Transform.rotate(
      angle: s.tilt,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: s.bubbleLeft ? [bubble, const SizedBox(width: 2), face] : [face, const SizedBox(width: 2), bubble],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final String text;
  final bool tailLeft;
  const _Bubble({required this.text, required this.tailLeft});

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(maxWidth: 128),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBF0),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(tailLeft ? 3 : 14),
            topRight: Radius.circular(tailLeft ? 14 : 3),
            bottomLeft: const Radius.circular(14),
            bottomRight: const Radius.circular(14),
          ),
          border: Border.all(color: const Color(0xFF3A2A14), width: 1.6),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 3))],
        ),
        child: Text(
          text,
          style: const TextStyle(fontFamily: bodyFont, fontSize: 13.5, fontWeight: FontWeight.w700, color: Color(0xFF2B1D0E), height: 1.15),
        ),
      );
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;
  const _Badge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        width: 74,
        height: 74,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF8E1F1F),
          border: Border.all(color: color, width: 3),
          boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 8, offset: Offset(0, 3))],
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: displayFont, fontSize: 12.5, fontWeight: FontWeight.w900, color: color, height: 1.05),
        ),
      );
}

class _BackdropPainter extends CustomPainter {
  final PromoTheme theme;
  _BackdropPainter(this.theme);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.55);
    // Light rays fanning from behind the phone.
    final ray = Paint()..color = Colors.white.withValues(alpha: 0.05);
    const rays = 18;
    for (var i = 0; i < rays; i += 2) {
      final a0 = i * 2 * math.pi / rays, a1 = (i + 1) * 2 * math.pi / rays;
      final r = size.longestSide;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..lineTo(c.dx + math.cos(a0) * r, c.dy + math.sin(a0) * r)
          ..lineTo(c.dx + math.cos(a1) * r, c.dy + math.sin(a1) * r)
          ..close(),
        ray,
      );
    }
    // Sparkles.
    final rnd = math.Random(theme.top.toARGB32());
    final star = Paint()..color = Colors.white.withValues(alpha: 0.55);
    for (var i = 0; i < 26; i++) {
      final p = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height * 0.75);
      final s = 0.6 + rnd.nextDouble() * 1.6;
      canvas.drawCircle(p, s, star);
    }
    // Castle silhouette along the bottom.
    final base = size.height * 0.86;
    final castle = Paint()..color = Colors.black.withValues(alpha: 0.35);
    final path = Path()..moveTo(0, size.height);
    path.lineTo(0, base + 20);
    void tower(double x, double w, double h) {
      path.lineTo(x, base + 20);
      path.lineTo(x, base - h);
      const merlon = 6.0;
      for (var mx = x; mx < x + w - 0.1; mx += merlon * 2) {
        path.lineTo(mx, base - h - merlon);
        path.lineTo(mx + merlon, base - h - merlon);
        path.lineTo(mx + merlon, base - h);
        path.lineTo(math.min(mx + merlon * 2, x + w), base - h);
      }
      path.lineTo(x + w, base - h);
      path.lineTo(x + w, base + 20);
    }

    tower(10, 30, 40);
    tower(60, 22, 70);
    path.lineTo(82, base + 8);
    tower(120, 36, 30);
    tower(205, 36, 30);
    path.lineTo(270, base + 8);
    tower(278, 22, 70);
    tower(320, 30, 40);
    path.lineTo(size.width, base + 20);
    path.lineTo(size.width, size.height);
    path.close();
    canvas.drawPath(path, castle);
    // Pennants on the tall towers.
    final flag = Paint()..color = theme.accent.withValues(alpha: 0.55);
    for (final x in [71.0, 289.0]) {
      canvas.drawLine(Offset(x, base - 76), Offset(x, base - 96), Paint()..color = Colors.black.withValues(alpha: 0.4)..strokeWidth = 1.4);
      canvas.drawPath(
        Path()
          ..moveTo(x, base - 96)
          ..lineTo(x + 14, base - 91)
          ..lineTo(x, base - 86)
          ..close(),
        flag,
      );
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.theme != theme;
}
