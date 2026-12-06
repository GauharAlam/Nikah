import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_router.dart';
import '../config/app_config.dart';
import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_brand.dart';
import '../widgets/arch.dart';
import '../widgets/app_snacks.dart';
import '../widgets/picker_sheets.dart';
import 'welcome_screen.dart';

/// First screen: sign in with phone or Google.
class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  bool _busy = false;

  Future<void> _google() async {
    setState(() => _busy = true);
    try {
      await context.read<AppStore>().signInWithGoogle();
    } on BackendException catch (e) {
      if (mounted) showAppSnack(context, e.message);
    } on Object {
      if (mounted) showAppSnack(context, 'Google sign-in did not complete.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _authButton({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    bool secondary = false,
  }) {
    final Color ink = secondary ? Colors.white : AppTheme.slate900;
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: FilledButton.icon(
        key: key,
        style: FilledButton.styleFrom(
          backgroundColor: secondary ? Colors.transparent : Colors.white,
          foregroundColor: ink,
          shape: StadiumBorder(
            side: secondary ? BorderSide(color: Colors.white.withValues(alpha: 0.5)) : BorderSide.none,
          ),
        ),
        onPressed: onPressed,
        icon: Icon(icon, size: 22),
        label: Text(
          label,
          style: AppTheme.ts(16, FontWeight.w700, color: ink),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    if (!store.welcomeSeen) return WelcomePages(onDone: store.markWelcomeSeen);
    final TextStyle small = AppTheme.ts(
      12.5,
      FontWeight.w500,
      color: Colors.white70,
    );
    final TextStyle link = small.copyWith(
      color: Colors.white,
      fontWeight: FontWeight.w700,
      decoration: TextDecoration.underline,
      decorationColor: Colors.white,
    );
    return Scaffold(
      backgroundColor: AppTheme.night,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[AppTheme.midnight, AppTheme.night],
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints box) =>
                  SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: IntrinsicHeight(
                        child: Column(
                          children: <Widget>[
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                key: const Key('landing_language'),
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(
                                  Icons.translate_rounded,
                                  size: 18,
                                ),
                                label: Text(store.language.label),
                                onPressed: () => pickLanguage(context),
                              ),
                            ),
                            const Spacer(flex: 2),
                            // The logo inside a gold arch, the shape of the mark.
                            ArchFrame(
                              point: 0.3,
                              borderColor: AppTheme.goldAccent,
                              borderWidth: 1.6,
                              child: Container(
                                width: 132,
                                height: 168,
                                color: AppTheme.night.withValues(alpha: 0.5),
                                alignment: const Alignment(0, 0.35),
                                child: const NikahLogo(size: 92),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              AppBrand.name,
                              style: AppTheme.serif(34, color: AppTheme.gold),
                            ),
                            const SizedBox(height: 6),
                            const StarRule(width: 110),
                            const Spacer(flex: 3),
                            Text(
                              tr('A private, reviewed place to meet for nikah'),
                              textAlign: TextAlign.center,
                              style: AppTheme.serif(28, color: Colors.white, height: 1.2),
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 14,
                              runSpacing: 8,
                              children: <Widget>[
                                _Promise(icon: Icons.lock_outline_rounded, text: tr('Private by default')),
                                _Promise(icon: Icons.school_outlined, text: tr('Educated members')),
                                _Promise(icon: Icons.family_restroom_rounded, text: tr('Family welcome')),
                              ],
                            ),
                            const SizedBox(height: 6),
                            TextButton(
                              key: const Key('how_it_works'),
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => showModalBottomSheet<void>(
                                context: context,
                                isScrollControlled: true,
                                builder: (_) => const _HowItWorks(),
                              ),
                              child: Text(tr('How it works')),
                            ),
                            // Google first: it needs no SMS code, which costs
                            // money for every phone sign-in.
                            _authButton(
                              key: const Key('continue_google'),
                              icon: Icons.g_mobiledata_rounded,
                              label: _busy
                                  ? tr('Signing in…')
                                  : tr('Continue with Google'),
                              onPressed: _busy ? null : _google,
                            ),
                            const SizedBox(height: 12),
                            _authButton(
                              key: const Key('continue_phone'),
                              icon: Icons.phone_outlined,
                              label: tr('Join with phone number'),
                              secondary: true,
                              onPressed: _busy
                                  ? null
                                  : () => context.push(AppRoutes.signIn),
                            ),
                            const SizedBox(height: 4),
                            TextButton(
                              key: const Key('landing_sign_in'),
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.white,
                              ),
                              onPressed: _busy
                                  ? null
                                  : () => context.push(AppRoutes.signIn),
                              child: Text(tr('Already have an account? Sign in')),
                            ),
                            const SizedBox(height: 6),
                            _VerifiedPill(
                              text: store.requireIdProof
                                  ? tr('Every profile is ID checked')
                                  : tr('Every profile is reviewed by a person'),
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              alignment: WrapAlignment.center,
                              children: <Widget>[
                                Text(
                                  tr('By continuing, you agree to our '),
                                  style: small,
                                ),
                                GestureDetector(
                                  onTap: () => unawaited(
                                    launchUrl(Uri.parse(AppConfig.termsUrl)),
                                  ),
                                  child: Text(tr('Terms'), style: link),
                                ),
                                Text(' & ', style: small),
                                GestureDetector(
                                  onTap: () => unawaited(
                                    launchUrl(Uri.parse(AppConfig.privacyUrl)),
                                  ),
                                  child: Text(
                                    tr('Privacy Policy'),
                                    style: link,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                          ],
                        ),
                      ),
                    ),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What the app is, before anyone signs up.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    Widget point(IconData icon, String title, String body) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: AppTheme.brand),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: AppTheme.ts(
                    15,
                    FontWeight.w800,
                    color: AppTheme.slate900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(body, style: AppTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            point(
              Icons.edit_note_rounded,
              tr('Create your profile'),
              tr('Our team checks every profile.'),
            ),
            point(
              Icons.verified_outlined,
              tr('Verified means reviewed'),
              tr(
                'A badge means we looked at the documents sent. It is not a background check or a guarantee.',
              ),
            ),
            point(
              Icons.lock_outline_rounded,
              tr('Private by default'),
              tr(
                'Your number stays hidden until you accept a request. You choose who sees your photos.',
              ),
            ),
            point(
              Icons.groups_outlined,
              tr('Family if you want'),
              tr(
                'Invite family and decide what each person can do. They never see your chats.',
              ),
            ),
            point(
              Icons.favorite_outline_rounded,
              tr('Only mutual interest'),
              tr('A match opens only when both of you say yes.'),
            ),
          ],
        ),
      ),
    );
  }
}

/// One short promise on the first screen.
class _Promise extends StatelessWidget {
  const _Promise({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 16, color: AppTheme.goldAccent),
        const SizedBox(width: 5),
        Text(text, style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.moonlight)),
      ],
    );
  }
}

/// "Every profile is ID checked", with three small faces in front of it.
/// The faces are drawn, never real members.
class _VerifiedPill extends StatelessWidget {
  const _VerifiedPill({required this.text});

  final String text;

  static const List<(Color, IconData)> _faces = <(Color, IconData)>[
    (AppTheme.moonlight, Icons.face_3_rounded),
    (AppTheme.gold, Icons.face_6_rounded),
    (AppTheme.roseSoft, Icons.face_4_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('landing_verified'),
      padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: 28 + 18.0 * (_faces.length - 1),
            height: 28,
            child: Stack(
              children: <Widget>[
                for (int i = 0; i < _faces.length; i++)
                  Positioned(
                    left: 18.0 * i,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: _faces[i].$1,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppTheme.night, width: 2),
                      ),
                      child: Icon(_faces[i].$2, size: 17, color: AppTheme.night),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          const Icon(Icons.verified_rounded, size: 16, color: AppTheme.goldAccent),
          const SizedBox(width: 5),
          Flexible(
            child: Text(text, style: AppTheme.ts(13, FontWeight.w600, color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
