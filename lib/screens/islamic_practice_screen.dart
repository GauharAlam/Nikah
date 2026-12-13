/// Onboarding step 2 — salah, Quran comfort, halal lifestyle and timeline.
library;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../models/ward_profile.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_card.dart';
import '../widgets/app_snacks.dart';

class IslamicPracticeStepScreen extends StatefulWidget {
  const IslamicPracticeStepScreen({super.key});

  @override
  State<IslamicPracticeStepScreen> createState() =>
      _IslamicPracticeStepScreenState();
}

class _IslamicPracticeStepScreenState extends State<IslamicPracticeStepScreen> {
  static const List<String> _lifestyleOptions = <String>[
    'Strictly Halal & Zabiha',
    'No riba / halal finance',
    'Modest wardrobe policy',
    'Avoids music & free mixing',
    'Regular masjid attendance',
    'Weekly halaqah',
  ];

  static const List<String> _timelineOptions = <String>[
    'Nikah: 3-6 mos',
    'Nikah: 6-12 mos',
    'Nikah: 12 mos+',
  ];

  static const List<String> _relocationOptions = <String>[
    'Open to discuss',
    'Ready to relocate',
    'Staying in my city',
  ];

  PrayerFrequency _prayer = PrayerFrequency.always;
  QuranComfort _quran = QuranComfort.intermediate;
  Set<String> _lifestyle = <String>{};
  String _timeline = 'Nikah: 6-12 mos';
  String _relocation = 'Open to discuss';

  @override
  void initState() {
    super.initState();
    final WardProfile? draft = context.read<AppStore>().profile;
    _prayer = draft?.prayerFrequency ?? PrayerFrequency.always;
    _quran = draft?.quranComfort ?? QuranComfort.intermediate;
    _lifestyle = Set<String>.from(draft?.halalLifestyle ?? const <String>[]);
    final String? savedTimeline = draft?.timeline;
    if (savedTimeline != null && savedTimeline.isNotEmpty) {
      _timeline = savedTimeline;
    }
    final String? savedRelocation = draft?.relocation;
    if (savedRelocation != null && savedRelocation.isNotEmpty) {
      _relocation = savedRelocation;
    }
  }

  void _toggleLifestyle(String option) {
    setState(() {
      if (_lifestyle.contains(option)) {
        _lifestyle = <String>{..._lifestyle..remove(option)};
      } else {
        _lifestyle = <String>{..._lifestyle, option};
      }
    });
  }

  bool _saving = false;

  /// Saves first, so the server reviews what is on screen, then says so only
  /// once both calls have succeeded.
  Future<void> _submit() async {
    if (_saving) return;
    _saving = true;
    final AppStore store = context.read<AppStore>();
    try {
      await store.saveDraft((store.profile ?? const WardProfile()).copyWith(
        prayerFrequency: _prayer,
        quranComfort: _quran,
        halalLifestyle: _lifestyle.toList(growable: false),
        timeline: _timeline,
        relocation: _relocation,
      ));
      await store.submitEdits();
    } on Object catch (e) {
      _saving = false;
      if (mounted) {
        showAppSnack(context, e is BackendException ? e.message : tr('Could not save. Please try again.'));
      }
      return;
    }
    if (!mounted) return;
    showSuccessSnack(context, tr('Practice profile saved. MashaAllah!'));
    context.pop();
  }

  static const Map<String, IconData> _lifestyleIcons = <String, IconData>{
    'Strictly Halal & Zabiha': Icons.restaurant_outlined,
    'No riba / halal finance': Icons.account_balance_outlined,
    'Modest wardrobe policy': Icons.checkroom_outlined,
    'Avoids music & free mixing': Icons.music_off_outlined,
    'Regular masjid attendance': Icons.mosque_outlined,
    'Weekly halaqah': Icons.groups_outlined,
  };

  /// What each saved timeline reads as. The saved value stays as it was.
  static const Map<String, (String, IconData)> _timelineText = <String, (String, IconData)>{
    'Nikah: 3-6 mos': ('In 3–6 months', Icons.bolt_rounded),
    'Nikah: 6-12 mos': ('In 6–12 months', Icons.event_available_outlined),
    'Nikah: 12 mos+': ('After a year', Icons.hourglass_empty_rounded),
  };

  static const Map<String, IconData> _relocationIcons = <String, IconData>{
    'Open to discuss': Icons.forum_outlined,
    'Ready to relocate': Icons.flight_takeoff_rounded,
    'Staying in my city': Icons.home_outlined,
  };

  static int _quranLevel(QuranComfort c) => switch (c) {
        QuranComfort.fluentReciter => 3,
        QuranComfort.intermediate => 2,
        QuranComfort.beginner => 1,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(tr('Deen & Practice'))),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const Icon(Icons.lock_outline_rounded, size: 13, color: AppTheme.slate500),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      tr('Nothing here is public until our team has reviewed your profile.'),
                      textAlign: TextAlign.center,
                      style: AppTheme.ts(11.5, FontWeight.w500, color: AppTheme.slate500),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              PrimaryButton(
                key: const Key('practice_save'),
                label: tr('Save & Continue'),
                icon: Icons.arrow_forward_rounded,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: <Widget>[
          const _PracticeHero(),
          const SizedBox(height: 16),
          _QuestionCard(
            icon: Icons.access_time_rounded,
            title: tr('Salah'),
            hint: tr('How regularly do you pray?'),
            required: true,
            child: Column(
              children: <Widget>[
                for (final PrayerFrequency f in PrayerFrequency.values)
                  Padding(
                    padding: EdgeInsets.only(bottom: f == PrayerFrequency.values.last ? 0 : 8),
                    child: _PrayerOption(
                      value: f,
                      selected: _prayer == f,
                      onTap: () => setState(() => _prayer = f),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _QuestionCard(
            icon: Icons.menu_book_rounded,
            title: tr('Quran'),
            hint: tr('How comfortable are you reciting the Quran?'),
            required: true,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final QuranComfort c in QuranComfort.values)
                  _ChoicePill(
                    key: Key('quran_${c.name}'),
                    label: tr(c.label),
                    selected: _quran == c,
                    onTap: () => setState(() => _quran = c),
                    leading: _LevelDots(level: _quranLevel(c), on: _quran == c),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _QuestionCard(
            icon: Icons.eco_outlined,
            title: tr('Halal lifestyle'),
            hint: tr('Choose all that describe you.'),
            trailing: _lifestyle.isEmpty
                ? null
                : trArgs('{count} chosen', <String, Object>{'count': _lifestyle.length}),
            // Two tiles a row, or one when the screen is narrow or text is large.
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints box) {
                final int perRow =
                    box.maxWidth >= MediaQuery.textScalerOf(context).scale(260) ? 2 : 1;
                return Column(
                  children: <Widget>[
                    for (int i = 0; i < _lifestyleOptions.length; i += perRow) ...<Widget>[
                      if (i > 0) const SizedBox(height: 8),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            for (final String option in _lifestyleOptions.skip(i).take(perRow)) ...<Widget>[
                              if (option != _lifestyleOptions[i]) const SizedBox(width: 8),
                              Expanded(
                                child: _LifestyleTile(
                                  key: Key('lifestyle_$option'),
                                  label: tr(option),
                                  icon: _lifestyleIcons[option] ?? Icons.check_rounded,
                                  selected: _lifestyle.contains(option),
                                  onTap: () => _toggleLifestyle(option),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          _QuestionCard(
            icon: Icons.favorite_outline_rounded,
            title: tr('Marital timeline'),
            hint: tr('When are you hoping for nikah?'),
            required: true,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final String option in _timelineOptions)
                  _ChoicePill(
                    key: Key('timeline_$option'),
                    label: tr(_timelineText[option]?.$1 ?? option),
                    icon: _timelineText[option]?.$2,
                    selected: _timeline == option,
                    onTap: () => setState(() => _timeline = option),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _QuestionCard(
            icon: Icons.luggage_outlined,
            title: tr('Relocation'),
            hint: tr('After nikah, would you move?'),
            required: true,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final String option in _relocationOptions)
                  _ChoicePill(
                    key: Key('relocation_$option'),
                    label: tr(option),
                    icon: _relocationIcons[option],
                    selected: _relocation == option,
                    onTap: () => setState(() => _relocation = option),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The page's opening: what this is for, and the intention behind it.
class _PracticeHero extends StatelessWidget {
  const _PracticeHero();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[AppTheme.night, AppTheme.midnight],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.mosque_outlined, color: AppTheme.moonlight, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(tr('Your deen, in your words'), style: AppTheme.serif(21, color: Colors.white, height: 1.15)),
                    const SizedBox(height: 4),
                    Text(
                      tr('Share your salah, Quran and halal commitments with ihsan.'),
                      style: AppTheme.ts(12.5, FontWeight.w500, color: Colors.white.withValues(alpha: 0.78), height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(Icons.volunteer_activism_outlined, size: 18, color: AppTheme.moonlight),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tr('This journey is an act of worship. Describe your practice '
                        'honestly — sincerity before Allah brings barakah to every '
                        'introduction.'),
                    style: AppTheme.ts(12, FontWeight.w500, color: Colors.white.withValues(alpha: 0.88), height: 1.45),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One question on its own card: an icon, the question, then its answers.
class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.icon,
    required this.title,
    required this.hint,
    required this.child,
    this.required = false,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String hint;
  final Widget child;
  final bool required;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: AppTheme.brandSoft, borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, size: 20, color: AppTheme.brand),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text.rich(
                      TextSpan(children: <InlineSpan>[
                        TextSpan(text: title),
                        if (required)
                          TextSpan(text: ' *', style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.brand)),
                      ]),
                      style: AppTheme.ts(15.5, FontWeight.w800, color: AppTheme.night),
                    ),
                    const SizedBox(height: 2),
                    Text(hint, style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500, height: 1.35)),
                  ],
                ),
              ),
              if (trailing != null) ...<Widget>[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: AppTheme.brand, borderRadius: BorderRadius.circular(99)),
                  child: Text(trailing!, style: AppTheme.ts(10.5, FontWeight.w800, color: Colors.white)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// A tappable answer, filled dark once chosen.
class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.leading,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final Color bg = selected ? AppTheme.night : AppTheme.paper;
    final Color fg = selected ? Colors.white : AppTheme.slate700;
    final Color border = selected ? AppTheme.night : AppTheme.slate200;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border, width: selected ? 1.4 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        animationDuration: const Duration(milliseconds: 160),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (leading != null) ...<Widget>[leading!, const SizedBox(width: 8)],
                if (icon != null) ...<Widget>[
                  Icon(icon, size: 16, color: selected ? AppTheme.moonlight : AppTheme.brand),
                  const SizedBox(width: 7),
                ],
                Flexible(child: Text(label, style: AppTheme.ts(13, FontWeight.w700, color: fg))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A commitment picked alongside others: icon on top, a tick once chosen.
class _LifestyleTile extends StatelessWidget {
  const _LifestyleTile({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppTheme.brandSoft : AppTheme.paper,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? AppTheme.brand : AppTheme.slate200, width: selected ? 1.4 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        animationDuration: const Duration(milliseconds: 160),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: selected ? AppTheme.brand : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, size: 17, color: selected ? Colors.white : AppTheme.brand),
                    ),
                    const Spacer(),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 160),
                      child: Icon(
                        selected ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded,
                        key: ValueKey<bool>(selected),
                        size: 19,
                        color: selected ? AppTheme.brand : AppTheme.slate300,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  label,
                  style: AppTheme.ts(12.5, FontWeight.w700, color: selected ? AppTheme.night : AppTheme.slate700, height: 1.3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One to three dots: how far along a level is.
class _LevelDots extends StatelessWidget {
  const _LevelDots({required this.level, required this.on});

  final int level;
  final bool on;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 1; i <= 3; i++)
          Container(
            width: 6,
            height: 6,
            margin: EdgeInsets.only(right: i < 3 ? 3 : 0),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i <= level
                  ? (on ? AppTheme.moonlight : AppTheme.brand)
                  : (on ? Colors.white.withValues(alpha: 0.25) : AppTheme.slate200),
            ),
          ),
      ],
    );
  }
}

class _PrayerOption extends StatelessWidget {
  const _PrayerOption({
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final PrayerFrequency value;
  final bool selected;
  final VoidCallback onTap;

  IconData get _icon => switch (value) {
    PrayerFrequency.always => Icons.notifications_active_outlined,
    PrayerFrequency.mostly => Icons.schedule_outlined,
    PrayerFrequency.growing => Icons.trending_up,
  };

  @override
  Widget build(BuildContext context) {
    final String? detail = value.detail;
    return Material(
      color: selected ? AppTheme.brandSoft : AppTheme.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? AppTheme.brand : AppTheme.slate200,
          width: selected ? 1.6 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      animationDuration: const Duration(milliseconds: 160),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: selected ? AppTheme.brand : AppTheme.slate100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  _icon,
                  size: 18,
                  color: selected ? Colors.white : AppTheme.slate600,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      tr(value.label),
                      style: AppTheme.ts(
                        13.5,
                        FontWeight.w700,
                        color: selected ? AppTheme.night : AppTheme.slate900,
                      ),
                    ),
                    if (detail != null) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        tr(detail),
                        style: AppTheme.ts(
                          11.5,
                          FontWeight.w500,
                          color: AppTheme.slate500,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 160),
                child: Icon(
                  selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  key: ValueKey<bool>(selected),
                  size: 20,
                  color: selected ? AppTheme.brand : AppTheme.slate300,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
