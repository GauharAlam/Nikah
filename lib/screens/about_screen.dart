import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../data/logo_credits.dart';
import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';
import '../widgets/app_banners.dart';
import '../widgets/app_brand.dart';
import '../widgets/app_card.dart';
import '../widgets/app_snacks.dart';

/// About & Help: brand story, FAQs, support contacts and legal rows.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  /// Says so when nothing on the phone can open the link.
  Future<void> _open(BuildContext context, Uri target) async {
    final bool opened = await launchUrl(target, mode: LaunchMode.externalApplication)
        .catchError((Object _) => false);
    if (!opened && context.mounted) {
      showAppSnack(context, 'Could not open this. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(tr('About & Help'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 60),
        children: <Widget>[
          const _BrandHero(),
          const SizedBox(height: 22),
          const SectionLabel('Frequently asked'),
          const SizedBox(height: 10),
          const _FaqTile(
            question: 'Can my family see my chats?',
            answer:
                'Only a family member you choose as your trusted guardian or '
                'wali, and only if you turn on Read and write in my chats for '
                'them in Family Circle. The other person is always told, and you '
                'can turn it off at any time. Family never see your documents or '
                'phone number.',
          ),
          const _FaqTile(
            question: 'What does the verified badge mean?',
            answer:
                'Our team looked at the documents the member sent. It is not a '
                'background check, and it does not guarantee who someone is or '
                'their character. Take care when you meet anyone.',
          ),
          const _FaqTile(
            question: 'Who can see my photos and number?',
            answer:
                'You can show photos to everyone or only after you match. Your '
                'number is shared only when you accept a contact request.',
          ),
          const _FaqTile(
            question: 'How do I report a concern?',
            answer:
                'Open the profile or conversation and tap report. Our team '
                'reviews every report, and the other person is not told who '
                'reported. If you are in danger, contact local emergency '
                'services first.',
          ),
          const SizedBox(height: 22),
          const SectionLabel('Reach the support desk'),
          const SizedBox(height: 10),
          SettingsTile(
            key: const Key('about_email_support'),
            icon: Icons.mail_outline_rounded,
            title: tr('Email support'),
            subtitle: AppConfig.supportEmail,
            onTap: () => _open(
              context,
              Uri(scheme: 'mailto', path: AppConfig.supportEmail),
            ),
          ),
          const SizedBox(height: 22),
          const SectionLabel('Legal & guidelines'),
          const SizedBox(height: 10),
          SettingsTile(
            key: const Key('about_privacy'),
            icon: Icons.privacy_tip_outlined,
            title: tr('Privacy Policy'),
            subtitle: tr('How your biodata is protected'),
            onTap: () => _open(context, Uri.parse(AppConfig.privacyUrl)),
          ),
          const SizedBox(height: 10),
          SettingsTile(
            key: const Key('about_terms'),
            icon: Icons.gavel_rounded,
            title: tr('Terms'),
            subtitle: tr('The rules every member agrees to'),
            onTap: () => _open(context, Uri.parse(AppConfig.termsUrl)),
          ),
          if (logoCredits.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            SettingsTile(
              key: const Key('about_logo_credits'),
              icon: Icons.school_outlined,
              title: tr('Logo credits'),
              subtitle: tr('Who made the university logos'),
              onTap: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                backgroundColor: Colors.white,
                builder: (_) => const _LogoCredits(),
              ),
            ),
          ],
          const SizedBox(height: 28),
          Center(
            child: Text(
              tr('In sha Allah — built with adab.'),
              style: AppTheme.ts(12, FontWeight.w600,
                  color: AppTheme.slate400),
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandHero extends StatelessWidget {
  const _BrandHero();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: AppTheme.brandWash,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: <Widget>[
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(
                  color: AppTheme.gold.withValues(alpha: 0.6), width: 1.5),
            ),
            alignment: Alignment.center,
            child: const NikahWordmark(size: 46),
          ),
          const SizedBox(height: 12),
          Text(
            'Nikah',
            style: AppTheme.ts(21, FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            'نكاح',
            style: AppTheme.ts(15, FontWeight.w700,
                color: AppTheme.gold.withValues(alpha: 0.9)),
          ),
          const SizedBox(height: 10),
          Text(
            tr('A private, reviewed place to find a spouse, with your family '
                'involved as far as you choose.'),
            textAlign: TextAlign.center,
            style: AppTheme.ts(12.5, FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.82), height: 1.5),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.25)),
            ),
            child: Text(
              'v${AppConfig.version}',
              style: AppTheme.ts(10.5, FontWeight.w700, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

class _FaqTile extends StatelessWidget {
  const _FaqTile({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: EdgeInsets.zero,
      // Its own Material, so the tap ripple shows on the card's background.
      child: Material(
        type: MaterialType.transparency,
        child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          iconColor: AppTheme.brand,
          collapsedIconColor: AppTheme.slate400,
          title: Text(
            tr(question),
            style:
                AppTheme.ts(13.5, FontWeight.w700, color: AppTheme.slate900),
          ),
          children: <Widget>[
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                tr(answer),
                style: AppTheme.ts(12.5, FontWeight.w500,
                    color: AppTheme.slate600, height: 1.55),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

/// University logos used under licences that ask for credit.
class _LogoCredits extends StatelessWidget {
  const _LogoCredits();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.75,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: <Widget>[
          Text(tr('Logo credits'), style: AppTheme.ts(18, FontWeight.w800, color: AppTheme.slate900)),
          const SizedBox(height: 6),
          Text(
            tr('University logos belong to their institutions and are shown only to say where a member studied. These files come from Wikimedia Commons.'),
            style: AppTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          for (final LogoCredit c in logoCredits)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(c.university, style: AppTheme.ts(14, FontWeight.w700, color: AppTheme.slate900)),
                  Text('${c.author} · ${c.licence}', style: AppTheme.bodySmall),
                  SelectableText(c.source, style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.brand)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
