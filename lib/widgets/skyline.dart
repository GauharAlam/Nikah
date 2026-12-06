import 'package:flutter/material.dart';

/// A mosque on the horizon: a great dome between two minarets, with smaller
/// halls and minarets on either side. Painted, so it takes any colour and
/// stays sharp at any size. Its natural height is [aspect] times its width.
class MosqueSkyline extends StatelessWidget {
  const MosqueSkyline({super.key, required this.color, this.windows});

  /// Height for a given width.
  static const double aspect = 0.46;

  final Color color;

  /// Lit arches in the main hall, or none.
  final Color? windows;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1 / aspect,
      child: CustomPaint(painter: _SkylinePainter(color, windows)),
    );
  }
}

class _SkylinePainter extends CustomPainter {
  _SkylinePainter(this.color, this.windows);

  final Color color;
  final Color? windows;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double base = size.height;
    // x across the width, h up from the ground, both in widths.
    Offset p(double x, double h) => Offset(x * w, base - h * w);
    final Path path = Path();

    void block(double x0, double x1, double h) => path.addRect(Rect.fromPoints(p(x0, 0), p(x1, h)));

    void finial(double cx, double h, double size) {
      path.addRect(Rect.fromPoints(p(cx - 0.0025, h), p(cx + 0.0025, h + size)));
      path.addOval(Rect.fromCircle(center: p(cx, h + size + 0.006), radius: 0.006 * w));
    }

    void dome(double cx, double r, double from, double tip) {
      final double rise = tip - from;
      final Path d = Path()
        ..moveTo(p(cx - r, from).dx, p(cx - r, from).dy)
        ..cubicTo(
          p(cx - r * 1.28, from + rise * 0.55).dx, p(cx - r * 1.28, from + rise * 0.55).dy,
          p(cx - r * 0.18, tip - rise * 0.22).dx, p(cx - r * 0.18, tip - rise * 0.22).dy,
          p(cx, tip).dx, p(cx, tip).dy,
        )
        ..cubicTo(
          p(cx + r * 0.18, tip - rise * 0.22).dx, p(cx + r * 0.18, tip - rise * 0.22).dy,
          p(cx + r * 1.28, from + rise * 0.55).dx, p(cx + r * 1.28, from + rise * 0.55).dy,
          p(cx + r, from).dx, p(cx + r, from).dy,
        )
        ..close();
      path.addPath(d, Offset.zero);
      finial(cx, tip, rise * 0.22);
    }

    void minaret(double cx, double half, double h) {
      block(cx - half, cx + half, h);
      block(cx - half * 1.7, cx + half * 1.7, h * 0.64);
      path.addRect(Rect.fromPoints(p(cx - half * 1.7, h * 0.64), p(cx + half * 1.7, h * 0.66)));
      block(cx - half * 1.4, cx + half * 1.4, h * 0.9);
      final Path cap = Path()
        ..moveTo(p(cx - half * 1.2, h).dx, p(cx - half * 1.2, h).dy)
        ..lineTo(p(cx, h + 0.075).dx, p(cx, h + 0.075).dy)
        ..lineTo(p(cx + half * 1.2, h).dx, p(cx + half * 1.2, h).dy)
        ..close();
      path.addPath(cap, Offset.zero);
      finial(cx, h + 0.075, 0.018);
    }

    // The ground and the main hall with its drum and great dome.
    block(0, 1, 0.02);
    block(0.29, 0.71, 0.15);
    block(0.37, 0.63, 0.2);
    dome(0.5, 0.125, 0.2, 0.41);
    // Small domes on the hall's corners.
    dome(0.33, 0.035, 0.15, 0.21);
    dome(0.67, 0.035, 0.15, 0.21);
    // The two tall minarets.
    minaret(0.22, 0.017, 0.33);
    minaret(0.78, 0.017, 0.33);
    // Side halls, and far minarets at the edges.
    block(0.05, 0.19, 0.085);
    dome(0.12, 0.05, 0.085, 0.165);
    block(0.81, 0.95, 0.085);
    dome(0.88, 0.05, 0.085, 0.165);
    minaret(0.015, 0.011, 0.2);
    minaret(0.985, 0.011, 0.2);

    canvas.drawPath(path, Paint()..color = color);

    if (windows != null) {
      final Paint lit = Paint()..color = windows!;
      for (final double cx in <double>[0.4, 0.5, 0.6]) {
        final double half = cx == 0.5 ? 0.024 : 0.018;
        final double top = cx == 0.5 ? 0.11 : 0.085;
        final Path arch = Path()
          ..moveTo(p(cx - half, 0.02).dx, p(cx - half, 0.02).dy)
          ..lineTo(p(cx - half, top - half).dx, p(cx - half, top - half).dy)
          ..quadraticBezierTo(p(cx - half, top).dx, p(cx - half, top).dy, p(cx, top + half * 0.6).dx,
              p(cx, top + half * 0.6).dy)
          ..quadraticBezierTo(p(cx + half, top).dx, p(cx + half, top).dy, p(cx + half, top - half).dx,
              p(cx + half, top - half).dy)
          ..lineTo(p(cx + half, 0.02).dx, p(cx + half, 0.02).dy)
          ..close();
        canvas.drawPath(arch, lit);
      }
    }
  }

  @override
  bool shouldRepaint(_SkylinePainter old) => old.color != color || old.windows != windows;
}
