/// Interests, smoking and fitness: the optional part of a profile, the same in
/// onboarding and in Edit Biodata.
library;

import 'package:flutter/material.dart';

import '../data/option_lists.dart';
import '../l10n/app_strings.dart';
import '../models/ward_profile.dart';
import '../theme/app_theme.dart';
import 'app_card.dart';
import 'app_snacks.dart';

class InterestsFields extends StatelessWidget {
  const InterestsFields({super.key, required this.draft, required this.onChanged});

  final WardProfile draft;
  final ValueChanged<WardProfile> onChanged;

  void _toggleInterest(BuildContext context, String interest) {
    final List<String> now = draft.interests;
    if (now.contains(interest)) {
      onChanged(draft.copyWith(interests: now.where((String i) => i != interest).toList()));
    } else if (now.length >= OptionLists.maxInterests) {
      showAppSnack(context, trArgs('Choose up to {count} interests.', <String, Object>{'count': OptionLists.maxInterests}));
    } else {
      onChanged(draft.copyWith(interests: <String>[...now, interest]));
    }
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 14),
        child: Text(
          text.toUpperCase(),
          style: AppTheme.ts(12, FontWeight.w800, color: AppTheme.brand).copyWith(letterSpacing: 0.6),
        ),
      );

  /// One answer from a short list. Tapping the chosen one again clears it.
  Widget _single(String field, List<String> options, String value, WardProfile Function(String) set) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final String option in options)
          TagChip(
            tr(option),
            key: Key('${field}_$option'),
            selected: value == option,
            onTap: () => onChanged(set(value == option ? '' : option)),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 22),
          child: Text(tr('Interests and lifestyle'), style: AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.slate900)),
        ),
        const SizedBox(height: 4),
        Text(tr('Optional. Helps the right person find something in common with you.'), style: AppTheme.bodySmall),
        _label(trArgs('Interests · up to {count}', <String, Object>{'count': OptionLists.maxInterests})),
        Wrap(
          key: const Key('interests_choices'),
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final String interest in OptionLists.interests)
              TagChip(
                tr(interest),
                key: Key('interest_$interest'),
                icon: draft.interests.contains(interest) ? Icons.check_rounded : null,
                selected: draft.interests.contains(interest),
                onTap: () => _toggleInterest(context, interest),
              ),
          ],
        ),
        _label(tr('Smoking')),
        _single('smoking', OptionLists.smokingHabits, draft.smoking, (String v) => draft.copyWith(smoking: v)),
        _label(tr('Fitness')),
        _single('fitness', OptionLists.fitnessHabits, draft.fitness, (String v) => draft.copyWith(fitness: v)),
      ],
    );
  }
}
