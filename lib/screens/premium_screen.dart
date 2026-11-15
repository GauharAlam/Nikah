// Premium tab — the member's own card with what Premium unlocks, then the
// plan card with the AVAILABLE credits panel and WHAT'S INCLUDED checklist.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../models/ward_profile.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_banners.dart';
import '../widgets/app_card.dart';

/// Premium tab of the home shell.
class PremiumScreen extends StatelessWidget {
  const PremiumScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final int credits = store.contactCredits;
    final int total = store.monthlyCredits;

    return Scaffold(
      backgroundColor: AppTheme.ivoryWarm,
      appBar: AppBar(
        backgroundColor: AppTheme.ivoryWarm,
        automaticallyImplyLeading: false,
        actions: <Widget>[
          NotificationBell(
            unread: store.unreadNotificationCount,
            onTap: () => context.push(AppRoutes.notifications),
          ),
          IconButton(
            key: const Key('premium_settings'),
            tooltip: tr('Settings'),
            onPressed: () => context.push(AppRoutes.settings),
            icon: const Icon(Icons.settings_outlined, size: 21),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 26),
        children: <Widget>[
          Text(
            tr('Premium'),
            style: AppTheme.ts(24, FontWeight.w800, color: AppTheme.slate900),
          ),
          const SizedBox(height: 3),
          Text(
            tr('Manage subscription & credits usage'),
            style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate500),
          ),
          const SizedBox(height: 14),
          const _UpgradeHero(),
          const SizedBox(height: 18),

          // ── Plan card: current plan · contact requests · what's included ─
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      tr('CURRENT PLAN'),
                      style: AppTheme.ts(
                        9.5,
                        FontWeight.w800,
                        color: AppTheme.slate500,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Text(
                  store.isPremium ? 'Nikah Premium' : tr('Free plan'),
                  style:
                      AppTheme.ts(21, FontWeight.w800, color: AppTheme.slate900),
                ),
                const SizedBox(height: 3),
                Text(
                  store.isPremium
                      ? 'Renews on ${DateFormat.yMMMd().format(store.premiumUntil!)}'
                      : tr('No subscription active'),
                  style:
                      AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500),
                ),
                const SizedBox(height: 16),
                Divider(
                  height: 1,
                  color: AppTheme.slate200.withValues(alpha: 0.8),
                ),
                const SizedBox(height: 14),

                // Contact requests + AVAILABLE side panel.
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            tr('Contact Requests'),
                            style: AppTheme.ts(
                              15,
                              FontWeight.w800,
                              color: AppTheme.slate900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            tr('Will be used to send contact requests.'),
                            style: AppTheme.ts(
                              11.5,
                              FontWeight.w500,
                              color: AppTheme.slate500,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 10),
                          InkWell(
                            onTap: () => context.push(AppRoutes.plans),
                            borderRadius: BorderRadius.circular(6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const Icon(
                                  Icons.receipt_long_outlined,
                                  size: 14,
                                  color: AppTheme.green,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  tr('Purchase history'),
                                  style: AppTheme.ts(
                                    12,
                                    FontWeight.w700,
                                    color: AppTheme.green,
                                  ).copyWith(
                                    decoration: TextDecoration.underline,
                                    decorationColor: AppTheme.green,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    _AvailablePanel(
                      credits: credits,
                      total: total,
                      bought: store.purchasedCredits,
                      onBuyMore: () => context.push(AppRoutes.plans),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Divider(
                  height: 1,
                  color: AppTheme.slate200.withValues(alpha: 0.8),
                ),
                const SizedBox(height: 14),
                Text(
                  tr('WHAT\'S INCLUDED'),
                  style: AppTheme.ts(
                    9.5,
                    FontWeight.w800,
                    color: AppTheme.slate500,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 10),
                const _CheckRow('Limited profile proposals.'),
                const _CheckRow('Restricted Contact Requests.'),
                if (!store.isPremium)
                  _CheckRow(trArgs('{count} free profiles to view', <String, Object>{'count': store.freeProfileAllowance})),
                const SizedBox(height: 14),

                // Daily quota info tiles.
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _QuotaTile(
                        icon: Icons.favorite_rounded,
                        label: tr('Daily Proposals'),
                        value: store.isPremium
                            ? 'Unlimited'
                            : trArgs('{count} per day', <String, Object>{'count': store.dailyProposalLimit}),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _QuotaTile(
                        icon: Icons.phone_in_talk_outlined,
                        label: tr('Contact Credits'),
                        value: '$total / month',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Mint side panel with the AVAILABLE credits meter and Buy more button.
class _AvailablePanel extends StatelessWidget {
  const _AvailablePanel({
    required this.credits,
    required this.total,
    required this.bought,
    required this.onBuyMore,
  });

  final int credits;
  final int total;

  /// Bought and earned credits within [credits]. They sit on top of the month's allowance.
  final int bought;
  final VoidCallback onBuyMore;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 138,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.successBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.sage.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            tr('AVAILABLE'),
            style: AppTheme.ts(
              8.5,
              FontWeight.w800,
              color: AppTheme.success,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$credits',
            style: AppTheme.ts(30, FontWeight.w800, color: AppTheme.green),
          ),
          Text(
            bought > 0
                ? trArgs('{monthly} this month + {bought} bought',
                    <String, Object>{'monthly': credits - bought, 'bought': bought})
                : trArgs('remaining out of {total}', <String, Object>{'total': total}),
            style: AppTheme.ts(
              10,
              FontWeight.w600,
              color: AppTheme.slate500,
            ),
          ),
          const SizedBox(height: 10),
          Material(
            color: AppTheme.green,
            borderRadius: BorderRadius.circular(11),
            child: InkWell(
              borderRadius: BorderRadius.circular(11),
              onTap: onBuyMore,
              child: SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child:                   Text(
                    tr('Buy more'),
                    textAlign: TextAlign.center,
                    style: AppTheme.ts(
                      11.5,
                      FontWeight.w800,
                      color: Colors.white,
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

/// Green check row of the WHAT'S INCLUDED list.
class _CheckRow extends StatelessWidget {
  const _CheckRow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 20,
            height: 20,
            decoration: const BoxDecoration(
              color: AppTheme.successBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 13,
              color: AppTheme.success,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              tr(text),
              style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate700),
            ),
          ),
        ],
      ),
    );
  }
}

/// Grey tile with the daily quota of proposals / contact credits.
class _QuotaTile extends StatelessWidget {
  const _QuotaTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.slate100,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 13, color: AppTheme.slate600),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  tr(label),
                  style: AppTheme.ts(
                    10.5,
                    FontWeight.w600,
                    color: AppTheme.slate500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            tr(value),
            style: AppTheme.ts(13, FontWeight.w800, color: AppTheme.slate900),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// The member's own card on dark green, with what Premium unlocks and the way
/// to it. A Premium member sees when it renews instead.
class _UpgradeHero extends StatefulWidget {
  const _UpgradeHero();

  @override
  State<_UpgradeHero> createState() => _UpgradeHeroState();
}

class _UpgradeHeroState extends State<_UpgradeHero> {
  String _photo = '';

  @override
  void initState() {
    super.initState();
    final AppStore store = context.read<AppStore>();
    final List<String> photos = store.profile?.photos ?? const <String>[];
    if (photos.isNotEmpty) unawaited(_loadPhoto(store, photos.first));
  }

  Future<void> _loadPhoto(AppStore store, String stored) async {
    try {
      final String url = await store.photoSource(stored);
      if (mounted && url.startsWith('http')) setState(() => _photo = url);
    } on BackendException {
      // The monogram stands in.
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final WardProfile? p = store.profile;
    final bool premium = store.isPremium;
    final String name = (p?.displayName.trim().isNotEmpty ?? false) ? p!.displayName.trim() : tr('You');
    final int? age = p?.age;
    final List<(IconData, String)> facts = <(IconData, String)>[
      if ((p?.profession ?? '').isNotEmpty) (Icons.work_outline_rounded, p!.profession),
      if ((p?.education ?? '').isNotEmpty || (p?.almaMaters.isNotEmpty ?? false))
        (
          Icons.school_outlined,
          <String>[
            if ((p?.education ?? '').isNotEmpty) p!.education,
            if (p?.almaMaters.isNotEmpty ?? false) p!.almaMaters.first,
          ].join(' · '),
        ),
      if ((p?.city ?? '').isNotEmpty) (Icons.location_on_outlined, p!.city),
    ];
    final List<(IconData, String)> perks = <(IconData, String)>[
      (Icons.person_search_outlined, tr('Every profile')),
      (Icons.favorite_border_rounded, tr('Unlimited proposals')),
      (Icons.hourglass_empty_rounded, tr('No waiting limit')),
      (Icons.tune_rounded, tr('Premium filters')),
    ];

    return Container(
      key: const Key('premium_hero'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[AppTheme.emerald, AppTheme.emeraldDeep],
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(color: AppTheme.emeraldDeep.withValues(alpha: 0.25), blurRadius: 22, offset: const Offset(0, 10)),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
      child: Column(
        children: <Widget>[
          // The member's card, framed in gold.
          Container(
            decoration: BoxDecoration(
              color: AppTheme.slate900,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppTheme.goldAccent, width: 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  height: 210,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      if (_photo.isNotEmpty)
                        Image.network(_photo, fit: BoxFit.cover, alignment: const Alignment(0, -0.4),
                            errorBuilder: (_, _, _) => _Monogram(name))
                      else
                        _Monogram(name),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: <double>[0.45, 1],
                            colors: <Color>[Colors.transparent, AppTheme.slate900],
                          ),
                        ),
                      ),
                      if (premium)
                        Positioned(
                          top: 12,
                          right: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppTheme.goldAccent,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const Icon(Icons.workspace_premium_rounded, size: 14, color: AppTheme.goldInk),
                                const SizedBox(width: 4),
                                Text(tr('Premium'),
                                    style: AppTheme.ts(11.5, FontWeight.w800, color: AppTheme.goldInk)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text.rich(
                        TextSpan(children: <TextSpan>[
                          TextSpan(text: name, style: AppTheme.ts(22, FontWeight.w800, color: Colors.white)),
                          if (age != null)
                            TextSpan(text: ', $age', style: AppTheme.ts(22, FontWeight.w800, color: AppTheme.mint)),
                        ]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),
                      for (final (IconData icon, String text) in facts)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Row(
                            children: <Widget>[
                              Icon(icon, size: 15, color: AppTheme.mint),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(text,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.ts(13, FontWeight.w600, color: Colors.white)),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            premium ? tr('Premium is active') : tr('What you get with Premium'),
            style: AppTheme.ts(17, FontWeight.w800, color: AppTheme.gold),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 3.1,
            padding: EdgeInsets.zero,
            children: <Widget>[
              for (final (IconData icon, String label) in perks)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(premium ? Icons.check_rounded : icon, size: 17, color: Colors.white),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.ts(12.5, FontWeight.w600, color: Colors.white, height: 1.2)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            premium
                ? trArgs('Renews on {date}. Change or cancel any time in Google Play.',
                    <String, Object>{'date': DateFormat.yMMMd().format(store.premiumUntil!)})
                : tr('Open every profile that fits you, and send as many proposals as you need.'),
            textAlign: TextAlign.center,
            style: AppTheme.ts(13, FontWeight.w500, color: Colors.white70, height: 1.5),
          ),
          const SizedBox(height: 16),
          Material(
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              height: 54,
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: <Color>[AppTheme.ivoryWarm, AppTheme.gold, AppTheme.goldAccent]),
              ),
              child: InkWell(
                key: const Key('premium_upgrade'),
                onTap: () => context.push(AppRoutes.plans),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 38,
                        height: 38,
                        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                        child: const Icon(Icons.diamond_outlined, size: 20, color: AppTheme.slate900),
                      ),
                      Expanded(
                        child: Text(
                          premium ? tr('See your plan') : tr('Upgrade to Premium'),
                          textAlign: TextAlign.center,
                          style: AppTheme.ts(16.5, FontWeight.w800, color: AppTheme.slate900),
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: AppTheme.slate900),
                      const SizedBox(width: 8),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (!premium) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              tr('Paid securely through Google Play. Cancel any time.'),
              textAlign: TextAlign.center,
              style: AppTheme.ts(11.5, FontWeight.w500, color: Colors.white54),
            ),
          ],
        ],
      ),
    );
  }
}

class _Monogram extends StatelessWidget {
  const _Monogram(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppTheme.emerald,
      child: Center(
        child: Text(
          name.characters.first.toUpperCase(),
          style: AppTheme.ts(72, FontWeight.w800, color: AppTheme.gold),
        ),
      ),
    );
  }
}
