import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../game/models.dart';
import 'theme.dart';

/// Appearance and state needed to draw a character. Looks come from a seed
/// derived from the name, so a child looks the same as a toddler, in the
/// family list, and later as the heir you play.
class PortraitData {
  final int seed;
  final String sex; // 'm' | 'f'
  final int age;
  final int rank;
  final int mood; // happiness 0-100
  final int health;
  final bool alive;

  /// Anime/chibi styling: big sparkling eyes and a small mouth (store art).
  final bool chibi;

  const PortraitData({
    required this.seed,
    required this.sex,
    required this.age,
    required this.rank,
    this.mood = 60,
    this.health = 80,
    this.alive = true,
    this.chibi = false,
  });

  static int seedFor(String name) {
    var h = 0x811C9DC5;
    for (final c in name.codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0x7FFFFFFF;
    }
    return h;
  }
}

/// An animated character portrait: blinks, breathes, and reacts when tapped
/// (if [quips] is given) with a speech bubble. Idle motion is skipped when the
/// system "remove animations" accessibility setting is on.
class Portrait extends StatefulWidget {
  final PortraitData data;
  final double size;
  final List<String>? quips;

  const Portrait(this.data, {super.key, this.size = 64, this.quips});

  @override
  State<Portrait> createState() => _PortraitState();
}

class _PortraitState extends State<Portrait> with TickerProviderStateMixin {
  late final AnimationController _idle = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));
  late final AnimationController _react = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  final _link = LayerLink();
  final _bubble = OverlayPortalController();
  Timer? _hide;
  String _quip = '';
  int _quipIndex = 0;
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_reduceMotion) {
      _idle.stop();
    } else if (!_idle.isAnimating) {
      _idle.repeat();
    }
  }

  @override
  void dispose() {
    _hide?.cancel();
    _idle.dispose();
    _react.dispose();
    super.dispose();
  }

  void _tap() {
    final quips = widget.quips;
    if (quips == null || quips.isEmpty) return;
    _quip = quips[_quipIndex++ % quips.length];
    if (!_reduceMotion) _react.forward(from: 0);
    _bubble.show();
    setState(() {});
    _hide?.cancel();
    _hide = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) _bubble.hide();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final face = AnimatedBuilder(
      animation: Listenable.merge([_idle, _react]),
      builder: (_, _) {
        final t = _idle.value;
        // Blink twice per cycle, briefly.
        double blink(double at) {
          final d = (t - at).abs();
          return d < 0.025 ? 1 - d / 0.025 : 0;
        }

        final closed = _reduceMotion ? 0.0 : math.max(blink(0.35), blink(0.92));
        final breathe = _reduceMotion ? 0.0 : math.sin(t * 2 * math.pi) * 0.012;
        final r = _react.value;
        final hop = math.sin(r * math.pi) * 0.08;
        return Transform.translate(
          offset: Offset(0, -hop * s),
          child: Transform.scale(
            scale: 1 + breathe + hop * 0.5,
            child: CustomPaint(
              size: Size(s, s),
              painter: _PortraitPainter(widget.data, blink: closed, reacting: r > 0 && r < 1),
            ),
          ),
        );
      },
    );
    final interactive = widget.quips != null;
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _bubble,
        overlayChildBuilder: (_) => CompositedTransformFollower(
          link: _link,
          targetAnchor: Alignment.bottomLeft,
          offset: const Offset(0, 6),
          child: Align(alignment: Alignment.topLeft, child: _SpeechBubble(text: _quip)),
        ),
        child: Semantics(
          button: interactive,
          label: interactive ? 'Your character. Tap to hear their thoughts.' : null,
          child: GestureDetector(onTap: interactive ? _tap : null, child: face),
        ),
      ),
    );
  }
}

class _SpeechBubble extends StatelessWidget {
  final String text;
  const _SpeechBubble({required this.text});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.6, end: 1),
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutBack,
        builder: (_, v, child) => Transform.scale(scale: v, alignment: Alignment.topLeft, child: child),
        child: Material(
          color: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 240),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Palette.vellum,
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(12),
                bottomLeft: Radius.circular(12),
                bottomRight: Radius.circular(12),
              ),
              border: Border.all(color: Palette.gold, width: 1.5),
              boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 3))],
            ),
            child: Text(text, style: const TextStyle(fontFamily: bodyFont, fontSize: 15, fontStyle: FontStyle.italic, color: Palette.ink)),
          ),
        ),
      );
}

const _skins = [Color(0xFFF6D7C3), Color(0xFFEBC09F), Color(0xFFD9A47E), Color(0xFFB97B55), Color(0xFF8D5A3B), Color(0xFF6A4128)];
const _hairs = [Color(0xFF2A1D14), Color(0xFF4B3020), Color(0xFF7A4A24), Color(0xFFB0662B), Color(0xFFD8B25A), Color(0xFF1A1A1A)];
const _tunics = [
  Color(0xFF7A6248), // serf: undyed wool
  Color(0xFF5B6E3A), // peasant: green
  Color(0xFF3E5C86), // freeman: blue
  Color(0xFF8A8F96), // knight: mail
  Color(0xFF8E1F1F), // lord: crimson
  Color(0xFF5A2D72), // count: purple
  Color(0xFF26407A), // duke: royal blue
  Color(0xFF6B1F5E), // king: royal purple
];

class _PortraitPainter extends CustomPainter {
  final PortraitData d;
  final double blink; // 0 open .. 1 closed
  final bool reacting;

  _PortraitPainter(this.d, {required this.blink, required this.reacting});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    final rnd = math.Random(d.seed);
    final skin = _skins[rnd.nextInt(_skins.length)];
    var hair = _hairs[rnd.nextInt(_hairs.length)];
    final beardGene = rnd.nextDouble() < 0.6;
    final longHairGene = d.sex == 'f' ? rnd.nextDouble() < 0.85 : rnd.nextDouble() < 0.2;
    final age = d.age;
    if (age >= 70) {
      hair = const Color(0xFFE8E6E1);
    } else if (age >= 55) {
      hair = Color.lerp(hair, const Color(0xFFB9B6AE), 0.65)!;
    }
    final paleness = ((60 - d.health) / 120).clamp(0.0, 0.35);
    final skinNow = Color.lerp(skin, const Color(0xFFD8D4C8), paleness)!;

    // Medallion background.
    final bg = Paint()
      ..shader = RadialGradient(colors: [
        Color.lerp(Palette.vellum, _tunics[d.rank], 0.08)!,
        Color.lerp(Palette.parchmentDark, _tunics[d.rank], 0.25)!,
      ]).createShader(Rect.fromCircle(center: c, radius: s / 2));
    canvas.drawCircle(c, s / 2, bg);
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: s / 2 - 1)));

    // Proportions by life stage.
    final baby = age < 4, child = age < 13;
    final headR = s * (baby ? 0.27 : child ? 0.235 : 0.21);
    final headC = Offset(s / 2, s * (baby ? 0.50 : child ? 0.45 : 0.42));
    final shoulderTop = headC.dy + headR * 0.95;

    // Long hair falls behind the shoulders.
    final hairPaint = Paint()..color = hair;
    if (longHairGene && !baby) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(headC.dx - headR * 1.12, headC.dy - headR * 0.6, headC.dx + headR * 1.12, headC.dy + headR * 1.75),
          Radius.circular(headR * 0.7),
        ),
        hairPaint,
      );
    }

    // Body / tunic.
    final tunic = Paint()..color = _tunics[d.rank];
    final body = Path()
      ..moveTo(s * 0.08, s)
      ..quadraticBezierTo(s * 0.12, shoulderTop + s * 0.05, s / 2 - headR * 0.5, shoulderTop)
      ..lineTo(s / 2 + headR * 0.5, shoulderTop)
      ..quadraticBezierTo(s * 0.88, shoulderTop + s * 0.05, s * 0.92, s)
      ..close();
    canvas.drawPath(body, tunic);
    if (d.rank == 3) {
      // Chain mail rings.
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.008
        ..color = const Color(0xFF5E636A);
      for (var y = shoulderTop + s * 0.04; y < s; y += s * 0.045) {
        for (var x = s * 0.1; x < s * 0.9; x += s * 0.045) {
          canvas.drawCircle(Offset(x + ((y / (s * 0.045)).floor().isEven ? 0 : s * 0.022), y), s * 0.015, ring);
        }
      }
    }
    if (d.rank == 7) {
      // Ermine collar.
      final collar = Paint()..color = const Color(0xFFF4F1EA);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(s / 2, shoulderTop + s * 0.05), width: s * 0.62, height: s * 0.09),
          Radius.circular(s * 0.04),
        ),
        collar,
      );
      final dot = Paint()..color = const Color(0xFF1A1A1A);
      for (var i = -2; i <= 2; i++) {
        canvas.drawCircle(Offset(s / 2 + i * s * 0.11, shoulderTop + s * 0.05), s * 0.008, dot);
      }
    }
    // Neckline.
    canvas.drawPath(
      Path()
        ..moveTo(s / 2 - headR * 0.32, shoulderTop - s * 0.01)
        ..lineTo(s / 2, shoulderTop + s * 0.07)
        ..lineTo(s / 2 + headR * 0.32, shoulderTop - s * 0.01)
        ..close(),
      Paint()..color = skinNow,
    );

    // Head.
    final headRect = Rect.fromCenter(center: headC, width: headR * 2, height: headR * (baby ? 2.0 : 2.25));
    canvas.drawOval(headRect, Paint()..color = skinNow);
    // Ears.
    for (final sx in [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(center: headC + Offset(sx * headR * 0.98, headR * 0.1), width: headR * 0.28, height: headR * 0.42),
        Paint()..color = skinNow,
      );
    }

    // Hair on top (or a fuzz for babies).
    if (baby) {
      canvas.drawArc(
        Rect.fromCenter(center: headC - Offset(0, headR * 0.55), width: headR * 0.9, height: headR * 0.7),
        math.pi,
        math.pi,
        false,
        hairPaint,
      );
    } else if (!(age >= 60 && d.sex == 'm' && !longHairGene && rnd.nextBool())) {
      final top = Path()
        ..moveTo(headC.dx - headR * 1.02, headC.dy - headR * 0.05)
        ..quadraticBezierTo(headC.dx - headR * 1.1, headC.dy - headR * 1.35, headC.dx, headC.dy - headR * 1.2)
        ..quadraticBezierTo(headC.dx + headR * 1.1, headC.dy - headR * 1.35, headC.dx + headR * 1.02, headC.dy - headR * 0.05)
        ..quadraticBezierTo(headC.dx + headR * 0.7, headC.dy - headR * 0.75, headC.dx + headR * 0.1, headC.dy - headR * 0.7)
        ..quadraticBezierTo(headC.dx - headR * 0.6, headC.dy - headR * 0.55, headC.dx - headR * 1.02, headC.dy - headR * 0.05)
        ..close();
      canvas.drawPath(top, hairPaint);
    }

    // Beard.
    if (d.sex == 'm' && age >= 20 && beardGene) {
      final beard = Path()
        ..moveTo(headC.dx - headR * 0.88, headC.dy + headR * 0.15)
        ..quadraticBezierTo(headC.dx - headR * 0.7, headC.dy + headR * 1.25, headC.dx, headC.dy + headR * 1.28)
        ..quadraticBezierTo(headC.dx + headR * 0.7, headC.dy + headR * 1.25, headC.dx + headR * 0.88, headC.dy + headR * 0.15)
        ..quadraticBezierTo(headC.dx, headC.dy + headR * 0.75, headC.dx - headR * 0.88, headC.dy + headR * 0.15)
        ..close();
      canvas.drawPath(beard, hairPaint);
    }

    // Eyes (blink squashes them). Chibi eyes are big, tall and sparkly.
    final chibi = d.chibi;
    final eyeY = headC.dy + headR * (baby ? 0.12 : (chibi ? 0.12 : 0.02));
    final eyeDx = headR * (chibi ? 0.42 : 0.38);
    final eyeW = headR * (chibi ? 0.40 : (baby ? 0.32 : 0.26));
    final eyeH = headR * (chibi ? 0.52 : (baby ? 0.34 : 0.26)) * (1 - blink * 0.92);
    final white = Paint()..color = const Color(0xFFFDFBF6);
    final iris = Paint()..color = const Color(0xFF3A2A1A);
    for (final sx in [-1.0, 1.0]) {
      final ec = Offset(headC.dx + sx * eyeDx, eyeY);
      if (chibi) {
        // Anime eye: dark lid line, large coloured iris, two highlights.
        final irisColor = Color.lerp(_hairs[d.seed % _hairs.length], const Color(0xFF3B5BA5), 0.45)!;
        canvas.drawOval(Rect.fromCenter(center: ec, width: eyeW, height: eyeH), white);
        canvas.drawOval(
          Rect.fromCenter(center: ec + Offset(0, eyeH * 0.08), width: eyeW * 0.78, height: eyeH * 0.86),
          Paint()
            ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
              Color.lerp(irisColor, Colors.black, 0.45)!,
              irisColor,
            ]).createShader(Rect.fromCenter(center: ec, width: eyeW, height: eyeH)),
        );
        canvas.drawOval(Rect.fromCenter(center: ec + Offset(0, eyeH * 0.1), width: eyeW * 0.36, height: eyeH * 0.42), iris);
        canvas.drawCircle(ec + Offset(-eyeW * 0.16, -eyeH * 0.14), eyeW * 0.15, white);
        canvas.drawCircle(ec + Offset(eyeW * 0.14, eyeH * 0.2), eyeW * 0.07, white);
        final lid = Paint()
          ..color = const Color(0xFF2B1D0E)
          ..strokeWidth = headR * 0.07
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        canvas.drawArc(Rect.fromCenter(center: ec, width: eyeW * 1.08, height: eyeH * 1.02), math.pi * 1.08, math.pi * 0.84, false, lid);
        if (d.sex == 'f' && !baby) {
          canvas.drawLine(ec + Offset(sx * eyeW * 0.5, -eyeH * 0.22), ec + Offset(sx * eyeW * 0.72, -eyeH * 0.42), lid);
        }
        continue;
      }
      canvas.drawOval(Rect.fromCenter(center: ec, width: eyeW, height: math.max(eyeH, headR * 0.02)), white);
      if (blink < 0.6) {
        canvas.drawCircle(ec + Offset(0, eyeH * 0.05), math.min(eyeW, eyeH) * 0.32, iris);
        canvas.drawCircle(ec + Offset(-eyeW * 0.08, -eyeH * 0.1), math.min(eyeW, eyeH) * 0.1, white);
      }
    }

    // Brows follow mood: worried when unhappy.
    final brow = Paint()
      ..color = Color.lerp(hair, Palette.ink, 0.3)!
      ..strokeWidth = headR * 0.08
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final sad = d.mood < 35;
    for (final sx in [-1.0, 1.0]) {
      final inner = Offset(headC.dx + sx * eyeDx * 0.45, eyeY - headR * (sad ? 0.36 : 0.28));
      final outer = Offset(headC.dx + sx * eyeDx * 1.45, eyeY - headR * (sad ? 0.24 : 0.3));
      canvas.drawLine(inner, outer, brow);
    }

    // Mouth: smile, line or frown, with a wide grin while reacting.
    final mouth = Paint()
      ..color = const Color(0xFF7A3A2E)
      ..strokeWidth = headR * 0.07
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final my = headC.dy + headR * (baby ? 0.55 : (chibi ? 0.62 : 0.5));
    final mw = headR * (reacting ? 0.42 : (chibi ? 0.18 : 0.32));
    final curve = reacting ? 0.22 : (d.mood > 60 ? 0.14 : (d.mood < 35 ? -0.12 : 0.02));
    if (reacting) {
      canvas.drawPath(
        Path()
          ..moveTo(headC.dx - mw, my)
          ..quadraticBezierTo(headC.dx, my + headR * curve * 2, headC.dx + mw, my)
          ..close(),
        Paint()..color = const Color(0xFF7A3A2E),
      );
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(headC.dx - mw, my)
          ..quadraticBezierTo(headC.dx, my + headR * curve * 2, headC.dx + mw, my),
        mouth,
      );
    }

    // Rosy cheeks for children and when delighted.
    if (child || reacting || d.mood > 80 || chibi) {
      final blush = Paint()..color = const Color(0x55E06060);
      for (final sx in [-1.0, 1.0]) {
        canvas.drawOval(
          Rect.fromCenter(center: Offset(headC.dx + sx * headR * 0.58, my - headR * 0.18), width: headR * 0.32, height: headR * 0.18),
          blush,
        );
      }
    }

    // Wrinkles with age.
    if (age >= 50) {
      final line = Paint()
        ..color = Color.lerp(skinNow, Palette.ink, 0.35)!
        ..strokeWidth = headR * 0.035
        ..style = PaintingStyle.stroke;
      for (final sx in [-1.0, 1.0]) {
        canvas.drawLine(
          Offset(headC.dx + sx * eyeDx * 1.55, eyeY - headR * 0.02),
          Offset(headC.dx + sx * eyeDx * 1.85, eyeY + headR * 0.1),
          line,
        );
      }
      if (age >= 65) {
        canvas.drawArc(
          Rect.fromCenter(center: headC - Offset(0, headR * 0.45), width: headR * 0.9, height: headR * 0.3),
          math.pi * 1.15,
          math.pi * 0.7,
          false,
          line,
        );
      }
    }

    // Headwear by rank.
    _headwear(canvas, headC, headR, baby);
    canvas.restore();

    // Gold rim.
    canvas.drawCircle(
      c,
      s / 2 - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, s * 0.035)
        ..color = d.alive ? Palette.gold : const Color(0xFF6E6A62),
    );
  }

  void _headwear(Canvas canvas, Offset hc, double hr, bool baby) {
    if (baby) return;
    final top = hc.dy - hr * 1.08;
    switch (d.rank) {
      case 0: // Serf: rough undyed wool hood with a stitched seam.
        final hood = Paint()..color = const Color(0xFFB09A72);
        final hoodPath = Path()
            ..moveTo(hc.dx - hr * 1.18, hc.dy + hr * 0.4)
            ..quadraticBezierTo(hc.dx - hr * 1.35, top - hr * 0.35, hc.dx, top - hr * 0.25)
            ..quadraticBezierTo(hc.dx + hr * 1.35, top - hr * 0.35, hc.dx + hr * 1.18, hc.dy + hr * 0.4)
            ..lineTo(hc.dx + hr * 0.95, hc.dy + hr * 0.35)
            ..quadraticBezierTo(hc.dx + hr * 1.0, top + hr * 0.15, hc.dx, top + hr * 0.12)
            ..quadraticBezierTo(hc.dx - hr * 1.0, top + hr * 0.15, hc.dx - hr * 0.95, hc.dy + hr * 0.35)
            ..close();
        canvas.drawPath(hoodPath, hood);
        canvas.drawPath(
          hoodPath,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = hr * 0.05
            ..color = const Color(0xFF6E5A3C),
        );
        canvas.drawLine(
          Offset(hc.dx, top - hr * 0.22),
          Offset(hc.dx, top + hr * 0.1),
          Paint()
            ..strokeWidth = hr * 0.04
            ..color = const Color(0xFF6E5A3C),
        );
      case 1: // Peasant: straw hat.
        final straw = Paint()..color = const Color(0xFFD9B864);
        canvas.drawOval(Rect.fromCenter(center: Offset(hc.dx, top + hr * 0.2), width: hr * 2.6, height: hr * 0.45), straw);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(hc.dx, top - hr * 0.05), width: hr * 1.3, height: hr * 0.6), Radius.circular(hr * 0.25)),
          straw,
        );
        canvas.drawRect(
          Rect.fromCenter(center: Offset(hc.dx, top + hr * 0.12), width: hr * 1.32, height: hr * 0.12),
          Paint()..color = const Color(0xFF8E1F1F),
        );
      case 2: // Freeman: soft cap with feather.
        final cap = Paint()..color = const Color(0xFF2F4A6E);
        canvas.drawOval(Rect.fromCenter(center: Offset(hc.dx - hr * 0.15, top + hr * 0.1), width: hr * 2.0, height: hr * 0.75), cap);
        canvas.drawPath(
          Path()
            ..moveTo(hc.dx + hr * 0.5, top)
            ..quadraticBezierTo(hc.dx + hr * 1.4, top - hr * 0.7, hc.dx + hr * 1.1, top - hr * 0.9)
            ..quadraticBezierTo(hc.dx + hr * 0.9, top - hr * 0.4, hc.dx + hr * 0.5, top)
            ..close(),
          Paint()..color = const Color(0xFFB0362B),
        );
      case 3: // Knight: mail coif framing the face.
        final coif = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = hr * 0.32
          ..color = const Color(0xFF9AA0A8);
        canvas.drawArc(Rect.fromCenter(center: hc, width: hr * 2.25, height: hr * 2.5), math.pi * 0.9, math.pi * 1.2, false, coif);
      case 4 || 5: // Lord / Count: circlet.
        final metal = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = hr * 0.12
          ..color = d.rank == 4 ? const Color(0xFFCFCFD6) : const Color(0xFFD9AE3A);
        canvas.drawArc(Rect.fromCenter(center: Offset(hc.dx, top + hr * 0.42), width: hr * 2.0, height: hr * 0.55), math.pi * 1.05, math.pi * 0.9, false, metal);
        canvas.drawCircle(Offset(hc.dx, top + hr * 0.16), hr * 0.1, Paint()..color = const Color(0xFF8E1F1F));
      case 6 || 7: // Duke: coronet. King: tall jewelled crown.
        final gold = Paint()..color = const Color(0xFFD9AE3A);
        final h = d.rank == 7 ? hr * 0.75 : hr * 0.45;
        final base = top + hr * 0.18;
        final crown = Path()..moveTo(hc.dx - hr * 0.85, base);
        const points = 5;
        for (var i = 0; i <= points * 2; i++) {
          final x = hc.dx - hr * 0.85 + (hr * 1.7) * i / (points * 2);
          final y = i.isEven ? base - h : base - h * 0.4;
          crown.lineTo(x, y);
        }
        crown
          ..lineTo(hc.dx + hr * 0.85, base)
          ..close();
        canvas.drawPath(crown, gold);
        canvas.drawRect(Rect.fromLTWH(hc.dx - hr * 0.88, base - hr * 0.12, hr * 1.76, hr * 0.18), gold);
        if (d.rank == 7) {
          for (final (dx, col) in [(-0.5, const Color(0xFF1F6B3A)), (0.0, const Color(0xFF8E1F1F)), (0.5, const Color(0xFF26407A))]) {
            canvas.drawCircle(Offset(hc.dx + hr * dx, base - hr * 0.03), hr * 0.08, Paint()..color = col);
          }
        }
    }
  }

  @override
  bool shouldRepaint(_PortraitPainter old) =>
      old.blink != blink || old.reacting != reacting || old.d.age != d.age || old.d.rank != d.rank ||
      old.d.mood != d.mood || old.d.health != d.health || old.d.seed != d.seed || old.d.alive != d.alive || old.d.chibi != d.chibi;
}

/// Things the character might say when tapped, chosen from their situation.
List<String> quipsFor({required int age, required int rank, required int happiness, required int health, required bool married, required int children}) {
  final out = <String>[];
  if (age < 4) {
    out.addAll(['Goo.', 'Gah! *grabs your finger*', 'Mama? Dada? Goose?']);
  } else if (age < 13) {
    out.addAll(['When I grow up I will be a knight. Or a goose.', 'Is it supper yet?', 'I am not scared of the dark. Much.']);
  } else if (age < 18) {
    out.addAll(['Nobody understands me.', 'One day this whole village will know my name.']);
  } else {
    if (rank == 0) out.addAll(['A year and a day to freedom… if only.', 'My back belongs to the lord. My dreams are mine.']);
    if (rank == 1) out.addAll(['Good soil, honest sweat.', 'Someday these hands will hold more than a plough.']);
    if (rank == 2) out.addAll(['Business is business.', 'A free townsfolk bows to no lord. Well, rarely.']);
    if (rank == 3) out.addAll(['My sword is sworn. My armour is itchy.', 'Fetch my horse!']);
    if (rank >= 4 && rank <= 6) out.addAll(['Pass the wine. The good wine.', 'The crown looks heavy. I should like to try it on.']);
    if (rank == 7) out.addAll(['Uneasy lies the head that wears this crown.', 'Bow. No, lower.']);
    if (!married && age < 45) out.add('Is there anyone out there for me?');
    if (children == 0 && married) out.add('The house needs an heir…');
    if (children >= 3) out.add('So many children. So little quiet.');
  }
  if (happiness > 75) out.add('What a time to be alive!');
  if (happiness < 30) out.add('*sighs heavily*');
  if (health < 35) out.add('*cough* I am fine. *cough*');
  if (age >= 60) out.add('In my day, the winters were colder and the ale was stronger.');
  return out;
}

PortraitData portraitOf(GameState s) {
  final p = s.current;
  return PortraitData(
    seed: PortraitData.seedFor(p.name),
    sex: p.sex,
    age: p.age,
    rank: p.rank,
    mood: p.stats['happiness']!,
    health: p.stats['health']!,
    alive: p.alive,
  );
}

PortraitData portraitOfRelative(Relative r, int rank) => PortraitData(
      seed: PortraitData.seedFor(r.name),
      sex: r.sex,
      age: r.age,
      rank: rank,
      mood: r.stats['happiness']!,
      health: r.stats['health']!,
      alive: r.alive,
    );
