import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_images.dart';

/// A person, always round: their photo, or the first letter of their name when
/// there is none or it is hidden. Icons sit on an [IconTile], so the two are
/// never mixed up.
class PersonCircle extends StatelessWidget {
  const PersonCircle({super.key, required this.name, this.url = '', this.size = 56, this.ring, this.ringWidth = 2});

  final String name;

  /// Empty shows the letter.
  final String url;
  final double size;
  final Color? ring;
  final double ringWidth;

  @override
  Widget build(BuildContext context) {
    final String n = name.trim();
    final Color? line = ring;
    return Container(
      width: size,
      height: size,
      foregroundDecoration:
          line == null ? null : BoxDecoration(shape: BoxShape.circle, border: Border.all(color: line, width: ringWidth)),
      child: ClipOval(
        child: url.trim().isEmpty
            ? Container(
                decoration: const BoxDecoration(gradient: AppTheme.brandWash),
                alignment: Alignment.center,
                child: Text(
                  n.isEmpty ? '?' : n.characters.first.toUpperCase(),
                  style: AppTheme.serif(size * 0.44, color: AppTheme.gold, height: 1),
                ),
              )
            // Faces are in the upper part of a tall photo.
            : AppNetworkImage(url: url, alignment: const Alignment(0, -0.5)),
      ),
    );
  }
}

/// An icon on a square with round corners. Green on dark cards; [dark] is for
/// light pages.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.size = 48, this.dark = false});

  final IconData icon;
  final double size;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: dark ? AppTheme.night : AppTheme.goldAccent,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Icon(icon, size: size * 0.48, color: dark ? AppTheme.goldAccent : AppTheme.night),
    );
  }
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
