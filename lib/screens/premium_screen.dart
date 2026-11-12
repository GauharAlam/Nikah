// Premium tab — white plan card with the AVAILABLE credits
// panel, WHAT'S INCLUDED checklist and WHY UPGRADE section.
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_banners.dart';
import '../widgets/app_buttons.dart';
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
          const SizedBox(height: 22),

          // ── Why upgrade ─────────────────────────────────────────────────
          Center(
            child: Text(
              tr('WHY UPGRADE'),
              style: AppTheme.ts(
                10.5,
                FontWeight.w800,
                color: AppTheme.green,
              ).copyWith(letterSpacing: 1.4),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            tr('See more. Decide sooner.'),
            textAlign: TextAlign.center,
            style: AppTheme.ts(21, FontWeight.w800, color: AppTheme.slate900),
          ),
          const SizedBox(height: 8),
          Text(
            tr('Upgrade to see every profile and send as many proposals as you '
            'need each day.'),
            textAlign: TextAlign.center,
            style: AppTheme.ts(
              12.5,
              FontWeight.w500,
              color: AppTheme.slate500,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: tr('Compare Plans'),
            icon: Icons.workspace_premium_outlined,
            onPressed: () => context.push(AppRoutes.plans),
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
