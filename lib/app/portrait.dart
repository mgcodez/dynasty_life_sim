import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../game/i18n.dart';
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
          label: interactive ? tr('Your character. Tap to hear their thoughts.') : null,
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
    if (d.chibi) {
      _paintChibi(canvas, size);
    } else {
      _Face(d, blink: blink, reacting: reacting).paint(canvas, size);
    }
  }

  /// The original big-headed style, kept only for chibi store art.
  void _paintChibi(Canvas canvas, Size size) {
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

const _eyeColors = [
  Color(0xFF5A3A1E), // brown
  Color(0xFF3B2614), // dark brown
  Color(0xFF7A5C2E), // hazel
  Color(0xFF4A72A0), // blue
  Color(0xFF557A48), // green
  Color(0xFF707C88), // grey
];

double _mix(double a, double b, double t) => a + (b - a) * t;
Color _dark(Color c, double t) => Color.lerp(c, const Color(0xFF24140A), t)!;
Color _bright(Color c, double t) => Color.lerp(c, const Color(0xFFFFF7EC), t)!;
Paint _fill(Color c) => Paint()..color = c;
Paint _line(Color c, double width) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..color = c;

/// The everyday portrait. Proportions follow age: a grown adult has a smaller
/// head on a neck and broad shoulders, a longer face with a jaw and chin, a
/// nose, almond eyes and adult hair and beards; children keep a child's rounder
/// face and larger eyes.
class _Face {
  final PortraitData d;
  final double blink;
  final bool reacting;
  _Face(this.d, {required this.blink, required this.reacting});

  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    final rnd = math.Random(d.seed);
    // The first four draws match the original painter, so characters keep
    // their skin, hair and beard from earlier versions.
    final skinIdx = rnd.nextInt(_skins.length);
    final skin = _skins[skinIdx];
    var hair = _hairs[rnd.nextInt(_hairs.length)];
    final beardGene = rnd.nextDouble() < 0.6;
    final male = d.sex == 'm';
    final longHair = male ? rnd.nextDouble() < 0.2 : rnd.nextDouble() < 0.85;
    final baldGene = rnd.nextBool();
    final eyeColor = skinIdx >= 3 ? _eyeColors[rnd.nextInt(3)] : _eyeColors[rnd.nextInt(_eyeColors.length)];
    final hairStyle = rnd.nextInt(3);
    final beardStyle = rnd.nextInt(4);
    final jawGene = rnd.nextDouble();
    final noseGene = rnd.nextDouble();

    final age = d.age;
    if (age >= 70) {
      hair = const Color(0xFFE8E6E1);
    } else if (age >= 55) {
      hair = Color.lerp(hair, const Color(0xFFB9B6AE), 0.65)!;
    } else if (age >= 45) {
      hair = Color.lerp(hair, const Color(0xFFB9B6AE), 0.25)!;
    }
    final paleness = ((60 - d.health) / 120).clamp(0.0, 0.35);
    final skinNow = Color.lerp(skin, const Color(0xFFD8D4C8), paleness)!;

    // Medallion background.
    canvas.drawCircle(
      c,
      s / 2,
      Paint()
        ..shader = RadialGradient(colors: [
          Color.lerp(Palette.vellum, _tunics[d.rank], 0.08)!,
          Color.lerp(Palette.parchmentDark, _tunics[d.rank], 0.25)!,
        ]).createShader(Rect.fromCircle(center: c, radius: s / 2)),
    );
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: s / 2 - 1)));

    // Proportions: g runs from 0 (a small child) to 1 (grown, from about 18).
    final baby = age < 4;
    final g = baby ? 0.0 : ((age - 4) / 14).clamp(0.0, 1.0);
    final cx = s / 2;
    final r = s * (baby ? 0.25 : _mix(0.235, 0.198, g));
    final cy = s * (baby ? 0.50 : _mix(0.45, 0.415, g));
    final topY = cy - r * 1.12;
    final faceW = r * (baby ? 1.0 : _mix(0.98, 0.9, g));
    final jawY = cy + r * (baby ? 0.6 : _mix(0.62, 0.8, g));
    final jawW = r * (baby ? 0.84 : _mix(0.8, male ? 0.72 + jawGene * 0.1 : 0.6 + jawGene * 0.06, g));
    final chinY = cy + r * (baby ? 1.0 : _mix(1.04, 1.27, g));
    final chinW = r * (baby ? 0.5 : _mix(0.42, male ? 0.3 : 0.19, g));
    final neckW = r * (baby ? 0.45 : _mix(0.46, male ? 0.47 : 0.37, g));
    final shoulderY = chinY + r * (baby ? 0.05 : _mix(0.12, 0.4, g));
    final shoulderW = s * (baby ? 0.34 : _mix(0.34, male ? 0.47 : 0.42, g));
    final eyeY = cy + r * (baby ? 0.14 : _mix(0.12, 0.03, g));
    final noseY = cy + r * (baby ? 0.4 : _mix(0.42, 0.56, g));
    final my = cy + r * (baby ? 0.62 : _mix(0.7, 0.83, g));
    final mw = r * (baby ? 0.15 : _mix(0.2, male ? 0.27 : 0.24, g));

    final updo = !male && hairStyle == 2 && age >= 13;
    final braids = !male && hairStyle == 1 && longHair && age >= 6;
    final bald = male && baldGene && !longHair && age >= 55;
    final receding = male && baldGene && !bald && age >= 42;

    // Long hair falls behind the shoulders.
    if (longHair && !baby && !updo) {
      final len = male ? shoulderY + r * 0.35 : shoulderY + r * _mix(0.6, 1.5, g);
      final w = faceW * 1.14;
      canvas.drawPath(
        Path()
          ..moveTo(cx - w, cy - r * 0.2)
          ..quadraticBezierTo(cx - w * 1.12, (cy + len) / 2, cx - w * 0.98, len)
          ..lineTo(cx + w * 0.98, len)
          ..quadraticBezierTo(cx + w * 1.12, (cy + len) / 2, cx + w, cy - r * 0.2)
          ..close(),
        _fill(_dark(hair, 0.15)),
      );
    }

    _body(canvas, s, cx, r, g, shoulderY, shoulderW, neckW, skinNow);

    // Neck, shadowed under the jaw.
    final neckRect = Rect.fromLTRB(cx - neckW, jawY - r * 0.2, cx + neckW, shoulderY + r * 0.12);
    canvas.drawRRect(
      RRect.fromRectAndRadius(neckRect, Radius.circular(neckW * 0.4)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_dark(skinNow, 0.34), _dark(skinNow, 0.08)],
          stops: const [0.5, 1],
        ).createShader(neckRect),
    );
    _neckline(canvas, cx, r, g, shoulderY, neckW, skinNow);

    // Long loose hair or braids fall forward over the shoulders.
    if (!male && longHair && !baby && !updo) {
      if (braids) {
        final tie = _fill(_tunics[d.rank]);
        for (final sx in [-1.0, 1.0]) {
          final x = cx + sx * faceW * 0.98;
          final step = r * 0.2;
          var y = jawY - r * 0.05;
          for (var i = 0; i < 6; i++, y += step) {
            final o = Offset(x + sx * (i.isEven ? 0 : r * 0.04), y);
            canvas.drawOval(Rect.fromCenter(center: o, width: r * 0.24, height: step * 1.25), _fill(hair));
            canvas.drawArc(Rect.fromCenter(center: o, width: r * 0.24, height: step * 1.25), 0.2, math.pi - 0.4, false, _line(_dark(hair, 0.35), r * 0.025));
          }
          canvas.drawCircle(Offset(x, y - step * 0.2), r * 0.07, tie);
        }
      } else {
        for (final sx in [-1.0, 1.0]) {
          canvas.drawPath(
            Path()
              ..moveTo(cx + sx * faceW * 0.82, jawY - r * 0.3)
              ..quadraticBezierTo(cx + sx * faceW * 1.22, jawY, cx + sx * faceW * 1.2, shoulderY + r * _mix(0.2, 0.9, g))
              ..quadraticBezierTo(cx + sx * faceW * 1.02, shoulderY + r * _mix(0.3, 1.05, g), cx + sx * faceW * 0.9, shoulderY + r * _mix(0.1, 0.7, g))
              ..quadraticBezierTo(cx + sx * faceW * 0.95, jawY + r * 0.2, cx + sx * faceW * 0.78, jawY - r * 0.1)
              ..close(),
            _fill(hair),
          );
        }
      }
    }

    // Ears.
    final earY = cy + r * _mix(0.2, 0.2, g);
    for (final sx in [-1.0, 1.0]) {
      final ec = Offset(cx + sx * faceW * 0.97, earY);
      canvas.drawOval(Rect.fromCenter(center: ec, width: r * 0.24, height: r * (baby ? 0.34 : 0.44)), _fill(_dark(skinNow, 0.05)));
      canvas.drawOval(Rect.fromCenter(center: ec + Offset(sx * r * 0.02, 0), width: r * 0.1, height: r * (baby ? 0.18 : 0.24)), _fill(_dark(skinNow, 0.2)));
    }

    // Face: temples, cheekbones, a jaw and a chin.
    final face = Path()
      ..moveTo(cx, topY)
      ..cubicTo(cx + faceW * 0.62, topY, cx + faceW, cy - r * 0.62, cx + faceW, cy)
      ..cubicTo(cx + faceW, cy + r * 0.32, cx + jawW + (faceW - jawW) * 0.35, jawY - r * 0.18, cx + jawW, jawY)
      ..quadraticBezierTo(cx + jawW * 0.78, chinY - r * 0.04, cx + chinW, chinY - r * 0.03)
      ..quadraticBezierTo(cx, chinY + r * 0.06, cx - chinW, chinY - r * 0.03)
      ..quadraticBezierTo(cx - jawW * 0.78, chinY - r * 0.04, cx - jawW, jawY)
      ..cubicTo(cx - jawW - (faceW - jawW) * 0.35, jawY - r * 0.18, cx - faceW, cy + r * 0.32, cx - faceW, cy)
      ..cubicTo(cx - faceW, cy - r * 0.62, cx - faceW * 0.62, topY, cx, topY)
      ..close();
    canvas.drawPath(
      face,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.35),
          radius: 1.0,
          colors: [_bright(skinNow, 0.1), skinNow, _dark(skinNow, 0.14)],
          stops: const [0, 0.6, 1],
        ).createShader(Rect.fromLTRB(cx - faceW, topY, cx + faceW, chinY)),
    );

    // Hair on top.
    final hairPaint = _fill(hair);
    if (baby) {
      canvas.drawArc(
        Rect.fromCenter(center: Offset(cx, topY + r * 0.5), width: r * 0.9, height: r * 0.7),
        math.pi,
        math.pi,
        false,
        hairPaint,
      );
    } else if (bald) {
      for (final sx in [-1.0, 1.0]) {
        canvas.drawOval(Rect.fromCenter(center: Offset(cx + sx * faceW * 0.94, cy - r * 0.12), width: r * 0.32, height: r * 0.62), hairPaint);
      }
    } else {
      if (updo) canvas.drawCircle(Offset(cx, topY - r * 0.18), r * 0.36, _fill(_dark(hair, 0.08)));
      final bowl = male && hairStyle == 1 && !receding;
      final framing = !male && !updo;
      final hairline = cy -
          r *
              (receding
                  ? 0.8
                  : bowl
                      ? 0.36
                      : _mix(0.48, 0.64, g));
      final sideBottom = framing ? jawY - r * 0.05 : cy + r * (bowl ? 0.32 : 0.1);
      final sideIn = framing ? 0.8 : (bowl ? 0.92 : 0.9);
      const outW = 1.08;
      final lift = r * 0.2;
      canvas.drawPath(
        Path()
          ..moveTo(cx - faceW * outW, sideBottom)
          ..cubicTo(cx - faceW * (outW + 0.1), topY - r * 0.05, cx - faceW * 0.6, topY - lift, cx, topY - lift)
          ..cubicTo(cx + faceW * 0.6, topY - lift, cx + faceW * (outW + 0.1), topY - r * 0.05, cx + faceW * outW, sideBottom)
          ..lineTo(cx + faceW * sideIn, sideBottom)
          ..cubicTo(cx + faceW * sideIn, hairline + r * 0.12, cx + faceW * 0.55, hairline, cx, hairline)
          ..cubicTo(cx - faceW * 0.55, hairline, cx - faceW * sideIn, hairline + r * 0.12, cx - faceW * sideIn, sideBottom)
          ..close(),
        hairPaint,
      );
      final strand = _line(_dark(hair, 0.3), r * 0.025);
      if (framing) {
        canvas.drawLine(Offset(cx, topY - lift * 0.8), Offset(cx + r * 0.04, hairline + r * 0.02), strand);
      } else if (!bowl) {
        canvas.drawPath(
          Path()
            ..moveTo(cx - faceW * 0.35, topY - lift * 0.7)
            ..quadraticBezierTo(cx - faceW * 0.4, hairline - r * 0.15, cx - faceW * 0.3, hairline + r * 0.02),
          strand,
        );
      }
    }

    // Beard and moustache.
    final hasBeard = male && age >= 18 && beardGene;
    final young = age < 23;
    final whiskers = _fill(young ? hair.withValues(alpha: 0.55) : hair);
    final moustache = Path()
      ..moveTo(cx - mw * 1.1, my + r * 0.03)
      ..quadraticBezierTo(cx - mw * 0.6, noseY + r * 0.07, cx, noseY + r * 0.12)
      ..quadraticBezierTo(cx + mw * 0.6, noseY + r * 0.07, cx + mw * 1.1, my + r * 0.03)
      ..quadraticBezierTo(cx + mw * 0.5, my - r * 0.06, cx, my - r * 0.04)
      ..quadraticBezierTo(cx - mw * 0.5, my - r * 0.06, cx - mw * 1.1, my + r * 0.03)
      ..close();
    if (hasBeard && beardStyle <= 1) {
      final low = chinY + r * (beardStyle == 0 && !young ? (age >= 50 ? 0.4 : 0.28) : 0.08);
      canvas.drawPath(
        Path()
          ..moveTo(cx - faceW * 0.99, cy + r * 0.04)
          ..cubicTo(cx - faceW * 1.0, jawY + r * 0.1, cx - jawW * 0.85, low, cx, low)
          ..cubicTo(cx + jawW * 0.85, low, cx + faceW * 1.0, jawY + r * 0.1, cx + faceW * 0.99, cy + r * 0.04)
          ..lineTo(cx + faceW * 0.86, cy + r * 0.04)
          ..cubicTo(cx + faceW * 0.8, cy + r * 0.45, cx + r * 0.45, noseY + r * 0.02, cx + r * 0.14, noseY + r * 0.1)
          ..quadraticBezierTo(cx, noseY + r * 0.06, cx - r * 0.14, noseY + r * 0.1)
          ..cubicTo(cx - r * 0.45, noseY + r * 0.02, cx - faceW * 0.8, cy + r * 0.45, cx - faceW * 0.86, cy + r * 0.04)
          ..close(),
        whiskers,
      );
    } else if (hasBeard && beardStyle == 3) {
      // Stubble.
      canvas.drawPath(
        Path()
          ..moveTo(cx - faceW * 0.95, cy + r * 0.2)
          ..cubicTo(cx - faceW * 0.95, jawY + r * 0.1, cx - jawW * 0.8, chinY + r * 0.02, cx, chinY + r * 0.02)
          ..cubicTo(cx + jawW * 0.8, chinY + r * 0.02, cx + faceW * 0.95, jawY + r * 0.1, cx + faceW * 0.95, cy + r * 0.2)
          ..cubicTo(cx + faceW * 0.7, jawY - r * 0.1, cx + mw, my - r * 0.1, cx, my + r * 0.12)
          ..cubicTo(cx - mw, my - r * 0.1, cx - faceW * 0.7, jawY - r * 0.1, cx - faceW * 0.95, cy + r * 0.2)
          ..close(),
        _fill(hair.withValues(alpha: 0.28)),
      );
    }

    // Mouth: lips, with the line curving with mood; a laugh while reacting.
    final lip = male ? _dark(skinNow, 0.22) : Color.lerp(skinNow, const Color(0xFFB04A4A), 0.45)!;
    final mouthInk = _line(const Color(0xFF6A3028), r * (baby ? 0.04 : 0.038));
    if (reacting) {
      final open = Path()
        ..moveTo(cx - mw, my - r * 0.02)
        ..quadraticBezierTo(cx, my - r * 0.06, cx + mw, my - r * 0.02)
        ..quadraticBezierTo(cx, my + r * 0.3, cx - mw, my - r * 0.02)
        ..close();
      canvas.drawPath(open, _fill(const Color(0xFF5A2020)));
      canvas.save();
      canvas.clipPath(open);
      canvas.drawRect(Rect.fromLTRB(cx - mw, my - r * 0.08, cx + mw, my + r * 0.04), _fill(const Color(0xFFF4EEE2)));
      canvas.restore();
    } else {
      final bend = d.mood > 60 ? 0.07 : (d.mood < 35 ? -0.06 : 0.015);
      if (!baby) {
        canvas.drawPath(
          Path()
            ..moveTo(cx - mw * 0.72, my + r * 0.01)
            ..quadraticBezierTo(cx, my + r * 0.15, cx + mw * 0.72, my + r * 0.01)
            ..quadraticBezierTo(cx, my + r * 0.04, cx - mw * 0.72, my + r * 0.01)
            ..close(),
          _fill(male ? lip.withValues(alpha: 0.6) : lip),
        );
        if (!male) {
          canvas.drawPath(
            Path()
              ..moveTo(cx - mw, my - r * bend)
              ..quadraticBezierTo(cx - mw * 0.45, my - r * 0.08, cx, my - r * 0.045)
              ..quadraticBezierTo(cx + mw * 0.45, my - r * 0.08, cx + mw, my - r * bend)
              ..quadraticBezierTo(cx, my + r * bend * 1.2, cx - mw, my - r * bend)
              ..close(),
            _fill(_dark(lip, 0.08)),
          );
        }
      }
      canvas.drawPath(
        Path()
          ..moveTo(cx - mw, my - r * bend)
          ..quadraticBezierTo(cx, my + r * bend * 1.6, cx + mw, my - r * bend),
        mouthInk,
      );
    }
    if (hasBeard && (beardStyle == 0 || beardStyle == 2 || beardStyle == 3)) canvas.drawPath(moustache, whiskers);
    if (hasBeard && beardStyle == 2) {
      canvas.drawPath(
        Path()
          ..moveTo(cx - mw * 0.55, my + r * 0.12)
          ..quadraticBezierTo(cx - mw * 0.65, chinY + r * 0.12, cx, chinY + r * 0.18)
          ..quadraticBezierTo(cx + mw * 0.65, chinY + r * 0.12, cx + mw * 0.55, my + r * 0.12)
          ..quadraticBezierTo(cx, my + r * 0.2, cx - mw * 0.55, my + r * 0.12)
          ..close(),
        whiskers,
      );
    }

    // Nose: a bridge shadow and the base with nostrils.
    final shade = _dark(skinNow, 0.38);
    if (baby) {
      canvas.drawArc(Rect.fromCenter(center: Offset(cx, noseY), width: r * 0.14, height: r * 0.08), 0.3, math.pi - 0.6, false, _line(shade.withValues(alpha: 0.6), r * 0.035));
    } else {
      final nw = r * _mix(0.08, 0.14 + noseGene * 0.04, g);
      if (g > 0.3) {
        canvas.drawPath(
          Path()
            ..moveTo(cx + r * 0.1, eyeY + r * 0.08)
            ..quadraticBezierTo(cx + r * 0.12, noseY - r * 0.2, cx + nw * 0.8, noseY - r * 0.06),
          _line(shade.withValues(alpha: 0.35), r * 0.035),
        );
      }
      canvas.drawOval(Rect.fromCenter(center: Offset(cx, noseY + r * 0.07), width: nw * 1.6, height: r * 0.06), _fill(shade.withValues(alpha: 0.18)));
      canvas.drawPath(
        Path()
          ..moveTo(cx - nw, noseY - r * 0.06)
          ..quadraticBezierTo(cx - nw * 1.05, noseY + r * 0.05, cx - nw * 0.4, noseY + r * 0.02)
          ..quadraticBezierTo(cx, noseY + r * 0.07, cx + nw * 0.4, noseY + r * 0.02)
          ..quadraticBezierTo(cx + nw * 1.05, noseY + r * 0.05, cx + nw, noseY - r * 0.06),
        _line(shade.withValues(alpha: 0.75), r * _mix(0.032, 0.04, g)),
      );
    }

    // Eyes: almond-shaped, with a coloured iris; blinking closes the lids.
    final eyeDx = r * 0.4;
    final eyeW = r * (baby ? 0.36 : _mix(0.4, 0.33, g));
    final eyeH = r * (baby ? 0.3 : _mix(0.28, 0.17, g));
    final lidInk = _line(const Color(0xFF2A1A10), r * (male ? 0.045 : 0.055));
    for (final sx in [-1.0, 1.0]) {
      final ec = Offset(cx + sx * eyeDx, eyeY);
      final h = eyeH * (1 - blink * 0.85);
      final inner = Offset(ec.dx - sx * eyeW / 2, ec.dy + h * 0.05);
      final outer = Offset(ec.dx + sx * eyeW / 2, ec.dy - (male ? 0.0 : eyeH * 0.12));
      if (blink > 0.55) {
        canvas.drawPath(
          Path()
            ..moveTo(inner.dx, inner.dy)
            ..quadraticBezierTo(ec.dx, ec.dy + eyeH * 0.35, outer.dx, outer.dy),
          lidInk,
        );
        continue;
      }
      final eye = Path()
        ..moveTo(inner.dx, inner.dy)
        ..quadraticBezierTo(ec.dx, ec.dy - h * 1.25, outer.dx, outer.dy)
        ..quadraticBezierTo(ec.dx, ec.dy + h * 0.95, inner.dx, inner.dy)
        ..close();
      canvas.drawPath(eye, _fill(const Color(0xFFF6F0E6)));
      canvas.save();
      canvas.clipPath(eye);
      final ir = eyeW * (baby ? 0.34 : _mix(0.31, 0.26, g));
      final ic = ec + Offset(0, -h * 0.05);
      canvas.drawCircle(ic, ir, _fill(eyeColor));
      canvas.drawCircle(ic, ir, _line(_dark(eyeColor, 0.4), ir * 0.18));
      canvas.drawCircle(ic, ir * 0.46, _fill(const Color(0xFF140C06)));
      canvas.drawCircle(ic + Offset(-ir * 0.35, -ir * 0.35), ir * 0.26, _fill(const Color(0xDDFFFFFF)));
      canvas.drawRect(Rect.fromLTRB(ec.dx - eyeW, ec.dy - h * 2, ec.dx + eyeW, ec.dy - h * 0.5), _fill(const Color(0x30000000)));
      canvas.restore();
      canvas.drawPath(
        Path()
          ..moveTo(inner.dx, inner.dy)
          ..quadraticBezierTo(ec.dx, ec.dy - h * 1.25, outer.dx, outer.dy),
        lidInk,
      );
      if (g > 0.5) {
        // Lid crease.
        canvas.drawPath(
          Path()
            ..moveTo(inner.dx + sx * eyeW * 0.12, inner.dy - eyeH * 0.6)
            ..quadraticBezierTo(ec.dx, ec.dy - eyeH * 1.75, outer.dx - sx * eyeW * 0.04, outer.dy - eyeH * 0.5),
          _line(_dark(skinNow, 0.3).withValues(alpha: 0.5), r * 0.022),
        );
        if (!male) canvas.drawLine(outer, outer + Offset(sx * eyeW * 0.16, -eyeH * 0.45), lidInk);
      }
    }

    // Brows follow mood: worried when unhappy.
    final sad = d.mood < 35;
    final browY = eyeY - r * (baby ? 0.3 : _mix(0.32, 0.27, g));
    final brow = _line(
      Color.lerp(hair, Palette.ink, 0.35)!,
      r * (baby ? 0.04 : (male ? _mix(0.06, 0.095, g) : _mix(0.05, 0.058, g))),
    );
    for (final sx in [-1.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(cx + sx * r * 0.17, browY + r * (sad ? -0.06 : 0.02))
          ..quadraticBezierTo(cx + sx * r * 0.42, browY - r * (male ? 0.07 : 0.12), cx + sx * r * 0.66, browY + r * (sad ? 0.07 : 0.03)),
        brow,
      );
    }

    // Rosy cheeks for children and when delighted.
    if (age < 13 || reacting || d.mood > 80) {
      final blush = _fill(Color.fromARGB(age < 13 ? 0x50 : 0x30, 0xE0, 0x60, 0x60));
      for (final sx in [-1.0, 1.0]) {
        canvas.drawOval(Rect.fromCenter(center: Offset(cx + sx * r * 0.56, noseY - r * 0.05), width: r * 0.34, height: r * 0.18), blush);
      }
    }

    // The lines of a lived life.
    if (age >= 38) {
      final crease = _line(_dark(skinNow, 0.32).withValues(alpha: ((age - 30) / 50).clamp(0.25, 0.7)), r * 0.024);
      for (final sx in [-1.0, 1.0]) {
        canvas.drawPath(
          Path()
            ..moveTo(cx + sx * r * 0.2, noseY - r * 0.02)
            ..quadraticBezierTo(cx + sx * mw * 1.35, my - r * 0.14, cx + sx * mw * 1.22, my + r * 0.06),
          crease,
        );
        if (age >= 48) {
          final corner = Offset(cx + sx * (eyeDx + eyeW / 2 + r * 0.05), eyeY);
          canvas.drawLine(corner, corner + Offset(sx * r * 0.12, -r * 0.06), crease);
          canvas.drawLine(corner + Offset(0, r * 0.04), corner + Offset(sx * r * 0.12, r * 0.06), crease);
        }
        if (age >= 62) {
          canvas.drawArc(Rect.fromCenter(center: Offset(cx + sx * eyeDx, eyeY + eyeH * 0.9), width: eyeW * 0.9, height: eyeH * 0.8), 0.3, math.pi - 0.6, false, crease);
        }
      }
      if (age >= 58) {
        for (final dy in [0.55, 0.7]) {
          canvas.drawArc(Rect.fromCenter(center: Offset(cx, cy - r * dy), width: faceW * 0.95, height: r * 0.18), math.pi * 1.15, math.pi * 0.7, false, crease);
        }
      }
    }

    _hat(canvas, cx, cy, r, faceW, topY, chinY, shoulderY, neckW, baby);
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

  /// Shoulders and tunic, dressed for the rank.
  void _body(Canvas canvas, double s, double cx, double r, double g, double shoulderY, double shoulderW, double neckW, Color skin) {
    final tunic = _tunics[d.rank];
    final body = Path()
      ..moveTo(cx - shoulderW, s + 2)
      ..lineTo(cx - shoulderW, shoulderY + r * 0.95)
      ..quadraticBezierTo(cx - shoulderW, shoulderY + r * 0.32, cx - shoulderW * 0.7, shoulderY + r * 0.2)
      ..quadraticBezierTo(cx - neckW * 1.6, shoulderY + r * 0.06, cx - neckW, shoulderY - r * 0.04)
      ..lineTo(cx + neckW, shoulderY - r * 0.04)
      ..quadraticBezierTo(cx + neckW * 1.6, shoulderY + r * 0.06, cx + shoulderW * 0.7, shoulderY + r * 0.2)
      ..quadraticBezierTo(cx + shoulderW, shoulderY + r * 0.32, cx + shoulderW, shoulderY + r * 0.95)
      ..lineTo(cx + shoulderW, s + 2)
      ..close();
    final rect = Rect.fromLTRB(cx - shoulderW, shoulderY, cx + shoulderW, s);
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_bright(tunic, 0.12), _dark(tunic, 0.2)])
            .createShader(rect),
    );
    if (d.rank == 3) {
      // Chain mail rings.
      canvas.save();
      canvas.clipPath(body);
      final ring = _line(const Color(0xFF5E636A), s * 0.007);
      final step = s * 0.04;
      for (var y = shoulderY; y < s; y += step) {
        final odd = ((y - shoulderY) / step).round().isOdd;
        for (var x = cx - shoulderW; x < cx + shoulderW; x += step) {
          canvas.drawCircle(Offset(x + (odd ? step / 2 : 0), y), step * 0.34, ring);
        }
      }
      canvas.restore();
    }
  }

  /// The opening of the tunic at the throat, and rank finery on the chest.
  void _neckline(Canvas canvas, double cx, double r, double g, double shoulderY, double neckW, Color skin) {
    final rank = d.rank;
    const gold = Color(0xFFD9AE3A);
    if (rank != 3 && rank != 7) {
      final depth = shoulderY + r * _mix(0.28, 0.5, g);
      final v = Path()
        ..moveTo(cx - neckW * 0.95, shoulderY - r * 0.04)
        ..lineTo(cx, depth)
        ..lineTo(cx + neckW * 0.95, shoulderY - r * 0.04)
        ..close();
      canvas.drawPath(v, _fill(_dark(skin, 0.1)));
      final trim = rank >= 4 ? gold : _dark(_tunics[rank], 0.35);
      canvas.drawPath(
        Path()
          ..moveTo(cx - neckW * 0.95, shoulderY - r * 0.04)
          ..lineTo(cx, depth)
          ..lineTo(cx + neckW * 0.95, shoulderY - r * 0.04),
        _line(trim, r * (rank >= 4 ? 0.07 : 0.05)),
      );
      if (rank == 4 || rank == 5) {
        final at = Offset(cx, depth);
        canvas.drawCircle(at, r * 0.11, _fill(rank == 4 ? const Color(0xFFCFCFD6) : gold));
        canvas.drawCircle(at, r * 0.055, _fill(rank == 4 ? const Color(0xFF8E1F1F) : const Color(0xFF26407A)));
      }
    }
    if (rank == 6) {
      // Chain of office.
      for (var i = 0; i <= 10; i++) {
        final t = i / 10;
        final x = cx + (t - 0.5) * neckW * 3.4;
        final y = shoulderY + r * 0.12 + math.sin(t * math.pi) * r * 0.55;
        canvas.drawCircle(Offset(x, y), r * 0.06, _fill(gold));
      }
      canvas.drawCircle(Offset(cx, shoulderY + r * 0.8), r * 0.12, _fill(gold));
      canvas.drawCircle(Offset(cx, shoulderY + r * 0.8), r * 0.06, _fill(const Color(0xFF8E1F1F)));
    }
    if (rank == 7) {
      // Ermine mantle collar.
      final collar = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, shoulderY + r * 0.22), width: neckW * 4.6, height: r * 0.4),
        Radius.circular(r * 0.2),
      );
      canvas.drawRRect(collar, _fill(const Color(0xFFF4F1EA)));
      for (var i = -3; i <= 3; i++) {
        canvas.drawOval(
          Rect.fromCenter(center: Offset(cx + i * neckW * 0.62, shoulderY + r * (i.isEven ? 0.17 : 0.28)), width: r * 0.05, height: r * 0.1),
          _fill(const Color(0xFF1A1A1A)),
        );
      }
    }
  }

  /// Headwear by rank, sized to the head.
  void _hat(Canvas canvas, double cx, double cy, double r, double faceW, double topY, double chinY, double shoulderY, double neckW, bool baby) {
    if (baby) return;
    final top = topY - r * 0.14; // top of the hair
    Path cowl(double spread) {
      final outer = Path()
        ..moveTo(cx - neckW * spread, shoulderY + r * 0.5)
        ..quadraticBezierTo(cx - faceW * 1.34, cy + r * 0.25, cx - faceW * 1.22, cy - r * 0.4)
        ..cubicTo(cx - faceW * 1.12, top - r * 0.32, cx + faceW * 1.12, top - r * 0.32, cx + faceW * 1.22, cy - r * 0.4)
        ..quadraticBezierTo(cx + faceW * 1.34, cy + r * 0.25, cx + neckW * spread, shoulderY + r * 0.5)
        ..quadraticBezierTo(cx, shoulderY + r * 0.85, cx - neckW * spread, shoulderY + r * 0.5)
        ..close();
      final opening = Path()..addOval(Rect.fromLTRB(cx - faceW * 0.94, cy - r * 0.78, cx + faceW * 0.94, chinY + r * 0.1));
      return Path.combine(PathOperation.difference, outer, opening);
    }

    switch (d.rank) {
      case 0: // Serf: rough undyed wool hood.
        final hood = cowl(2.6);
        canvas.drawPath(hood, _fill(const Color(0xFFB09A72)));
        canvas.drawPath(hood, _line(const Color(0xFF6E5A3C), r * 0.045));
      case 1: // Peasant: straw hat.
        final straw = _fill(const Color(0xFFD9B864));
        canvas.drawOval(Rect.fromCenter(center: Offset(cx, top + r * 0.32), width: faceW * 2.8, height: r * 0.42), straw);
        canvas.drawOval(Rect.fromCenter(center: Offset(cx, top + r * 0.32), width: faceW * 2.8, height: r * 0.42), _line(const Color(0xFFA88A3C), r * 0.03));
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, top + r * 0.02), width: faceW * 1.4, height: r * 0.62), Radius.circular(r * 0.26)),
          straw,
        );
        canvas.drawRect(Rect.fromCenter(center: Offset(cx, top + r * 0.2), width: faceW * 1.42, height: r * 0.13), _fill(const Color(0xFF8E1F1F)));
      case 2: // Freeman: soft cap with a feather.
        canvas.drawOval(Rect.fromCenter(center: Offset(cx - r * 0.12, top + r * 0.18), width: faceW * 2.2, height: r * 0.74), _fill(const Color(0xFF2F4A6E)));
        canvas.drawPath(
          Path()
            ..moveTo(cx + r * 0.45, top + r * 0.05)
            ..quadraticBezierTo(cx + r * 1.35, top - r * 0.65, cx + r * 1.05, top - r * 0.85)
            ..quadraticBezierTo(cx + r * 0.85, top - r * 0.35, cx + r * 0.45, top + r * 0.05)
            ..close(),
          _fill(const Color(0xFFB0362B)),
        );
      case 3: // Knight: mail coif.
        final coif = cowl(2.9);
        canvas.drawPath(coif, _fill(const Color(0xFF9AA0A8)));
        canvas.save();
        canvas.clipPath(coif);
        final ring = _line(const Color(0xFF6A7078), r * 0.03);
        final step = r * 0.2;
        for (var y = top - r * 0.4; y < shoulderY + r; y += step) {
          final odd = ((y - top) / step).round().isOdd;
          for (var x = cx - faceW * 1.5; x < cx + faceW * 1.5; x += step) {
            canvas.drawCircle(Offset(x + (odd ? step / 2 : 0), y), step * 0.34, ring);
          }
        }
        canvas.restore();
        canvas.drawPath(coif, _line(const Color(0xFF5E636A), r * 0.04));
      case 4 || 5: // Lord / Count: circlet.
        final metal = d.rank == 4 ? const Color(0xFFCFCFD6) : const Color(0xFFD9AE3A);
        canvas.drawArc(
          Rect.fromCenter(center: Offset(cx, top + r * 0.5), width: faceW * 2.08, height: r * 0.55),
          math.pi * 1.04,
          math.pi * 0.92,
          false,
          _line(metal, r * 0.12),
        );
        canvas.drawCircle(Offset(cx, top + r * 0.23), r * 0.1, _fill(const Color(0xFF8E1F1F)));
      case 6 || 7: // Duke: coronet. King: tall jewelled crown.
        final gold = _fill(const Color(0xFFD9AE3A));
        final h = d.rank == 7 ? r * 0.72 : r * 0.42;
        final base = top + r * 0.3;
        final w = faceW * 0.88;
        final crown = Path()..moveTo(cx - w, base);
        const points = 5;
        for (var i = 0; i <= points * 2; i++) {
          final x = cx - w + (w * 2) * i / (points * 2);
          crown.lineTo(x, i.isEven ? base - h : base - h * 0.42);
        }
        crown
          ..lineTo(cx + w, base)
          ..close();
        canvas.drawPath(crown, gold);
        canvas.drawPath(crown, _line(const Color(0xFF9A7418), r * 0.025));
        canvas.drawRect(Rect.fromLTWH(cx - w * 1.03, base - r * 0.13, w * 2.06, r * 0.2), gold);
        if (d.rank == 7) {
          for (final (dx, col) in [(-0.5, const Color(0xFF1F6B3A)), (0.0, const Color(0xFF8E1F1F)), (0.5, const Color(0xFF26407A))]) {
            canvas.drawCircle(Offset(cx + w * dx, base - r * 0.03), r * 0.075, _fill(col));
          }
          for (var i = 0; i <= points * 2; i += 2) {
            canvas.drawCircle(Offset(cx - w + (w * 2) * i / (points * 2), base - h), r * 0.06, _fill(const Color(0xFFF4EEE2)));
          }
        }
    }
  }
}

/// Things the character might say when tapped, chosen from their situation.
List<String> quipsFor({required int age, required int rank, required int happiness, required int health, required bool married, required int children}) {
  final out = <String>[];
  if (age < 4) {
    out.addAll([tr('Goo.'), tr('Gah! *grabs your finger*'), tr('Mama? Dada? Goose?')]);
  } else if (age < 13) {
    out.addAll([tr('When I grow up I will be a knight. Or a goose.'), tr('Is it supper yet?'), tr('I am not scared of the dark. Much.')]);
  } else if (age < 18) {
    out.addAll([tr('Nobody understands me.'), tr('One day this whole village will know my name.')]);
  } else {
    if (rank == 0) out.addAll([tr('A year and a day to freedom… if only.'), tr('My back belongs to the lord. My dreams are mine.')]);
    if (rank == 1) out.addAll([tr('Good soil, honest sweat.'), tr('Someday these hands will hold more than a plough.')]);
    if (rank == 2) out.addAll([tr('Business is business.'), tr('A free townsfolk bows to no lord. Well, rarely.')]);
    if (rank == 3) out.addAll([tr('My sword is sworn. My armour is itchy.'), tr('Fetch my horse!')]);
    if (rank >= 4 && rank <= 6) out.addAll([tr('Pass the wine. The good wine.'), tr('The crown looks heavy. I should like to try it on.')]);
    if (rank == 7) out.addAll([tr('Uneasy lies the head that wears this crown.'), tr('Bow. No, lower.')]);
    if (!married && age < 45) out.add(tr('Is there anyone out there for me?'));
    if (children == 0 && married) out.add(tr('The house needs an heir…'));
    if (children >= 3) out.add(tr('So many children. So little quiet.'));
  }
  if (happiness > 75) out.add(tr('What a time to be alive!'));
  if (happiness < 30) out.add(tr('*sighs heavily*'));
  if (health < 35) out.add(tr('*cough* I am fine. *cough*'));
  if (age >= 60) out.add(tr('In my day, the winters were colder and the ale was stronger.'));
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
