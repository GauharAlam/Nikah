import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The arch from the Nikah mark: straight sides and a gently pointed top, like
/// a doorway. Photos and hero panels use it so the app reads as Nikah at a
/// glance.
///
/// [point] is how pointed the top is: 0 is a round arch, 0.3 a soft point.
/// [bottomRadius] rounds the lower corners.
Path archPath(Size size, {double point = 0.22, double bottomRadius = 0}) {
  final double w = size.width;
  final double h = size.height;
  final double r = w / 2 * (1 + point);
  // How far the apex rises above the springing line, clamped for short boxes.
  final double rise = math.min(math.sqrt(r * r - (r - w / 2) * (r - w / 2)), h);
  final double br = math.min(bottomRadius, math.min(w / 2, h - rise));
  return Path()
    ..moveTo(0, h - br)
    ..lineTo(0, rise)
    ..arcToPoint(Offset(w / 2, 0), radius: Radius.circular(r))
    ..arcToPoint(Offset(w, rise), radius: Radius.circular(r))
    ..lineTo(w, h - br)
    ..arcToPoint(Offset(w - br, h), radius: Radius.circular(br))
    ..lineTo(br, h)
    ..arcToPoint(Offset(0, h - br), radius: Radius.circular(br))
    ..close();
}

class ArchClipper extends CustomClipper<Path> {
  const ArchClipper({this.point = 0.22, this.bottomRadius = 0});

  final double point;
  final double bottomRadius;

  @override
  Path getClip(Size size) => archPath(size, point: point, bottomRadius: bottomRadius);

  @override
  bool shouldReclip(ArchClipper old) => old.point != point || old.bottomRadius != bottomRadius;
}

/// Clips [child] to the arch and, when [borderColor] is set, outlines it.
class ArchFrame extends StatelessWidget {
  const ArchFrame({
    super.key,
    required this.child,
    this.point = 0.22,
    this.bottomRadius = 0,
    this.borderColor,
    this.borderWidth = 2,
  });

  final Widget child;
  final double point;
  final double bottomRadius;
  final Color? borderColor;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    final Widget clipped = ClipPath(
      clipper: ArchClipper(point: point, bottomRadius: bottomRadius),
      child: child,
    );
    final Color? color = borderColor;
    if (color == null) return clipped;
    return CustomPaint(
      foregroundPainter: _ArchOutline(point, bottomRadius, color, borderWidth),
      child: clipped,
    );
  }
}

class _ArchOutline extends CustomPainter {
  _ArchOutline(this.point, this.bottomRadius, this.color, this.width);

  final double point;
  final double bottomRadius;
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final double inset = width / 2;
    canvas.translate(inset, inset);
    canvas.drawPath(
      archPath(Size(size.width - width, size.height - width), point: point, bottomRadius: bottomRadius),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_ArchOutline old) =>
      old.point != point || old.bottomRadius != bottomRadius || old.color != color || old.width != width;
}

/// A short gold rule with a small eight-point star in the middle, used under
/// section titles in place of plain dividers.
class StarRule extends StatelessWidget {
  const StarRule({super.key, this.color = const Color(0xFF4FAE1E), this.width = 120});

  final Color color;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: 12,
      child: CustomPaint(painter: _StarRulePainter(color)),
    );
  }
}

class _StarRulePainter extends CustomPainter {
  _StarRulePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint line = Paint()
      ..color = color.withValues(alpha: 0.7)
      ..strokeWidth = 1.2;
    final Offset c = Offset(size.width / 2, size.height / 2);
    const double gap = 11;
    canvas.drawLine(Offset(0, c.dy), Offset(c.dx - gap, c.dy), line);
    canvas.drawLine(Offset(c.dx + gap, c.dy), Offset(size.width, c.dy), line);
    final Paint fill = Paint()..color = color;
    const double r = 5;
    for (final double turn in <double>[0, math.pi / 4]) {
      final Path p = Path();
      for (int k = 0; k < 4; k++) {
        final double a = turn + k * math.pi / 2;
        final Offset q = c + Offset(r * math.cos(a), r * math.sin(a));
        k == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(p..close(), fill);
    }
  }

  @override
  bool shouldRepaint(_StarRulePainter old) => old.color != color;
}
