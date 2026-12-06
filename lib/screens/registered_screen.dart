import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';

/// Shown once quick start is saved: the account is made, and the full profile
/// is the next step. Confetti falls once; nothing here is required.
class RegisteredScreen extends StatefulWidget {
  const RegisteredScreen({super.key});

  @override
  State<RegisteredScreen> createState() => _RegisteredScreenState();
}

class _RegisteredScreenState extends State<RegisteredScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _play =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.of(context).disableAnimations) {
      _play.value = 1;
    } else {
      _play.forward();
    }
  }

  @override
  void dispose() {
    _play.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 26),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  children: <Widget>[
                    const Spacer(),
                    SizedBox(
                      width: 300,
                      height: 280,
                      child: AnimatedBuilder(
                        animation: _play,
                        builder: (BuildContext context, _) {
                          final double t = _play.value;
                          final double pop = Curves.elasticOut.transform((t / 0.55).clamp(0.0, 1.0));
                          return Stack(
                            alignment: Alignment.center,
                            children: <Widget>[
                              Positioned.fill(child: CustomPaint(painter: _ConfettiPainter(t))),
                              Transform.scale(scale: pop, child: const _Badge()),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      tr('Congratulations!'),
                      key: const Key('registered_title'),
                      textAlign: TextAlign.center,
                      style: AppTheme.serif(32, color: AppTheme.night),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tr('You are all set. Your account is ready.'),
                      textAlign: TextAlign.center,
                      style: AppTheme.ts(15, FontWeight.w500, color: AppTheme.slate500, height: 1.45),
                    ),
                    const SizedBox(height: 34),
                    Text(
                      tr('Create your profile now'),
                      textAlign: TextAlign.center,
                      style: AppTheme.ts(20, FontWeight.w800, color: AppTheme.slate900),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tr('A few quick steps to finish your profile and meet people who truly fit you.'),
                      textAlign: TextAlign.center,
                      style: AppTheme.ts(14.5, FontWeight.w500, color: AppTheme.slate500, height: 1.45),
                    ),
                    const Spacer(),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: FilledButton(
                        key: const Key('registered_create'),
                        style: FilledButton.styleFrom(shape: const StadiumBorder()),
                        onPressed: () => context.go(AppRoutes.startProfile),
                        child: Text(
                          tr('Yes, create now'),
                          style: AppTheme.ts(16, FontWeight.w700, color: AppTheme.gold),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextButton(
                      key: const Key('registered_later'),
                      onPressed: () => context.go(AppRoutes.homeDiscovery),
                      child: Text(tr('Later, let me look around first')),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A gold check in a midnight circle, with a soft halo.
class _Badge extends StatelessWidget {
  const _Badge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 168,
      height: 168,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppTheme.moonlight.withValues(alpha: 0.35),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 128,
        height: 128,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[AppTheme.midnight, AppTheme.night],
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(color: AppTheme.night.withValues(alpha: 0.16), blurRadius: 24, offset: const Offset(0, 8)),
          ],
        ),
        child: const Icon(Icons.check_rounded, size: 64, color: AppTheme.gold),
      ),
    );
  }
}

/// Ribbons and dots that burst out from the badge and drift down as [t] runs 0 to 1.
class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t);

  final double t;

  static const List<Color> _colors = <Color>[
    AppTheme.goldAccent, AppTheme.gold, AppTheme.moonlight, AppTheme.rose, AppTheme.midnight,
  ];

  static final List<(double, double, double, int, bool)> _bits = List<(double, double, double, int, bool)>.generate(
    44,
    (int i) {
      final math.Random r = math.Random(5 + i * 13);
      // angle, distance, spin, colour, ribbon or dot
      return (r.nextDouble() * math.pi * 2, 0.55 + r.nextDouble() * 0.45, r.nextDouble() * 6 - 3, i % _colors.length,
          r.nextDouble() < 0.35);
    },
  );

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final Offset centre = size.center(Offset.zero);
    final double burst = Curves.easeOutCubic.transform(t);
    final double fall = t * t * 26;
    final double fade = t < 0.75 ? 1 : (1 - (t - 0.75) / 0.25) * 0.85 + 0.15;
    for (final (double angle, double reach, double spin, int colour, bool ribbon) in _bits) {
      final Offset at = centre +
          Offset(math.cos(angle) * size.width * 0.5 * reach * burst,
              math.sin(angle) * size.height * 0.5 * reach * burst + fall);
      final Paint paint = Paint()..color = _colors[colour].withValues(alpha: 0.85 * fade);
      if (ribbon) {
        canvas.save();
        canvas.translate(at.dx, at.dy);
        canvas.rotate(angle + spin * t);
        final Path wave = Path()
          ..moveTo(-7, 0)
          ..quadraticBezierTo(-3.5, -4, 0, 0)
          ..quadraticBezierTo(3.5, 4, 7, 0);
        canvas.drawPath(
          wave,
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round,
        );
        canvas.restore();
      } else {
        canvas.drawCircle(at, 2.2, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
