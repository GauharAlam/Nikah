import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_router.dart';
import '../config/app_config.dart';
import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_brand.dart';
import '../widgets/arch.dart';
import '../widgets/picker_sheets.dart';
import 'welcome_screen.dart';

/// First screen: is the person new, or coming back? How they sign in is asked
/// on the next page, the same way for both.
class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  Widget _authButton({
    required Key key,
    required String label,
    required VoidCallback onPressed,
    bool secondary = false,
  }) {
    final Color ink = secondary ? Colors.white : AppTheme.slate900;
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: FilledButton(
        key: key,
        style: FilledButton.styleFrom(
          backgroundColor: secondary ? Colors.transparent : Colors.white,
          foregroundColor: ink,
          shape: StadiumBorder(
            side: secondary ? BorderSide(color: Colors.white.withValues(alpha: 0.5)) : BorderSide.none,
          ),
        ),
        onPressed: onPressed,
        child: Text(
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
                            const SizedBox(height: 18),
                            const Spacer(flex: 3),
                            Text(
                              tr('A private, reviewed place to meet for nikah'),
                              textAlign: TextAlign.center,
                              style: AppTheme.serif(28, color: Colors.white, height: 1.2),
                            ),
                            const SizedBox(height: 28),
                            _authButton(
                              key: const Key('landing_join'),
                              label: tr('Create account'),
                              onPressed: () => context.push(AppRoutes.emailJoin),
                            ),
                            const SizedBox(height: 12),
                            _authButton(
                              key: const Key('landing_sign_in'),
                              label: tr('Sign in'),
                              secondary: true,
                              onPressed: () => context.push(AppRoutes.emailSignIn),
                            ),
                            const SizedBox(height: 22),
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
