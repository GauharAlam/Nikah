import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/personality.dart';
import '../theme/app_theme.dart';

/// Two short lines on how two temperaments sit together.
List<String> personalityFitNotes(Personality mine, Personality theirs) => <String>[
      if ((mine.p >= 0) == (theirs.p >= 0))
        tr('You plan life in a similar way.')
      else
        tr('One of you plans, the other goes with the flow. Talk about how you like to decide things.'),
      if ((mine.e >= 0) == (theirs.e >= 0))
        tr('You recharge in a similar way.')
      else
        tr('One of you is livelier, the other quieter. You can balance each other.'),
    ];

/// The fit as a ring with the percentage inside.
class PersonalityFitRing extends StatelessWidget {
  const PersonalityFitRing({super.key, required this.fit, this.size = 54});

  final int fit;
  final double size;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: fit / 100),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, double v, _) => SizedBox(
        width: size,
        height: size,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            CircularProgressIndicator(
              value: v,
              strokeWidth: 5,
              backgroundColor: AppTheme.slate200,
              valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.brand),
            ),
            Center(
              child: Text(
                '${(v * 100).round()}%',
                style: AppTheme.ts(size * 0.25, FontWeight.w800, color: AppTheme.night),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// On a profile: their personality, and how well it fits the viewer's.
/// [onTakeQuiz] shows when the viewer has not taken the quiz yet.
class PersonalityFitCard extends StatelessWidget {
  const PersonalityFitCard({
    super.key,
    required this.theirs,
    required this.mine,
    required this.name,
    required this.onTakeQuiz,
  });

  final Personality theirs;
  final Personality? mine;
  final String name;
  final VoidCallback onTakeQuiz;

  @override
  Widget build(BuildContext context) {
    final Personality? me = mine;
    return Container(
      key: const Key('detail_personality'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.ivoryWarm,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: AppTheme.night, borderRadius: BorderRadius.circular(14)),
                child: Icon(theirs.type.icon, color: AppTheme.goldAccent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(theirs.type.label, style: AppTheme.serif(19, color: AppTheme.night)),
                    const SizedBox(height: 2),
                    Text(
                      theirs.type.blurb,
                      style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate600, height: 1.4),
                    ),
                  ],
                ),
              ),
              if (me != null) ...<Widget>[
                const SizedBox(width: 10),
                PersonalityFitRing(key: const Key('detail_personality_fit'), fit: me.fitWith(theirs)),
              ],
            ],
          ),
          const SizedBox(height: 10),
          if (me != null)
            for (final String note in personalityFitNotes(me, theirs))
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(Icons.auto_awesome_rounded, size: 14, color: AppTheme.goldAccent),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(note, style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate700, height: 1.4)),
                    ),
                  ],
                ),
              )
          else
            TextButton.icon(
              key: const Key('detail_take_quiz'),
              style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
              onPressed: onTakeQuiz,
              icon: const Icon(Icons.psychology_outlined, size: 18),
              label: Text(trArgs('Take the quiz to see how you fit with {name}', <String, Object>{'name': name})),
            ),
        ],
      ),
    );
  }
}
