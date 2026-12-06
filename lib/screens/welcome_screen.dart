import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/arch.dart';
import '../widgets/picker_sheets.dart';
import '../widgets/skyline.dart';

/// Two pages a phone sees once, before the sign-in screen: what Nikah is for,
/// then why it is safe. [onDone] is called by the last button or by Skip.
class WelcomePages extends StatefulWidget {
  const WelcomePages({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<WelcomePages> createState() => _WelcomePagesState();
}

class _WelcomePagesState extends State<WelcomePages> {
  final PageController _pages = PageController();
  int _page = 0;

  static const int _count = 2;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int page) => _pages.animateToPage(
        page,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );

  void _next() => _page < _count - 1 ? _go(_page + 1) : widget.onDone();

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    return PopScope(
      // Back on the second page returns to the first, not out of the app.
      canPop: _page == 0,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) _go(_page - 1);
      },
      child: Scaffold(
        backgroundColor: AppTheme.paper,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                child: Row(
                  children: <Widget>[
                    TextButton.icon(
                      key: const Key('welcome_language'),
                      icon: const Icon(Icons.translate_rounded, size: 18),
                      label: Text(store.language.label),
                      onPressed: () => pickLanguage(context),
                    ),
                    const Spacer(),
                    TextButton(
                      key: const Key('welcome_skip'),
                      onPressed: widget.onDone,
                      child: Text(tr('Skip')),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView(
                  key: const Key('welcome_pages'),
                  controller: _pages,
                  onPageChanged: (int page) => setState(() => _page = page),
                  children: const <Widget>[_PurposePage(), _WhyPage()],
                ),
              ),
              _Dots(count: _count, at: _page),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
                child: SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton(
                    key: const Key('welcome_next'),
                    style: FilledButton.styleFrom(shape: const StadiumBorder()),
                    onPressed: _next,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(
                          _page == 0 ? tr('Get started') : tr('Continue'),
                          style: AppTheme.ts(16, FontWeight.w700, color: AppTheme.gold),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, size: 20, color: AppTheme.gold),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Page one: a mosque at dusk inside the arch, and what Nikah is for.
class _PurposePage extends StatelessWidget {
  const _PurposePage();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double archWidth = math.min(box.maxWidth - 64, 320);
        final double archHeight = math.min(archWidth * 1.15, box.maxHeight * 0.58);
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const SizedBox(height: 8),
              Center(
                child: ArchFrame(
                  point: 0.3,
                  borderColor: AppTheme.goldAccent,
                  borderWidth: 2,
                  child: SizedBox(width: archWidth, height: archHeight, child: const DuskScene()),
                ),
              ),
              const SizedBox(height: 26),
              Text(
                tr('Marriage with purpose'),
                key: const Key('welcome_purpose'),
                style: AppTheme.serif(32, color: AppTheme.night, height: 1.12),
              ),
              const SizedBox(height: 12),
              Text(
                tr('A halal, private and dignified place to find a life partner who shares your deen and your values.'),
                style: AppTheme.ts(15.5, FontWeight.w500, color: AppTheme.slate600, height: 1.5),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Page two: the four promises, each on a card.
class _WhyPage extends StatelessWidget {
  const _WhyPage();

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    return Stack(
      children: <Widget>[
        // A faint arch behind the title, like a doorway.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Center(
            child: ArchFrame(
              point: 0.3,
              child: Container(
                width: 220,
                height: 150,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[AppTheme.cream, AppTheme.paper.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          ),
        ),
        ListView(
          padding: const EdgeInsets.fromLTRB(24, 56, 24, 8),
          children: <Widget>[
            Text(
              tr('Why Nikah?'),
              key: const Key('welcome_why'),
              textAlign: TextAlign.center,
              style: AppTheme.serif(30, color: AppTheme.night),
            ),
            const SizedBox(height: 22),
            _Reason(
              icon: Icons.shield_outlined,
              title: tr('Halal and serious'),
              body: tr('Only for marriage. No casual dating.'),
            ),
            _Reason(
              icon: Icons.verified_user_outlined,
              title: tr('Verified profiles'),
              body: store.requireIdProof
                  ? tr('Every profile is ID checked by our team before it goes live.')
                  : tr('Every profile is reviewed by a person before it goes live.'),
            ),
            _Reason(
              icon: Icons.lock_outline_rounded,
              title: tr('Privacy first'),
              body: tr('You choose who sees your photos. Your number stays hidden.'),
            ),
            _Reason(
              icon: Icons.family_restroom_rounded,
              title: tr('Family involvement'),
              body: tr('Invite your family to help. They never see your chats.'),
            ),
          ],
        ),
      ],
    );
  }
}

class _Reason extends StatelessWidget {
  const _Reason({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: <BoxShadow>[
          BoxShadow(color: AppTheme.night.withValues(alpha: 0.05), blurRadius: 18, offset: const Offset(0, 6)),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(color: AppTheme.brandSoft, shape: BoxShape.circle),
            child: Icon(icon, color: AppTheme.brand, size: 23),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: AppTheme.ts(15.5, FontWeight.w800, color: AppTheme.slate900)),
                const SizedBox(height: 3),
                Text(body, style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate500, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.at});

  final int count;
  final int at;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (int i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: i == at ? 22 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i == at ? AppTheme.night : AppTheme.slate300,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    );
  }
}

/// A night sky turning to dusk: stars, a crescent, and a mosque on the horizon.
class DuskScene extends StatelessWidget {
  const DuskScene({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[AppTheme.night, AppTheme.midnight, Color(0xFF3E7D22), AppTheme.goldAccent],
              stops: <double>[0, 0.45, 0.78, 1],
            ),
          ),
        ),
        CustomPaint(painter: _SkyPainter()),
        const Align(
          alignment: Alignment.bottomCenter,
          child: MosqueSkyline(color: AppTheme.night, windows: AppTheme.gold),
        ),
      ],
    );
  }
}

class _SkyPainter extends CustomPainter {
  static final List<Offset> _stars = List<Offset>.generate(22, (int i) {
    final math.Random r = math.Random(11 + i * 17);
    return Offset(r.nextDouble(), r.nextDouble() * 0.5);
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Paint star = Paint()..color = Colors.white.withValues(alpha: 0.7);
    for (int i = 0; i < _stars.length; i++) {
      canvas.drawCircle(
        Offset(_stars[i].dx * size.width, _stars[i].dy * size.height),
        i % 4 == 0 ? 1.6 : 0.9,
        star,
      );
    }
    // A crescent: a gold disc with a sky-coloured disc over most of it.
    final Offset moon = Offset(size.width * 0.74, size.height * 0.2);
    final double r = size.width * 0.07;
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.drawCircle(moon, r, Paint()..color = AppTheme.gold);
    canvas.drawCircle(moon + Offset(r * 0.42, -r * 0.18), r * 0.86, Paint()..blendMode = BlendMode.clear);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SkyPainter old) => false;
}
