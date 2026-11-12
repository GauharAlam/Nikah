import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';

/// The limit a free member has just reached.
enum UpsellReason { dailyProposals, pendingLimit, contactCredits, profileViews }

/// Says which limit was reached and what lifts it, then offers the plans
/// screen. It never names a price: prices come from the store.
Future<void> showUpsellSheet(BuildContext context, UpsellReason reason) {
  final (IconData icon, String title, String body) = switch (reason) {
    UpsellReason.dailyProposals => (
        Icons.hourglass_bottom_rounded,
        tr('You have sent today\'s proposals'),
        tr('More open tomorrow. A proposal boost adds more for today, and Premium removes the daily limit.'),
      ),
    UpsellReason.pendingLimit => (
        Icons.pending_actions_rounded,
        tr('Too many proposals are waiting'),
        tr('Withdraw one, or wait for an answer. A waiting-limit boost lets more wait at once, and Premium removes the limit.'),
      ),
    UpsellReason.contactCredits => (
        Icons.phone_in_talk_outlined,
        tr('No contact credits left'),
        tr('Your monthly credits return next month. Bought credits never expire, and one comes back if a request is declined or goes unanswered.'),
      ),
    UpsellReason.profileViews => (
        Icons.lock_outline_rounded,
        tr('You have seen your free profiles'),
        tr('A profile pack opens a few more, and Premium opens them all. Proposals you sent and received stay free.'),
      ),
  };
  final GoRouter? router = GoRouter.maybeOf(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (BuildContext sheet) => SafeArea(
      child: Padding(
        key: Key('upsell_${reason.name}'),
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 44, color: AppTheme.goldAccent),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTheme.ts(19, FontWeight.w800, color: AppTheme.slate900),
            ),
            const SizedBox(height: 8),
            Text(body, textAlign: TextAlign.center, style: AppTheme.bodySmall),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('upsell_see_options'),
                onPressed: () {
                  Navigator.of(sheet).pop();
                  router?.push(AppRoutes.plans);
                },
                child: Text(tr('See options')),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(sheet).pop(),
              child: Text(tr('Not now')),
            ),
          ],
        ),
      ),
    ),
  );
}
