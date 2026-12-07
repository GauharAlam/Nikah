import 'dart:io';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../app_router.dart';
import '../config/app_config.dart';
import '../l10n/app_strings.dart';
import '../models/ward_profile.dart';
import '../providers/app_store.dart';
import '../services/biodata_pdf.dart';
import '../services/profile_strength.dart';
import '../theme/app_theme.dart';
import '../widgets/app_card.dart';
import '../widgets/arch.dart';
import '../widgets/create_profile_gate.dart';
import '../widgets/tab_bar_inset.dart';

/// Me tab: the member's own card, membership, and everything about their
/// profile, family, safety and account, in grouped lists.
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
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 6, 20, 28 + tabBarInset(context)),
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(child: Text(tr('Me'), style: AppTheme.serif(32, color: AppTheme.night, height: 1.15))),
                IconButton(
                  key: const Key('me_notifications'),
                  tooltip: tr('Notifications'),
                  onPressed: () => context.push(AppRoutes.notifications),
                  icon: Badge(
                    isLabelVisible: store.unreadNotificationCount > 0,
                    label: Text('${store.unreadNotificationCount}'),
                    backgroundColor: AppTheme.rose,
                    child: const Icon(Icons.notifications_none_rounded, color: AppTheme.night),
                  ),
                ),
                IconButton(
                  key: const Key('me_settings'),
                  tooltip: tr('Settings'),
                  onPressed: () => context.push(AppRoutes.settings),
                  icon: const Icon(Icons.settings_outlined, color: AppTheme.night),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _OwnCard(
              name: name,
              city: profile.city,
              age: profile.age,
              verified: store.isVerifiedMember,
              photo: profile.photos.isEmpty ? null : profile.photos.first,
              onEdit: () => store.isExplorer ? context.go(AppRoutes.startProfile) : context.push(AppRoutes.editProfile),
            ),
            if (store.isExplorer) ...<Widget>[
              const SizedBox(height: 14),
              CreateProfileBanner(
                title: tr('Finish your profile'),
                body: tr('Photos, proposals, matches and your daily introductions open once your profile is made. It takes about 5 minutes.'),
              ),
            ] else ...<Widget>[
            const SizedBox(height: 14),
            _StrengthCard(store: store),
            const SizedBox(height: 14),
            _MembershipCard(
              premium: store.isPremium,
              until: store.premiumUntil,
              credits: store.contactCredits,
              onTap: () => context.push(AppRoutes.membership),
            ),
            const SizedBox(height: 22),
            _GroupTitle(tr('Your profile')),
            _Group(children: <Widget>[
              _Row(
                icon: Icons.edit_outlined,
                title: tr('Edit Biodata'),
                subtitle: tr('Keep your record fresh'),
                onTap: () => context.push(AppRoutes.editProfile),
              ),
              _Row(
                icon: Icons.mosque_outlined,
                title: tr('Deen and values'),
                subtitle: tr('Prayer, Quran and lifestyle'),
                onTap: () => context.push(AppRoutes.practice),
              ),
              _Row(
                icon: Icons.favorite_border_rounded,
                title: tr('Partner preferences'),
                subtitle: tr('Who you hope to meet'),
                onTap: () => context.push(AppRoutes.partnerPreferences),
              ),
              _Row(
                icon: Icons.verified_user_outlined,
                title: tr('Verification'),
                subtitle: store.isVerifiedMember ? tr('Your documents are checked') : tr('Add your ID and documents'),
                onTap: () => context.push(AppRoutes.verifyProfile),
              ),
              if (AppConfig.guardianFeatures)
                _Row(
                  icon: Icons.shield_outlined,
                  title: 'Wali Hub',
                  subtitle: store.guardian.isVerified ? 'Verified guardian' : tr('Verification pending'),
                  onTap: () => context.push(AppRoutes.waliHub),
                )
              else
                _Row(
                  icon: Icons.phone_outlined,
                  title: tr('Contact details'),
                  subtitle: tr('Number and sharing'),
                  onTap: () => context.push(AppRoutes.contactDetails),
                ),
              _Row(
                key: const Key('open_biodata'),
                icon: Icons.picture_as_pdf_outlined,
                title: tr('Biodata PDF'),
                subtitle: tr('Share with families on WhatsApp'),
                onTap: () => _shareBiodata(context, store),
              ),
            ]),
            const SizedBox(height: 20),
            _GroupTitle(tr('Family')),
            _Group(children: <Widget>[
              _Row(
                key: const Key('open_family_circle'),
                icon: Icons.groups_outlined,
                title: tr('Family Circle'),
                subtitle: tr('Let family give their opinion'),
                onTap: () => context.push(AppRoutes.familyCircle),
              ),
              if (store.invitesEnabled)
                _Row(
                  key: const Key('open_invite'),
                  icon: Icons.card_giftcard_outlined,
                  title: tr('Refer and earn'),
                  subtitle: tr('You and your friend both get credits'),
                  onTap: () => context.push(AppRoutes.invite),
                ),
            ]),
            ],
            const SizedBox(height: 20),
            _GroupTitle(tr('Safety and privacy')),
            _Group(children: <Widget>[
              _Row(
                icon: Icons.health_and_safety_outlined,
                title: tr('Safety Centre'),
                subtitle: tr('Scams to watch for and how to report'),
                onTap: () => context.push(AppRoutes.safety),
              ),
              _Row(
                icon: Icons.lock_outline_rounded,
                title: tr('Privacy & modesty'),
                subtitle: store.privacy('blurPhotos') ? tr('Photo blur is ON') : tr('Photo blur is OFF'),
                onTap: () => context.push(AppRoutes.settings),
              ),
              if (!store.isExplorer)
              _Row(
                key: const Key('open_saved_profiles'),
                icon: Icons.bookmark_border_rounded,
                title: tr('Saved profiles'),
                subtitle: tr('Only you can see this list'),
                onTap: () => context.push(AppRoutes.savedProfiles),
              ),
              _Row(
                icon: Icons.notifications_none_rounded,
                title: tr('Notifications'),
                subtitle: store.unreadNotificationCount > 0
                    ? trArgs('{count} unread updates', <String, Object>{'count': store.unreadNotificationCount})
                    : tr('All caught up, alhamdulillah'),
                onTap: () => context.push(AppRoutes.notifications),
              ),
            ]),
            const SizedBox(height: 20),
            _GroupTitle(tr('Help')),
            _Group(children: <Widget>[
              _Row(
                icon: Icons.info_outline_rounded,
                title: tr('About & Help'),
                subtitle: tr('FAQs and guidelines'),
                onTap: () => context.push(AppRoutes.about),
              ),
              if (store.isReviewer)
                _Row(
                  icon: Icons.fact_check_outlined,
                  title: 'Review queue',
                  subtitle: 'Reviewer tools',
                  onTap: () => context.push(AppRoutes.reviewQueue),
                ),
            ]),
            if (store.isLoggedIn) ...<Widget>[
              const SizedBox(height: 22),
              Center(
                child: TextButton.icon(
                  key: const Key('me_sign_out'),
                  style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
                  onPressed: () => _confirmSignOut(context, store),
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: Text(tr('Sign out')),
                ),
              ),
            ],
          ],
        ),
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
            color: AppTheme.brand,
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

/// The member's own card: photo in the arch, name, place and whether the
/// team has checked them.
class _OwnCard extends StatefulWidget {
  const _OwnCard({
    required this.name,
    required this.city,
    required this.age,
    required this.verified,
    required this.photo,
    required this.onEdit,
  });

  final String name;
  final String city;
  final int? age;
  final bool verified;
  final String? photo;
  final VoidCallback onEdit;

  @override
  State<_OwnCard> createState() => _OwnCardState();
}

class _OwnCardState extends State<_OwnCard> {
  String _url = '';

  @override
  void initState() {
    super.initState();
    final String? stored = widget.photo;
    if (stored != null) _load(stored);
  }

  Future<void> _load(String stored) async {
    try {
      final String url = await context.read<AppStore>().photoSource(stored);
      if (mounted && url.startsWith('http')) setState(() => _url = url);
    } on Object {
      // The initial stands in.
    }
  }

  @override
  Widget build(BuildContext context) {
    final String place = <String>[
      if (widget.city.isNotEmpty) widget.city,
      if (widget.age != null) trArgs('{age} years', <String, Object>{'age': widget.age!}),
    ].join(' · ');
    return Container(
      key: const Key('me_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 84,
            height: 104,
            child: ArchFrame(
              bottomRadius: 14,
              borderColor: AppTheme.goldAccent,
              child: _url.isEmpty
                  ? Container(
                      color: AppTheme.midnight,
                      alignment: const Alignment(0, 0.35),
                      child: Text(
                        widget.name.characters.first.toUpperCase(),
                        style: AppTheme.serif(40, color: AppTheme.gold),
                      ),
                    )
                  : Image.network(_url, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  widget.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.serif(24, color: AppTheme.night, height: 1.1),
                ),
                const SizedBox(height: 4),
                Text(
                  place.isEmpty ? tr('Set your city') : place,
                  style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate500),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Icon(
                      widget.verified ? Icons.verified_rounded : Icons.hourglass_empty_rounded,
                      size: 15,
                      color: widget.verified ? AppTheme.success : AppTheme.goldDeep,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        widget.verified ? tr('Checked by our team') : tr('Verification pending'),
                        style: AppTheme.ts(12, FontWeight.w700,
                            color: widget.verified ? AppTheme.success : AppTheme.goldDeep),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: tr('Edit Biodata'),
            onPressed: widget.onEdit,
            icon: const Icon(Icons.edit_outlined, color: AppTheme.slate500, size: 20),
          ),
        ],
      ),
    );
  }
}

/// Membership on midnight: the plan, the credits, and the way in.
class _MembershipCard extends StatelessWidget {
  const _MembershipCard({required this.premium, required this.until, required this.credits, required this.onTap});

  final bool premium;
  final DateTime? until;
  final int credits;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const Key('me_membership'),
      color: AppTheme.night,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: <Widget>[
              ArchFrame(
                point: 0.3,
                child: Container(
                  width: 40,
                  height: 50,
                  color: AppTheme.goldAccent,
                  alignment: const Alignment(0, 0.4),
                  child: const Icon(Icons.workspace_premium_rounded, size: 22, color: AppTheme.night),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      premium ? tr('Nikah Premium') : tr('Membership'),
                      style: AppTheme.serif(20, color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      premium && until != null
                          ? trArgs('Until {date} · {count} contact credits',
                              <String, Object>{'date': AppStore.fmtDate(until!), 'count': credits})
                          : trArgs('Free plan · {count} contact credits', <String, Object>{'count': credits}),
                      style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.moonlight),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: premium ? Colors.white.withValues(alpha: 0.1) : AppTheme.goldAccent,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  premium ? tr('Manage') : tr('Upgrade'),
                  style: AppTheme.ts(12.5, FontWeight.w800, color: premium ? AppTheme.gold : AppTheme.night),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(text, style: AppTheme.serif(19, color: AppTheme.night)),
    );
  }
}

/// Rows in one white panel, divided by hairlines.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.slate200),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          for (int i = 0; i < children.length; i++) ...<Widget>[
            if (i > 0) const Divider(height: 1, indent: 58, color: AppTheme.slate200),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({super.key, required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(color: AppTheme.brandSoft, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 18, color: AppTheme.brand),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: AppTheme.ts(14, FontWeight.w700, color: AppTheme.slate900)),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppTheme.slate400),
          ],
        ),
      ),
    );
  }
}
