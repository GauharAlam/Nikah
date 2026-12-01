// What someone looking around before making a profile sees when they try to
// act: why a profile is needed, and the way to make one. What they tried to do
// is remembered and offered again once their profile is live.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import 'arch.dart';

/// Asks them to make their profile. [reason] says what it unlocks.
Future<void> showCreateProfileGate(BuildContext context, {required String reason, PendingIntent? intent}) async {
  final AppStore store = context.read<AppStore>();
  final GoRouter? router = GoRouter.maybeOf(context);
  if (intent != null) unawaited(store.rememberIntent(intent));
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    builder: (BuildContext sheet) => SafeArea(
      child: Padding(
        key: const Key('create_profile_gate'),
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ArchFrame(
              point: 0.3,
              borderColor: AppTheme.goldAccent,
              child: Container(
                width: 52,
                height: 66,
                color: AppTheme.night,
                alignment: const Alignment(0, 0.4),
                child: const Icon(Icons.person_add_alt_1_rounded, color: AppTheme.goldAccent, size: 24),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              tr('Create your profile to continue'),
              textAlign: TextAlign.center,
              style: AppTheme.serif(24, color: AppTheme.night),
            ),
            const SizedBox(height: 6),
            Text(reason, textAlign: TextAlign.center, style: AppTheme.ts(14, FontWeight.w500, color: AppTheme.slate600, height: 1.45)),
            const SizedBox(height: 16),
            for (final (IconData icon, String text) in <(IconData, String)>[
              (Icons.verified_user_outlined, tr('Our team checks every profile, so you only meet real people.')),
              (Icons.visibility_off_outlined, tr('You choose who sees your photos.')),
              (Icons.timer_outlined, tr('It takes about 5 minutes, and you can finish later.')),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: <Widget>[
                    Icon(icon, size: 19, color: AppTheme.success),
                    const SizedBox(width: 10),
                    Expanded(child: Text(text, style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.slate700))),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('gate_create'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: () {
                  Navigator.of(sheet).pop();
                  router?.go(AppRoutes.startProfile);
                },
                child: Text(tr('Create my profile')),
              ),
            ),
            TextButton(
              key: const Key('gate_later'),
              onPressed: () => Navigator.of(sheet).pop(),
              child: Text(tr('Not now')),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A card for tabs that only work with a profile: what the tab will hold, and
/// the way to make one.
class CreateProfileBanner extends StatelessWidget {
  const CreateProfileBanner({super.key, required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('create_profile_banner'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: AppTheme.brandWash, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: AppTheme.serif(22, color: Colors.white)),
          const SizedBox(height: 6),
          Text(body, style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.moonlight, height: 1.45)),
          const SizedBox(height: 14),
          FilledButton(
            key: const Key('banner_create'),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.goldAccent, foregroundColor: AppTheme.night),
            onPressed: () => context.go(AppRoutes.startProfile),
            child: Text(tr('Create my profile')),
          ),
        ],
      ),
    );
  }
}
