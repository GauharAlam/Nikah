/// The ticks under a message this member sent.
library;

import 'dart:ui' show PathMetric, lerpDouble;

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';

/// Where a sent message is.
enum TickState { sending, sent, seen, failed }

/// A clock while it goes out, one tick once it is sent, and two blue ticks
/// once the other person has read it. The second tick is drawn and the colour
/// turns blue as it happens; a message already seen shows so at once.
class ChatTicks extends StatefulWidget {
  const ChatTicks({super.key, required this.state, this.color = const Color(0xC7FFFFFF), this.seenColor = seenBlue});

  final TickState state;
  final Color color;
  final Color seenColor;

  /// Light enough to read on the dark green of the member's own bubble.
  static const Color seenBlue = Color(0xFF7CCBFF);

  /// The same blue for white surfaces.
  static const Color seenBlueOnLight = Color(0xFF1C7ED6);

  static String label(TickState state) => switch (state) {
        TickState.sending => tr('Sending…'),
        TickState.sent => tr('Sent'),
        TickState.seen => tr('Seen'),
        TickState.failed => tr('Not sent'),
      };

  @override
  State<ChatTicks> createState() => _ChatTicksState();
}

class _ChatTicksState extends State<ChatTicks> with TickerProviderStateMixin {
  late final AnimationController _first = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: widget.state == TickState.sent || widget.state == TickState.seen ? 1 : 0,
  );
  late final AnimationController _second = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: widget.state == TickState.seen ? 1 : 0,
  );

  @override
  void didUpdateWidget(ChatTicks old) {
    super.didUpdateWidget(old);
    if (old.state == widget.state) return;
    final bool calm = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final double first = widget.state == TickState.sent || widget.state == TickState.seen ? 1 : 0;
    final double second = widget.state == TickState.seen ? 1 : 0;
    if (calm) {
      _first.value = first;
      _second.value = second;
    } else {
      _first.animateTo(first);
      _second.animateTo(second, curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final IconData? icon = switch (widget.state) {
      TickState.sending => Icons.schedule_rounded,
      TickState.failed => Icons.error_outline_rounded,
      _ => null,
    };
    return Semantics(
      label: ChatTicks.label(widget.state),
      child: ExcludeSemantics(
        child: icon != null
            ? Icon(icon, size: 14, color: widget.color)
            : AnimatedBuilder(
                animation: Listenable.merge(<Listenable>[_first, _second]),
                builder: (_, _) => Transform.scale(
                  // A small beat as it turns blue.
                  scale: 1 + 0.22 * (1 - (2 * _second.value - 1).abs()),
                  child: CustomPaint(
                    size: const Size(18, 12),
                    painter: _TickPainter(
                      first: _first.value,
                      second: _second.value,
                      color: Color.lerp(widget.color, widget.seenColor, _second.value)!,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _TickPainter extends CustomPainter {
  const _TickPainter({required this.first, required this.second, required this.color});

  final double first;
  final double second;
  final Color color;

  static void _part(Canvas canvas, Path path, double t, Paint paint) {
    if (t <= 0) return;
    for (final PathMetric m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * t.clamp(0, 1)), paint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Alone, the tick sits at the right edge; the second pushes it left.
    final double shift = lerpDouble(5, 0, second)!;
    _part(
      canvas,
      Path()
        ..moveTo(1.2 + shift, 6.4)
        ..lineTo(4.6 + shift, 9.8)
        ..lineTo(11.6 + shift, 2.2),
      first,
      paint,
    );
    _part(
      canvas,
      Path()
        ..moveTo(8.2, 8.6)
        ..lineTo(9.6, 9.8)
        ..lineTo(16.8, 2.2),
      second,
      paint,
    );
  }

  @override
  bool shouldRepaint(_TickPainter old) => old.first != first || old.second != second || old.color != color;
}
