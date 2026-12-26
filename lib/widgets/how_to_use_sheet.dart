import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';

/// Explains the three decisions on a profile, with the member's live limits.
/// With [limitsOnly] just the limits, as the tips explain the buttons.
Future<void> showHowToUseSheet(BuildContext context, AppStore store, {bool limitsOnly = false}) {
  // A sentence with its key words between `**`, so a translation can put the
  // emphasis wherever its own word order needs it.
  List<InlineSpan> emphasised(String sentence) {
    final List<String> parts = sentence.split('**');
    return <InlineSpan>[
      for (int i = 0; i < parts.length; i++)
        TextSpan(
          text: parts[i],
          style: i.isOdd
              ? AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.slate900)
              : AppTheme.ts(14.5, FontWeight.w500, color: AppTheme.slate700),
        ),
    ];
  }

  Widget action(IconData icon, Color color, String sentence, String note) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 32, color: color),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text.rich(TextSpan(children: emphasised(sentence))),
                const SizedBox(height: 4),
                Text(note, style: AppTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget stat(String value, String label) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(value, style: AppTheme.ts(24, FontWeight.w800, color: AppTheme.brand)),
            const SizedBox(width: 10),
            Flexible(
              child: Text(label, style: AppTheme.ts(14, FontWeight.w500, color: AppTheme.slate700)),
            ),
          ],
        ),
      );

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppTheme.ivoryWarm,
    builder: (BuildContext ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              limitsOnly
                  ? tr('What you can do')
                  : trArgs('How to Use {brand}', <String, Object>{'brand': AppBrand.name}),
              textAlign: TextAlign.center,
              style: AppTheme.ts(21, FontWeight.w800, color: AppTheme.slate900),
            ),
            const SizedBox(height: 4),
            Text(
              limitsOnly
                  ? tr('Next, we show you what each button does.')
                  : tr('Three ways to take decision on each profile'),
              textAlign: TextAlign.center,
              style: AppTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            if (!limitsOnly) ...<Widget>[
            action(Icons.close_rounded, AppTheme.danger,
                tr('**Hides the profile** for a few days.'), tr('Does not send a notification.')),
            action(Icons.favorite_rounded, AppTheme.brand,
                tr('**Shares your interest** to start a chat.'), tr('Sends a notification.')),
            action(Icons.call_rounded, AppTheme.goldAccent,
                tr('**Requests their contact number** to connect.'), tr('Once they accept your proposal. Sends a notification.')),
            const SizedBox(height: 6),
            ],
            if (store.isPremium) ...<Widget>[
              stat(tr('Unlimited'), tr('Proposals')),
              stat(tr('Unlimited'), tr('Profiles to view')),
            ] else ...<Widget>[
              stat('${store.dailyProposalLimit}', tr('Free proposals daily')),
              // "Daily" only while admin Settings counts them by the day.
              stat('${store.freeProfileAllowance}', switch (store.freeProfileWindow) {
                'day' => tr('Fresh profiles daily'),
                'month' => tr('Fresh profiles each month'),
                _ => tr('Free profiles to view'),
              }),
            ],
            stat('${store.decisionsPerDay}', tr('"Not for me" daily')),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('how_to_got_it'),
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(tr('Got it')),
            ),
          ],
        ),
      ),
    ),
  );
}
