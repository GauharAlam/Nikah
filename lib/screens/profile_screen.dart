import 'dart:io';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../app_router.dart';
import '../config/app_config.dart';
import '../l10n/app_strings.dart';
import '../models/ward_profile.dart';
import '../models/wali.dart';
import '../providers/app_store.dart';
import '../services/biodata_pdf.dart';
import '../services/profile_strength.dart';
import '../theme/app_theme.dart';
import '../widgets/app_banners.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_card.dart';
import '../widgets/app_images.dart';

/// Bottom-nav Profile tab — the ward's own biodata hub with quick
/// actions to edit, guardian surfaces and account controls.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{
      StoreArea.profile, StoreArea.session, StoreArea.inbox, StoreArea.settings, StoreArea.family,
    });
    final WardProfile profile = store.profile ?? const WardProfile();
    final String name = profile.displayName.isEmpty ? tr('Member') : profile.displayName;
    return Scaffold(
      backgroundColor: AppTheme.canvas,
      body: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          _ProfileHeader(
            name: name,
            city: profile.city.isEmpty ? tr('Set your city') : profile.city,
            age: profile.age,
            verified: store.isVerifiedMember,
            initials: _initials(name),
            unread: store.unreadNotificationCount,
            onSettings: () => context.push(AppRoutes.settings),
            onNotifications: () => context.push(AppRoutes.notifications),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.edit_outlined,
                        title: tr('Edit Biodata'),
                        subtitle: tr('Keep your record fresh'),
                        onTap: () => context.push(AppRoutes.editProfile),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.tune_rounded,
                        title: tr('Preferences'),
                        subtitle: tr('Privacy & settings'),
                        onTap: () => context.push(AppRoutes.settings),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: AppConfig.guardianFeatures
                          ? _QuickAction(
                              icon: Icons.shield_outlined,
                              title: 'Wali Hub',
                              subtitle: store.guardian.isVerified
                                  ? 'Verified guardian'
                                  : tr('Verification pending'),
                              onTap: () => context.push(AppRoutes.waliHub),
                            )
                          : _QuickAction(
                              icon: Icons.phone_outlined,
                              title: tr('Contact details'),
                              subtitle: tr('Number and sharing'),
                              onTap: () =>
                                  context.push(AppRoutes.contactDetails),
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.info_outline_rounded,
                        title: tr('About & Help'),
                        subtitle: tr('FAQs and guidelines'),
                        onTap: () => context.push(AppRoutes.about),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                SectionLabel(tr('Biodata')),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 2.4,
                  children: <Widget>[
                    InfoTile(
                      label: tr('City'),
                      value: profile.city.isEmpty ? '—' : profile.city,
                    ),
                    InfoTile(
                      label: tr('Country'),
                      value: profile.country.isEmpty ? '—' : profile.country,
                    ),
                    InfoTile(
                      label: tr('Education'),
                      value: profile.education.isEmpty
                          ? '—'
                          : profile.education,
                    ),
                    InfoTile(
                      label: tr('Profession'),
                      value: profile.profession.isEmpty
                          ? '—'
                          : profile.profession,
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                SectionLabel(tr('Deen snapshot')),
                const SizedBox(height: 10),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _DeenRow(
                          label: tr('Prayer'),
                          value: profile.prayerFrequency.label),
                      _DeenRow(
                          label: 'Qur\'an comfort',
                          value: profile.quranComfort.label),
                      _DeenRow(label: tr('Timeline'), value: profile.timeline),
                      _DeenRow(label: tr('Relocation'), value: profile.relocation),
                      if (profile.halalLifestyle.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: profile.halalLifestyle
                              .map<Widget>((String c) => TagChip(c))
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                _StrengthCard(store: store),
                const SizedBox(height: 10),
                SettingsTile(
                  key: const Key('open_biodata'),
                  icon: Icons.picture_as_pdf_outlined,
                  title: tr('Biodata PDF'),
                  subtitle: tr('Share with families on WhatsApp'),
                  onTap: () => _shareBiodata(context, store),
                ),
                const SizedBox(height: 10),
                SettingsTile(
                  key: const Key('open_family_circle'),
                  icon: Icons.groups_outlined,
                  title: tr('Family Circle'),
                  subtitle: tr('Let family give their opinion'),
                  onTap: () => context.push(AppRoutes.familyCircle),
                ),
                const SizedBox(height: 10),
                SettingsTile(
                  key: const Key('open_invite'),
                  icon: Icons.card_giftcard_outlined,
                  title: tr('Invite and earn'),
                  subtitle: tr('Earn contact credits'),
                  onTap: () => context.push(AppRoutes.invite),
                ),
                const SizedBox(height: 10),
                SettingsTile(
                  icon: Icons.shield_outlined,
                  title: tr('Safety Centre'),
                  subtitle: tr('Scams to watch for and how to report'),
                  onTap: () => context.push(AppRoutes.safety),
                ),
                const SizedBox(height: 10),
                SettingsTile(
                  key: const Key('open_saved_profiles'),
                  icon: Icons.bookmark_border_rounded,
                  title: tr('Saved profiles'),
                  subtitle: tr('Only you can see this list'),
                  onTap: () => context.push(AppRoutes.savedProfiles),
                ),
                const SizedBox(height: 10),
                SettingsTile(
                  icon: Icons.mosque_outlined,
                  title: tr('Deen and values'),
                  subtitle: tr('Prayer, Quran and lifestyle'),
                  onTap: () => context.push(AppRoutes.practice),
                ),
                const SizedBox(height: 10),
                if (store.isReviewer) ...<Widget>[
                  SettingsTile(
                    icon: Icons.fact_check_outlined,
                    title: 'Review queue',
                    subtitle: 'Reviewer tools',
                    onTap: () => context.push(AppRoutes.reviewQueue),
                  ),
                  const SizedBox(height: 10),
                ],
                if (AppConfig.guardianFeatures) const SectionLabel('Guardian oversight'),
                if (AppConfig.guardianFeatures) const SizedBox(height: 10),
                if (AppConfig.guardianFeatures) AppCard(
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppTheme.emeraldDeep,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.verified_user_outlined,
                            size: 20, color: AppTheme.gold),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              store.guardian.name,
                              style: AppTheme.ts(14, FontWeight.w800,
                                  color: AppTheme.slate900),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${store.guardian.relation.label} · '
                              '${store.guardian.phoneCode} '
                              '${store.guardian.phone}',
                              style: AppTheme.ts(12, FontWeight.w500,
                                  color: AppTheme.slate500),
                            ),
                          ],
                        ),
                      ),
                      store.guardian.isVerified
                          ? Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 5),
                              decoration: BoxDecoration(
                                color: AppTheme.successBg,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: AppTheme.success
                                      .withValues(alpha: 0.3),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  const Icon(
                                    Icons.verified_user_outlined,
                                    size: 12,
                                    color: AppTheme.success,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    tr('Verified'),
                                    style: AppTheme.ts(10.5, FontWeight.w700,
                                        color: AppTheme.success),
                                  ),
                                ],
                              ),
                            )
                          : Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppTheme.warningBg,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                tr('Pending'),
                                style: AppTheme.ts(10.5, FontWeight.w700,
                                    color: AppTheme.warning),
                              ),
                            ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                SettingsTile(
                  icon: Icons.notifications_none_rounded,
                  title: tr('Notifications'),
                  subtitle: store.unreadNotificationCount > 0
                      ? trArgs('{count} unread updates', <String, Object>{'count': store.unreadNotificationCount})
                      : tr('All caught up, alhamdulillah'),
                  onTap: () => context.push(AppRoutes.notifications),
                ),
                const SizedBox(height: 10),
                SettingsTile(
                  icon: Icons.lock_outline_rounded,
                  title: tr('Privacy & modesty'),
                  subtitle: store.privacy('blurPhotos')
                      ? 'Photo blur is ON'
                      : 'Photo blur is OFF',
                  onTap: () => context.push(AppRoutes.settings),
                ),
                const SizedBox(height: 22),
                if (store.isLoggedIn) ...<Widget>[
                  SectionLabel(tr('Account')),
                  const SizedBox(height: 10),
                  DangerButton(
                    label: tr('Sign out'),
                    onPressed: () => _confirmSignOut(context, store),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> _shareBiodata(BuildContext context, AppStore store) async {
    final WardProfile? p = store.profile;
    if (p == null) return;
    final bool? withPhone = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr('Include your phone number?')),
        content: Text(tr('Your photo is never added. Anyone you send this to can forward it.')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(tr('No number')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('Add number')),
          ),
        ],
      ),
    );
    if (withPhone == null) return;
    final Directory dir = await getTemporaryDirectory();
    final File file = File('${dir.path}/biodata.pdf');
    await file.writeAsBytes(await BiodataPdf.build(
      p,
      appName: AppBrand.name,
      link: AppConfig.appLink,
      includePhone: withPhone,
    ));
    await SharePlus.instance.share(ShareParams(files: <XFile>[XFile(file.path)]));
  }

  static String _initials(String name) {
    final List<String> parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'A';
    return parts.take(2).map((String p) => p[0]).join().toUpperCase();
  }

  static Future<void> _confirmSignOut(
      BuildContext context, AppStore store) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr('Sign out?')),
        content: Text(
          tr('You can sign back in at any time. Your profile stays saved, ready '
          'when you return.'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(tr('Stay')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('Sign out')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    store.signOut();
  }
}

class _StrengthCard extends StatelessWidget {
  const _StrengthCard({required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final WardProfile? p = store.profile;
    if (p == null) return const SizedBox.shrink();
    final ProfileStrength s = profileStrength(p, store.verificationDocs);
    return AppCard(
      key: const Key('profile_strength'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            trArgs('Profile strength {percent}%', <String, Object>{'percent': s.percent}),
            style: AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.slate900),
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: s.percent / 100,
            minHeight: 7,
            borderRadius: BorderRadius.circular(4),
            color: AppTheme.green,
            backgroundColor: AppTheme.slate200,
          ),
          if (s.nextTip != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(s.nextTip!, style: AppTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.name,
    required this.city,
    required this.age,
    required this.verified,
    required this.initials,
    required this.unread,
    required this.onSettings,
    required this.onNotifications,
  });

  final String name;
  final String city;
  final int? age;
  final bool verified;
  final String initials;
  final int unread;
  final VoidCallback onSettings;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.paddingOf(context).top + 8,
        bottom: 26,
        left: 20,
        right: 20,
      ),
      decoration: const BoxDecoration(
        gradient: AppTheme.brandWash,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              const Spacer(),
              NotificationBell(unread: unread, onTap: onNotifications),
              IconButton(
                tooltip: tr('Settings'),
                onPressed: onSettings,
                icon: const Icon(Icons.settings_outlined,
                    color: Colors.white, size: 23),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                  color: AppTheme.gold.withValues(alpha: 0.7), width: 2),
            ),
            child: AppAvatar(url: '', initials: initials, radius: 42),
          ),
          const SizedBox(height: 12),
          Text(
            name,
            style: AppTheme.ts(20, FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            <String>[
              city,
              if (age != null) trArgs('{age} years', <String, Object>{'age': age!}),
            ].join(' · '),
            style: AppTheme.ts(13, FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.82)),
          ),
          const SizedBox(height: 14),
          verified
              ? const VerifiedBadge()
              : Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.warning.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: AppTheme.gold.withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    tr('Verification pending'),
                    style: AppTheme.ts(11, FontWeight.w700,
                        color: AppTheme.gold),
                  ),
                ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppTheme.emeraldDeep,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: AppTheme.gold),
          ),
          const SizedBox(height: 10),
          Text(title,
              style:
                  AppTheme.ts(13.5, FontWeight.w800, color: AppTheme.slate900)),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style:
                AppTheme.ts(11.5, FontWeight.w500, color: AppTheme.slate500),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _DeenRow extends StatelessWidget {
  const _DeenRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: AppTheme.ts(12.5, FontWeight.w600,
                  color: AppTheme.slate500),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTheme.ts(13, FontWeight.w700,
                  color: AppTheme.slate900),
            ),
          ),
        ],
      ),
    );
  }
}
