import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/ward_profile.dart';
import '../theme/app_theme.dart';

/// The pieces the profile steps are made of: soft cards in place of a long
/// form, choices that are tapped rather than picked from a list, and fields
/// that slide in one after another. All motion stops when the phone asks for
/// less of it.

/// How long a piece of motion takes, or nothing when the phone asks for less.
Duration motion(BuildContext context, int milliseconds) =>
    MediaQuery.maybeDisableAnimationsOf(context) == true
    ? Duration.zero
    : Duration(milliseconds: milliseconds);

/// The picture beside each answer about salah.
IconData prayerIcon(PrayerFrequency f) => switch (f) {
  PrayerFrequency.always => Icons.notifications_active_outlined,
  PrayerFrequency.mostly => Icons.schedule_outlined,
  PrayerFrequency.growing => Icons.trending_up,
};

/// A white card that holds one group of questions, with an icon and a title.
class FormCard extends StatelessWidget {
  const FormCard({
    super.key,
    required this.icon,
    required this.title,
    required this.children,
    this.subtitle,
    this.tint = AppTheme.brand,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    // The white comes from a Material, so taps on rows inside still ripple.
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.night.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: AppTheme.slate100),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: tint.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 20, color: tint),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const SizedBox(height: 2),
                        Text(
                          title,
                          style: AppTheme.ts(
                            16,
                            FontWeight.w800,
                            color: AppTheme.slate900,
                          ),
                        ),
                        if (subtitle != null) ...<Widget>[
                          const SizedBox(height: 2),
                          Text(subtitle!, style: AppTheme.bodySmall),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// The name of one question, with a red star when it must be answered and,
/// for typed text, how much room is left.
class FieldLabel extends StatelessWidget {
  const FieldLabel(
    this.text, {
    super.key,
    this.required = false,
    this.count,
    this.max,
  });

  final String text;
  final bool required;
  final int? count;
  final int? max;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Row(
        children: <Widget>[
          Flexible(
            child: Text(
              text,
              style: AppTheme.ts(
                13.5,
                FontWeight.w700,
                color: AppTheme.slate800,
              ),
            ),
          ),
          if (required)
            Text(
              ' *',
              style: AppTheme.ts(13.5, FontWeight.w800, color: AppTheme.danger),
            ),
          const Spacer(),
          if (max != null)
            Text(
              '$count/$max',
              style: AppTheme.ts(
                11.5,
                FontWeight.w600,
                color: AppTheme.slate400,
              ),
            ),
        ],
      ),
    );
  }
}

/// A short list of answers, shown as pills to tap. The chosen one fills with
/// green and gains a tick. With [clearable], tapping it again clears it.
class ChoicePills extends StatelessWidget {
  const ChoicePills({
    super.key,
    required this.keyPrefix,
    required this.options,
    required this.value,
    required this.onChanged,
    this.clearable = false,
    this.labels = const <String, String>{},
  });

  final String keyPrefix;
  final List<String> options;
  final String value;
  final ValueChanged<String> onChanged;
  final bool clearable;

  /// What a pill says, when it is not the option itself.
  final Map<String, String> labels;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final String option in options)
          ChoicePill(
            key: Key('${keyPrefix}_$option'),
            label: labels[option] ?? tr(option),
            selected: value == option,
            onTap: () => onChanged(clearable && value == option ? '' : option),
          ),
      ],
    );
  }
}

/// One pill. It sinks a little under the finger, then springs back.
class ChoicePill extends StatefulWidget {
  const ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<ChoicePill> createState() => _ChoicePillState();
}

class _ChoicePillState extends State<ChoicePill> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final bool on = widget.selected;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.94 : 1,
          duration: motion(context, 120),
          child: AnimatedContainer(
            duration: motion(context, 240),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
            decoration: BoxDecoration(
              gradient: on
                  ? const LinearGradient(
                      colors: <Color>[AppTheme.brand, AppTheme.goldAccent],
                    )
                  : null,
              color: on ? null : AppTheme.paper,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: on ? Colors.transparent : AppTheme.slate200,
              ),
              boxShadow: on
                  ? <BoxShadow>[
                      BoxShadow(
                        color: AppTheme.brand.withValues(alpha: 0.28),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : const <BoxShadow>[],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AnimatedSize(
                  duration: motion(context, 200),
                  curve: Curves.easeOutCubic,
                  child: on
                      ? const Padding(
                          padding: EdgeInsets.only(right: 6),
                          child: Icon(
                            Icons.check_rounded,
                            size: 17,
                            color: Colors.white,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                Flexible(
                  child: Text(
                    widget.label,
                    style: AppTheme.ts(
                      13.5,
                      FontWeight.w700,
                      color: on ? Colors.white : AppTheme.slate700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A large answer card, for a choice that matters, such as who the profile
/// is for.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String body;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool on = selected;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: AnimatedScale(
        scale: on ? 1 : 0.985,
        duration: motion(context, 220),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: AnimatedContainer(
              duration: motion(context, 260),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: on ? AppTheme.brandSoft : AppTheme.paper,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: on ? AppTheme.brand : AppTheme.slate200,
                  width: on ? 1.8 : 1,
                ),
              ),
              child: Row(
                children: <Widget>[
                  AnimatedContainer(
                    duration: motion(context, 260),
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: on ? AppTheme.brand : Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      size: 22,
                      color: on ? Colors.white : AppTheme.brand,
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          style: AppTheme.ts(
                            15.5,
                            FontWeight.w800,
                            color: AppTheme.slate900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(body, style: AppTheme.bodySmall),
                      ],
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: motion(context, 220),
                    transitionBuilder: (Widget child, Animation<double> a) =>
                        ScaleTransition(scale: a, child: child),
                    child: Icon(
                      on
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked,
                      key: ValueKey<bool>(on),
                      color: on ? AppTheme.brand : AppTheme.slate300,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows [children] one after another, each rising and fading in, when the
/// widget first appears. Give it a new key to play it again.
class StaggerIn extends StatefulWidget {
  const StaggerIn({super.key, required this.children});

  final List<Widget> children;

  @override
  State<StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<StaggerIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final Duration each = motion(context, 90);
    final int n = math.max(1, widget.children.length);
    _c.duration = motion(context, 420) + each * math.min(n - 1, 6);
    if (_c.duration == Duration.zero) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final int n = widget.children.length;
    final int steps = math.min(n, 7);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < n; i++)
          _Rise(
            animation: CurvedAnimation(
              parent: _c,
              curve: Interval(
                // Later pieces start later; past the seventh they all come together.
                (math.min(i, steps - 1) / (steps + 3)).clamp(0.0, 0.7),
                1,
                curve: Curves.easeOutCubic,
              ),
            ),
            child: widget.children[i],
          ),
      ],
    );
  }
}

class _Rise extends StatelessWidget {
  const _Rise({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (BuildContext context, Widget? child) => Opacity(
        opacity: animation.value,
        child: Transform.translate(
          offset: Offset(0, 22 * (1 - animation.value)),
          child: child,
        ),
      ),
    );
  }
}

/// Shakes its child sideways once each time [trigger] changes, to point at a
/// problem without a sound.
class Shake extends StatelessWidget {
  const Shake({super.key, required this.trigger, required this.child});

  final int trigger;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey<int>(trigger),
      tween: Tween<double>(begin: 0, end: 1),
      duration: motion(context, 420),
      builder: (BuildContext context, double t, Widget? child) =>
          Transform.translate(
            offset: Offset(math.sin(t * math.pi * 5) * 7 * (1 - t), 0),
            child: child,
          ),
      child: child,
    );
  }
}

/// Whose profile it is, in plain words with the Hindi ones beside them, as
/// many members do not know "bride" and "groom".
String genderLabel(Gender g) =>
    g == Gender.male ? tr('Male · Ladka (groom)') : tr('Female · Ladki (bride)');

/// What the chosen gender means: whose profile it is and who will be shown,
/// and that it is fixed once the profile is sent. Nothing until one is chosen.
class GenderNote extends StatelessWidget {
  const GenderNote({super.key, required this.gender});

  /// The gender of the person the profile is for.
  final Gender? gender;

  @override
  Widget build(BuildContext context) {
    final Gender? g = gender;
    return AnimatedSize(
      duration: motion(context, 240),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: motion(context, 220),
        child: g == null
            ? const SizedBox(width: double.infinity)
            : Container(
                key: ValueKey<Gender>(g),
                width: double.infinity,
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: AppTheme.brandSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(Icons.info_outline_rounded, size: 18, color: AppTheme.brand),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            key: const Key('gender_meaning'),
                            g == Gender.male
                                ? tr('This profile is for a groom (ladka). You will see brides (ladkiyan).')
                                : tr('This profile is for a bride (ladki). You will see grooms (ladke).'),
                            style: AppTheme.ts(12.5, FontWeight.w700, color: AppTheme.slate800, height: 1.4),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            tr('You can change this until you submit. After that it cannot be changed.'),
                            style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
