import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import 'app_brand.dart';
import 'skyline.dart';

/// The welcome that plays once each time the app starts, over whatever the
/// router shows underneath. The logo begins where Android's launch screen left
/// it, rises, and the name and a few words appear. A tap skips it.
///
/// It stays until the session is known, so the member never sees the plain
/// loading screen flash in between, then fades away.
class AppIntro extends StatefulWidget {
  const AppIntro({super.key, required this.onDone});

  /// Called once the intro has faded out. The caller removes it.
  final VoidCallback onDone;

  /// How long the intro plays before it can leave.
  static const Duration playTime = Duration(milliseconds: 3600);

  /// How long it takes to fade out.
  static const Duration exitTime = Duration(milliseconds: 450);

  @override
  State<AppIntro> createState() => _AppIntroState();
}

class _AppIntroState extends State<AppIntro> with TickerProviderStateMixin {
  late final AnimationController _play = AnimationController(vsync: this, duration: AppIntro.playTime)
    ..addStatusListener((AnimationStatus status) {
      if (status == AnimationStatus.completed) setState(() {});
    });
  late final AnimationController _exit = AnimationController(vsync: this, duration: AppIntro.exitTime)
    ..addStatusListener((AnimationStatus status) {
      if (status == AnimationStatus.completed) widget.onDone();
    });
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.of(context).disableAnimations) {
      // Reduced motion: no animation at all, straight to the app.
      _play.value = 1;
      _exit.duration = Duration.zero;
    } else {
      _play.forward();
    }
  }

  @override
  void dispose() {
    _play.dispose();
    _exit.dispose();
    super.dispose();
  }

  void _skip() {
    if (!_play.isCompleted) {
      _play.stop();
      _play.value = 1;
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    // A start-up error is shown by the screen underneath, so it is not waited on.
    final bool ready = !store.isRestoring || store.startupError != null;
    final bool played = _play.isCompleted;
    if (played && ready && _exit.isDismissed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _exit.isDismissed) _exit.forward();
      });
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: AnimatedBuilder(
        animation: _exit,
        builder: (BuildContext context, Widget? child) {
          final double t = Curves.easeIn.transform(_exit.value);
          return IgnorePointer(
            ignoring: _exit.value > 0,
            child: Opacity(
              opacity: 1 - t,
              child: Transform.scale(scale: 1 + 0.06 * t, child: child),
            ),
          );
        },
        child: GestureDetector(
          key: const Key('app_intro'),
          behavior: HitTestBehavior.opaque,
          onTap: _skip,
          child: Semantics(
            label: tr('Welcome to MyQalb'),
            button: true,
            onTapHint: tr('Skip'),
            child: ExcludeSemantics(
              child: _Stage(play: _play, waiting: played && !ready),
            ),
          ),
        ),
      ),
    );
  }
}

/// The animated picture itself, driven by [play] from 0 to 1.
class _Stage extends StatelessWidget {
  const _Stage({required this.play, required this.waiting});

  final Animation<double> play;
  final bool waiting;

  static const String _name = 'MyQalb';

  /// [t] mapped onto the window [begin, end], eased, clamped to 0..1.
  static double _span(double t, double begin, double end, [Curve curve = Curves.easeOutCubic]) =>
      curve.transform(((t - begin) / (end - begin)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    // Android's launch screen draws the mark 269 physical pixels wide; the
    // asset's mark fills 80% of it. Starting at that size makes the hand-over seamless.
    final double startLogo = 336 / media.devicePixelRatio;
    const double endLogo = 128;
    final List<String> tagline = tr('A private community for educated Muslims seeking nikah').split(' ');

    return AnimatedBuilder(
      animation: play,
      builder: (BuildContext context, _) {
        final double t = play.value;
        final double rise = _span(t, 0.04, 0.30, Curves.easeInOutCubic);
        final double logo = startLogo + (endLogo - startLogo) * rise;
        final double ring = _span(t, 0.12, 0.55, Curves.easeOut);

        // [v] may overshoot 1 with a springy curve: the movement keeps it, the opacity cannot.
        Widget fadeUp(double v, Widget child, {double by = 14}) => Opacity(
              opacity: v.clamp(0.0, 1.0),
              child: Transform.translate(offset: Offset(0, by * (1 - v)), child: child),
            );

        // Above the navigator there is no page, so this gives text its normal style.
        return Material(
          color: AppTheme.night,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              CustomPaint(painter: _BackdropPainter(t)),
              // A mosque rises on the horizon behind the words.
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: fadeUp(
                  _span(t, 0.08, 0.5),
                  MosqueSkyline(color: AppTheme.midnight, windows: AppTheme.gold.withValues(alpha: 0.4)),
                  by: 40,
                ),
              ),
              // The logo, from the middle of the screen up to its place.
              Align(
                alignment: Alignment(0, -0.38 * rise),
                child: SizedBox(
                  width: endLogo * 2,
                  height: endLogo * 2,
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      if (ring > 0 && ring < 1)
                        Container(
                          width: logo * (0.9 + 0.9 * ring),
                          height: logo * (0.9 + 0.9 * ring),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppTheme.goldAccent.withValues(alpha: 0.5 * (1 - ring)),
                              width: 1.5,
                            ),
                          ),
                        ),
                      Container(
                        width: logo * 0.86,
                        height: logo * 0.86,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: AppTheme.goldAccent.withValues(alpha: 0.22 * rise),
                              blurRadius: 40,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                      NikahLogo(size: logo),
                    ],
                  ),
                ),
              ),
              // The words, under the logo's resting place.
              Align(
                alignment: const Alignment(0, 0.16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      fadeUp(
                        _span(t, 0.24, 0.36),
                        Text(
                          tr('Welcome to').toUpperCase(),
                          style: AppTheme.ts(12, FontWeight.w700, color: AppTheme.moonlight)
                              .copyWith(letterSpacing: 3.2),
                        ),
                        by: 8,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        key: const Key('app_intro_name'),
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          for (int i = 0; i < _name.length; i++)
                            fadeUp(
                              _span(t, 0.28 + i * 0.035, 0.42 + i * 0.035, Curves.easeOutBack),
                              Text(
                                _name[i],
                                style: AppTheme.ts(44, FontWeight.w800, color: Colors.white)
                                    .copyWith(letterSpacing: 0.5, height: 1.1),
                              ),
                              by: 22,
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(
                        width: 64 * _span(t, 0.44, 0.58),
                        height: 2.5,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(2),
                          gradient: const LinearGradient(
                            colors: <Color>[AppTheme.goldAccent, AppTheme.gold],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 6,
                        runSpacing: 2,
                        children: <Widget>[
                          for (int i = 0; i < tagline.length; i++)
                            fadeUp(
                              _span(t, 0.50 + i * 0.022, 0.62 + i * 0.022),
                              Text(
                                tagline[i],
                                style: AppTheme.ts(18, FontWeight.w600, color: AppTheme.gold)
                                    .copyWith(height: 1.4),
                              ),
                              by: 10,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              // A quiet promise, and a hint that a tap skips.
              Positioned(
                left: 32,
                right: 32,
                bottom: media.padding.bottom + 44,
                child: Column(
                  children: <Widget>[
                    Opacity(
                      opacity: _span(t, 0.76, 0.88),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          const Icon(Icons.verified_rounded, size: 16, color: AppTheme.moonlight),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              tr('Every profile is reviewed by a person'),
                              textAlign: TextAlign.center,
                              style: AppTheme.ts(13, FontWeight.w500, color: Colors.white70),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: 120,
                      height: 2,
                      child: AnimatedOpacity(
                        opacity: waiting ? 1 : 0,
                        duration: const Duration(milliseconds: 300),
                        child: const LinearProgressIndicator(
                          color: AppTheme.goldAccent,
                          backgroundColor: Colors.white12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A soft glow behind the logo, a slowly turning eight-point star lattice, and
/// a few points of light. All of it faint, so the words stay the focus.
class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.t);

  final double t;

  static final List<Offset> _stars = List<Offset>.generate(16, (int i) {
    final math.Random r = math.Random(7 + i * 31);
    return Offset(r.nextDouble(), r.nextDouble());
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset centre = Offset(size.width / 2, size.height * 0.36);
    final double reach = size.longestSide * 0.75;
    final double appear = ((t - 0.05) / 0.4).clamp(0.0, 1.0);

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            AppTheme.midnight.withValues(alpha: 0.85 * appear),
            AppTheme.night.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: centre, radius: reach * 0.6)),
    );

    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = AppTheme.goldAccent.withValues(alpha: 0.10 * appear);
    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    canvas.rotate(t * 0.35);
    for (int ring = 1; ring <= 4; ring++) {
      final double r = 70.0 * ring * (0.85 + 0.15 * appear);
      _star(canvas, r, line);
    }
    canvas.restore();

    for (int i = 0; i < _stars.length; i++) {
      final double twinkle = 0.5 + 0.5 * math.sin((t * 6 + i) * math.pi * 0.7);
      final Offset at = Offset(_stars[i].dx * size.width, _stars[i].dy * size.height);
      canvas.drawCircle(
        at,
        1.1 + (i % 3) * 0.5,
        Paint()..color = AppTheme.gold.withValues(alpha: 0.35 * appear * twinkle),
      );
    }
  }

  /// Two squares turned 45 degrees apart: the eight-point star.
  void _star(Canvas canvas, double r, Paint paint) {
    for (final double turn in <double>[0, math.pi / 4]) {
      final Path path = Path();
      for (int k = 0; k < 4; k++) {
        final double a = turn + k * math.pi / 2;
        final Offset p = Offset(r * math.cos(a), r * math.sin(a));
        k == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      path.close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.t != t;
}
