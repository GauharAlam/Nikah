import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';
import 'profile_form.dart';

/// The three parts of making a profile: first everything about the member,
/// then the person they hope to marry, then the last checks.
enum ProfilePart {
  you('About you', Icons.person_rounded),
  partner('Your future partner', Icons.favorite_rounded),
  finish('Finish', Icons.verified_rounded);

  const ProfilePart(this.title, this.icon);
  final String title;
  final IconData icon;
}

/// One step of the profile: where it sits, what it is called, and its icon.
class ProfileStep {
  const ProfileStep(this.number, this.part, this.title, this.subtitle, this.short, this.icon);

  final int number;
  final ProfilePart part;

  /// A friendly question at the top of the page.
  final String title;
  final String subtitle;

  /// A few words, for "Next: Address" and the review.
  final String short;
  final IconData icon;

  static const List<ProfileStep> all = <ProfileStep>[
    ProfileStep(1, ProfilePart.you, "Let's start with you", 'Who this profile is for, and the basics.', 'Basics',
        Icons.waving_hand_rounded),
    ProfileStep(2, ProfilePart.you, 'Where is home?',
        'Your permanent and current address. Members see the city and state only.', 'Address', Icons.home_rounded),
    ProfileStep(3, ProfilePart.you, 'Your deen and family', 'What you follow, and the family you come from.',
        'Deen and family', Icons.mosque_rounded),
    ProfileStep(4, ProfilePart.you, 'Your studies and work', 'Where you studied and what you do.', 'Studies and work',
        Icons.school_rounded),
    ProfileStep(5, ProfilePart.you, 'Show who you are', 'A few words, your interests, and at least one clear photo.',
        'About you and photos', Icons.photo_camera_rounded),
    ProfileStep(6, ProfilePart.partner, 'Who are you hoping to marry?',
        'All of it is optional, and you can change it any time from the Me tab.', 'Partner', Icons.favorite_rounded),
    ProfileStep(7, ProfilePart.finish, 'Get your verified badge', 'Documents our team checks. Never shown to members.',
        'Verification', Icons.verified_user_rounded),
    ProfileStep(8, ProfilePart.finish, 'One last look', 'Check everything, then send it. Our team checks every profile.',
        'Review', Icons.fact_check_rounded),
  ];

  static int get total => all.length;
  static ProfileStep of(int number) => all[(number - 1).clamp(0, all.length - 1)];
  static List<ProfileStep> inPart(ProfilePart part) => all.where((ProfileStep s) => s.part == part).toList();
}

/// The frame of every profile step: the three parts at the top, how far along
/// the member is, a friendly title, and the step itself, which slides in from
/// the side it comes from.
class OnboardingShell extends StatelessWidget {
  const OnboardingShell({
    super.key,
    required this.step,
    required this.child,
    required this.bottom,
    this.breakAfter,
    this.forward = true,
    this.onBack,
    this.backIcon = Icons.arrow_back_rounded,
    this.backTooltip,
  });

  static int get totalSteps => ProfileStep.total;

  final int step;
  final Widget child;
  final Widget bottom;

  /// A part that was just finished: the page between two parts is shown.
  final ProfilePart? breakAfter;

  /// Which way the member is going, so a step slides in from the right side.
  final bool forward;
  final VoidCallback? onBack;
  final IconData backIcon;
  final String? backTooltip;

  @override
  Widget build(BuildContext context) {
    final ProfileStep s = ProfileStep.of(step);
    final List<ProfileStep> inPart = ProfileStep.inPart(s.part);
    final int index = inPart.indexOf(s) + 1;
    final bool showBreak = breakAfter != null;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: Stack(
        children: <Widget>[
          // A soft green glow behind the top of the page.
          Positioned(
            top: -140,
            right: -90,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: <Color>[
                  AppTheme.moonlight.withValues(alpha: 0.55),
                  AppTheme.moonlight.withValues(alpha: 0),
                ]),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 4, 16, 0),
                  child: Row(
                    children: <Widget>[
                      if (onBack != null)
                        IconButton(
                          key: const Key('onboarding_leave'),
                          tooltip: backTooltip ?? tr('Back'),
                          icon: Icon(backIcon),
                          onPressed: onBack,
                        )
                      else
                        const SizedBox(width: 48),
                      Expanded(
                        child: Text(
                          tr('Complete Your Profile'),
                          textAlign: TextAlign.center,
                          style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900),
                        ),
                      ),
                      const SizedBox(width: 32),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: PartTracker(current: s.part, done: showBreak ? breakAfter : null),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: _StepProgress(
                    label: showBreak
                        ? trArgs('{part} done', <String, Object>{'part': tr(breakAfter!.title)})
                        : trArgs('{part} · Step {step} of {total}', <String, Object>{
                            'part': tr(s.part.title),
                            'step': index,
                            'total': inPart.length,
                          }),
                    value: showBreak ? 1 : index / inPart.length,
                    overall: ((showBreak ? step - 1 : step) * 100 / totalSteps).round(),
                  ),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: motion(context, 380),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (Widget child, Animation<double> a) {
                      final bool incoming = child.key == ValueKey<String>('$step-$showBreak');
                      final double from = (forward == incoming ? 1 : -1) * 0.18;
                      return FadeTransition(
                        opacity: a,
                        child: SlideTransition(
                          position: Tween<Offset>(begin: Offset(from, 0), end: Offset.zero).animate(a),
                          child: child,
                        ),
                      );
                    },
                    child: KeyedSubtree(
                      key: ValueKey<String>('$step-$showBreak'),
                      child: showBreak
                          ? child
                          : ListView(
                              // A new step starts at the top, not at the last scroll position.
                              key: ValueKey<int>(step),
                              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                              children: <Widget>[
                                _StepHero(step: s),
                                const SizedBox(height: 18),
                                child,
                              ],
                            ),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                  decoration: BoxDecoration(
                    color: AppTheme.paper,
                    boxShadow: <BoxShadow>[
                      BoxShadow(color: AppTheme.night.withValues(alpha: 0.05), blurRadius: 14, offset: const Offset(0, -4)),
                    ],
                  ),
                  child: bottom,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The three parts, joined by a line that fills as the member goes on.
class PartTracker extends StatelessWidget {
  const PartTracker({super.key, required this.current, this.done});

  final ProfilePart current;

  /// A part shown as finished although the member has not moved past it yet.
  final ProfilePart? done;

  @override
  Widget build(BuildContext context) {
    const List<ProfilePart> parts = ProfilePart.values;
    bool finished(ProfilePart p) => p.index < current.index || p == done;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int i = 0; i < parts.length; i++) ...<Widget>[
          Expanded(
            child: _PartNode(part: parts[i], active: parts[i] == current && done != current, finished: finished(parts[i])),
          ),
          if (i < parts.length - 1)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: SizedBox(
                width: 26,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: finished(parts[i]) ? 1 : 0),
                  duration: motion(context, 500),
                  curve: Curves.easeOutCubic,
                  builder: (BuildContext context, double t, _) => ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: t,
                      minHeight: 3,
                      backgroundColor: AppTheme.slate200,
                      color: AppTheme.brand,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _PartNode extends StatelessWidget {
  const _PartNode({required this.part, required this.active, required this.finished});

  final ProfilePart part;
  final bool active;
  final bool finished;

  @override
  Widget build(BuildContext context) {
    final bool lit = active || finished;
    return Column(
      key: Key('part_${part.name}'),
      children: <Widget>[
        AnimatedContainer(
          duration: motion(context, 320),
          // No overshoot: a shadow cannot grow less than nothing.
          curve: Curves.easeOutCubic,
          width: active ? 36 : 32,
          height: active ? 36 : 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: lit ? const LinearGradient(colors: <Color>[AppTheme.brand, AppTheme.goldAccent]) : null,
            color: lit ? null : Colors.white,
            border: Border.all(color: lit ? Colors.transparent : AppTheme.slate200, width: 1.5),
            boxShadow: active
                ? <BoxShadow>[BoxShadow(color: AppTheme.brand.withValues(alpha: 0.35), blurRadius: 12, spreadRadius: 1)]
                : const <BoxShadow>[],
          ),
          child: AnimatedSwitcher(
            duration: motion(context, 260),
            transitionBuilder: (Widget c, Animation<double> a) => ScaleTransition(scale: a, child: c),
            child: Icon(
              finished ? Icons.check_rounded : part.icon,
              key: ValueKey<bool>(finished),
              size: 17,
              color: lit ? Colors.white : AppTheme.slate400,
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          tr(part.title),
          textAlign: TextAlign.center,
          maxLines: 2,
          style: AppTheme.ts(11, active ? FontWeight.w800 : FontWeight.w600,
              color: lit ? AppTheme.night : AppTheme.slate400),
        ),
      ],
    );
  }
}

class _StepProgress extends StatelessWidget {
  const _StepProgress({required this.label, required this.value, required this.overall});

  final String label;
  final double value;
  final int overall;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: AnimatedSwitcher(
                duration: motion(context, 250),
                child: Align(
                  key: ValueKey<String>(label),
                  alignment: Alignment.centerLeft,
                  child: Text(label, key: const Key('onboarding_step_label'),
                      style: AppTheme.ts(12, FontWeight.w800, color: AppTheme.brand)),
                ),
              ),
            ),
            Text(trArgs('{percent}% done', <String, Object>{'percent': overall}),
                style: AppTheme.ts(12, FontWeight.w700, color: AppTheme.slate500)),
          ],
        ),
        const SizedBox(height: 7),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(end: value),
          duration: motion(context, 600),
          curve: Curves.easeOutCubic,
          builder: (BuildContext context, double t, _) => ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: t,
              minHeight: 6,
              backgroundColor: AppTheme.slate200,
              color: AppTheme.brand,
            ),
          ),
        ),
      ],
    );
  }
}

/// The step's icon, title and a line under it. The icon pops in.
class _StepHero extends StatelessWidget {
  const _StepHero({required this.step});

  final ProfileStep step;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.4, end: 1),
          duration: motion(context, 550),
          curve: Curves.elasticOut,
          builder: (BuildContext context, double t, Widget? child) => Transform.scale(scale: t, child: child),
          child: Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[AppTheme.brand, AppTheme.goldAccent],
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(color: AppTheme.brand.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6)),
              ],
            ),
            child: Icon(step.icon, color: Colors.white, size: 26),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(tr(step.title), key: const Key('onboarding_title'),
                  style: AppTheme.serif(26, color: AppTheme.night, height: 1.15)),
              const SizedBox(height: 5),
              Text(tr(step.subtitle), style: AppTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

/// The page between two parts: a tick that pops, what was done, and what
/// comes next.
class PartBreak extends StatelessWidget {
  const PartBreak({super.key, required this.done, required this.next});

  final ProfilePart done;
  final ProfilePart next;

  @override
  Widget build(BuildContext context) {
    final int steps = ProfileStep.inPart(next).length;
    final String body = next == ProfilePart.partner
        ? tr('Now tell us about the person you hope to marry. One short page, and all of it is optional.')
        : tr('Your partner preferences are saved. Two short steps are left: verification, then one last look.');
    return ListView(
      key: const Key('part_break'),
      padding: const EdgeInsets.fromLTRB(24, 36, 24, 24),
      children: <Widget>[
        Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 1),
            duration: motion(context, 900),
            curve: Curves.elasticOut,
            builder: (BuildContext context, double t, Widget? child) => Transform.scale(scale: t, child: child),
            child: Container(
              width: 116,
              height: 116,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[AppTheme.brand, AppTheme.goldAccent],
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(color: AppTheme.brand.withValues(alpha: 0.35), blurRadius: 30, spreadRadius: 4),
                ],
              ),
              child: const Icon(Icons.check_rounded, color: Colors.white, size: 64),
            ),
          ),
        ),
        const SizedBox(height: 26),
        StaggerIn(
          children: <Widget>[
            Text(
              trArgs('{part}: done', <String, Object>{'part': tr(done.title)}),
              textAlign: TextAlign.center,
              style: AppTheme.serif(28, color: AppTheme.night, height: 1.15),
            ),
            const SizedBox(height: 10),
            Text(body, textAlign: TextAlign.center, style: AppTheme.ts(15, FontWeight.w500, color: AppTheme.slate600)),
            const SizedBox(height: 26),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.slate100),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(color: AppTheme.brandSoft, shape: BoxShape.circle),
                    child: Icon(next.icon, color: AppTheme.brand),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(tr('Next'), style: AppTheme.ts(11.5, FontWeight.w700, color: AppTheme.slate500)),
                        Text(tr(next.title), style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900)),
                      ],
                    ),
                  ),
                  Text(
                    steps == 1 ? tr('1 step') : trArgs('{count} steps', <String, Object>{'count': steps}),
                    style: AppTheme.ts(12.5, FontWeight.w700, color: AppTheme.brand),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Plain form page for optional sections outside the six steps.
class ProfileSectionShell extends StatelessWidget {
  const ProfileSectionShell({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
          children: <Widget>[
            Text(subtitle, style: AppTheme.bodySmall),
            const SizedBox(height: 18),
            child,
          ],
        ),
      ),
    );
  }
}
