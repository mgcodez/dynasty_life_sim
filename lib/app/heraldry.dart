import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../game/models.dart';

const _tinctures = [
  Color(0xFF9B1C1C), // gules
  Color(0xFF1F3F86), // azure
  Color(0xFF1F6B3A), // vert
  Color(0xFF4B2366), // purpure
  Color(0xFF1B1B1B), // sable
  Color(0xFF7A3B12), // tenné
];
const _metals = [
  Color(0xFFD9AE3A), // or
  Color(0xFFEDEDE6), // argent
  Color(0xFFD9AE3A),
  Color(0xFFEDEDE6),
  Color(0xFFD9AE3A),
  Color(0xFFEDEDE6),
];

/// A coat of arms painted from a [Heraldry] seed.
class Shield extends StatelessWidget {
  final Heraldry arms;
  final double size;
  const Shield(this.arms, {super.key, this.size = 64});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(size, size * 1.15), painter: _ShieldPainter(arms));
}

class _ShieldPainter extends CustomPainter {
  final Heraldry a;
  _ShieldPainter(this.a);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final shape = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h * 0.5)
      ..quadraticBezierTo(w, h * 0.85, w / 2, h)
      ..quadraticBezierTo(0, h * 0.85, 0, h * 0.5)
      ..close();
    final field = _tinctures[a.field % _tinctures.length];
    final metal = _metals[a.charge % _metals.length];
    canvas.save();
    canvas.clipPath(shape);
    canvas.drawRect(Offset.zero & size, Paint()..color = field);
    final m = Paint()..color = metal;
    switch (a.division % 6) {
      case 1:
        canvas.drawRect(Rect.fromLTWH(w / 2, 0, w / 2, h), m);
      case 2:
        canvas.drawRect(Rect.fromLTWH(0, h * 0.45, w, h), m);
      case 3:
        canvas.drawPath(
            Path()
              ..moveTo(0, h * 0.85)
              ..lineTo(w / 2, h * 0.38)
              ..lineTo(w, h * 0.85)
              ..lineTo(w, h * 0.62)
              ..lineTo(w / 2, h * 0.15)
              ..lineTo(0, h * 0.62)
              ..close(),
            m);
      case 4:
        canvas.drawPath(
            Path()
              ..moveTo(0, 0)
              ..lineTo(w * 0.28, 0)
              ..lineTo(w, h * 0.78)
              ..lineTo(w, h)
              ..lineTo(w * 0.72, h)
              ..lineTo(0, h * 0.22)
              ..close(),
            m);
      case 5:
        canvas.drawRect(Rect.fromLTWH(w / 2, 0, w / 2, h * 0.45), m);
        canvas.drawRect(Rect.fromLTWH(0, h * 0.45, w / 2, h), m);
    }
    // Charge: drawn in whichever colour contrasts with the area under it.
    final hasMetalCentre = a.division % 6 == 2 || a.division % 6 == 3;
    final chargePaint = Paint()..color = (a.division % 6 == 0 || !hasMetalCentre) ? metal : field;
    if (a.division % 6 == 0 || a.division % 6 == 2 || a.division % 6 == 3) {
      final d = a.division % 6;
      final c = Offset(w / 2, d == 2 ? h * 0.24 : (d == 3 ? h * 0.7 : h * 0.44));
      final r = d == 0 ? w * 0.26 : (d == 3 ? w * 0.14 : w * 0.17);
      final p = a.division % 6 == 0 ? chargePaint : (Paint()..color = metal);
      if (a.division % 6 == 3) p.color = metal;
      _charge(canvas, c, r, a.symbol, a.division % 6 == 3 ? (Paint()..color = metal) : p, field);
    }
    canvas.restore();
    canvas.drawPath(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.5, w * 0.04)
          ..color = const Color(0xFF3A2A14));
  }

  void _charge(Canvas canvas, Offset c, double r, int symbol, Paint p, Color field) {
    switch (symbol % 12) {
      case 0: // star
        canvas.drawPath(_star(c, r, 5), p);
      case 1: // cross
        canvas.drawRect(Rect.fromCenter(center: c, width: r * 0.5, height: r * 2), p);
        canvas.drawRect(Rect.fromCenter(center: c, width: r * 2, height: r * 0.5), p);
      case 2: // roundel
        canvas.drawCircle(c, r * 0.9, p);
      case 3: // crescent
        canvas.drawCircle(c, r, p);
        canvas.drawCircle(c + Offset(r * 0.35, -r * 0.3), r * 0.8, Paint()..color = field);
      case 4: // lozenge
        canvas.drawPath(
            Path()
              ..moveTo(c.dx, c.dy - r)
              ..lineTo(c.dx + r * 0.7, c.dy)
              ..lineTo(c.dx, c.dy + r)
              ..lineTo(c.dx - r * 0.7, c.dy)
              ..close(),
            p);
      case 5: // tower
        canvas.drawRect(Rect.fromCenter(center: c + Offset(0, r * 0.2), width: r * 1.2, height: r * 1.4), p);
        for (var i = -1; i <= 1; i++) {
          canvas.drawRect(Rect.fromCenter(center: c + Offset(i * r * 0.45, -r * 0.6), width: r * 0.3, height: r * 0.35), p);
        }
      case 6: // sun
        canvas.drawPath(_star(c, r, 12, inner: 0.65), p);
      case 7: // chevronel arrow
        canvas.drawPath(
            Path()
              ..moveTo(c.dx, c.dy - r)
              ..lineTo(c.dx + r, c.dy + r * 0.2)
              ..lineTo(c.dx + r * 0.4, c.dy + r * 0.2)
              ..lineTo(c.dx + r * 0.4, c.dy + r)
              ..lineTo(c.dx - r * 0.4, c.dy + r)
              ..lineTo(c.dx - r * 0.4, c.dy + r * 0.2)
              ..lineTo(c.dx - r, c.dy + r * 0.2)
              ..close(),
            p);
      case 8: // three roundels
        for (final o in [Offset(-r * 0.6, -r * 0.4), Offset(r * 0.6, -r * 0.4), Offset(0, r * 0.6)]) {
          canvas.drawCircle(c + o, r * 0.42, p);
        }
      case 9: // crown
        final path = Path()
          ..moveTo(c.dx - r, c.dy + r * 0.6)
          ..lineTo(c.dx - r, c.dy - r * 0.5)
          ..lineTo(c.dx - r * 0.5, c.dy)
          ..lineTo(c.dx, c.dy - r * 0.8)
          ..lineTo(c.dx + r * 0.5, c.dy)
          ..lineTo(c.dx + r, c.dy - r * 0.5)
          ..lineTo(c.dx + r, c.dy + r * 0.6)
          ..close();
        canvas.drawPath(path, p);
      case 10: // key / sword
        canvas.drawRect(Rect.fromCenter(center: c, width: r * 0.28, height: r * 2.0), p);
        canvas.drawRect(Rect.fromCenter(center: c + Offset(0, r * 0.4), width: r * 1.2, height: r * 0.25), p);
      default: // heart-ish leaf
        canvas.drawPath(_star(c, r, 4, inner: 0.35), p);
    }
  }

  Path _star(Offset c, double r, int points, {double inner = 0.42}) {
    final path = Path();
    for (var i = 0; i < points * 2; i++) {
      final rad = i.isEven ? r : r * inner;
      final ang = -math.pi / 2 + i * math.pi / points;
      final pt = c + Offset(math.cos(ang) * rad, math.sin(ang) * rad);
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    return path..close();
  }

  @override
  bool shouldRepaint(_ShieldPainter old) => old.a.toJson().toString() != a.toJson().toString();
}
