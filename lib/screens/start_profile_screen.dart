import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../config/app_config.dart';
import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';

/// Shown after first sign-in, before the profile steps.
class StartProfileScreen extends StatelessWidget {
  const StartProfileScreen({super.key});

  Widget _row(IconData icon, String text) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.slate200),
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 20, color: AppTheme.brand),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text, style: AppTheme.ts(14.5, FontWeight.w600, color: AppTheme.slate900)),
            ),
          ],
        ),
      );

  /// Opened with nothing underneath, so back would close the app. It goes to
  /// Today instead, where a member without a profile can look around.
  void _back(BuildContext context) {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go(AppRoutes.homeDiscovery);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) _back(context);
      },
      child: Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        automaticallyImplyLeading: false,
        leading: BackButton(key: const Key('start_profile_back'), onPressed: () => _back(context)),
      ),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Spacer(),
              Text(
                AppBrand.name,
                textAlign: TextAlign.center,
                style: AppTheme.ts(30, FontWeight.w800, color: AppTheme.brand),
              ),
              const SizedBox(height: 8),
              Text(
                tr('Graduates only  ·  Every profile checked by our team'),
                textAlign: TextAlign.center,
                style: AppTheme.bodySmall,
              ),
              const Spacer(),
              _row(Icons.school_outlined, tr('Profiles from top universities.')),
              _row(Icons.verified_user_outlined, tr('Each profile is manually reviewed.')),
              _row(Icons.tune_rounded, tr('Curated profiles everyday.')),
              const Spacer(flex: 2),
              PrimaryButton(
                key: const Key('start_profile'),
                label: tr('Complete Your Profile'),
                icon: Icons.arrow_forward_rounded,
                onPressed: () => context.go(AppRoutes.onboarding),
              ),
              const SizedBox(height: 10),
              Text(
                tr('Takes a few minutes. Our team checks every profile.'),
                textAlign: TextAlign.center,
                style: AppTheme.bodySmall,
              ),
              TextButton(
                key: const Key('have_family_code'),
                onPressed: () => context.push(AppRoutes.familyView),
                child: Text(tr('I have a family code')),
              ),
              TextButton(
                onPressed: () => context.read<AppStore>().signOut(),
                child: Text(tr('Log out')),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
