// Membership, inside the Me tab: what Premium opens, the member's contact
// credits, and today's limits. Buying happens on the plans screen.
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/arch.dart';
import '../widgets/tab_bar_inset.dart';

/// The membership page.
class PremiumScreen extends StatelessWidget {
  const PremiumScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{
      StoreArea.session, StoreArea.connections, StoreArea.discovery,
    });
    final bool premium = store.isPremium;
    final int? views = store.freeProfilesLeft;

    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(tr('Membership'))),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 28 + tabBarInset(context)),
        children: <Widget>[
          _MembershipHero(premium: premium, until: store.premiumUntil),
          const SizedBox(height: 22),
          Text(tr('Contact credits'), style: AppTheme.serif(21, color: AppTheme.night)),
          const SizedBox(height: 8),
          _CreditsCard(
            credits: store.contactCredits,
            bought: store.purchasedCredits,
            monthly: store.monthlyCredits,
          ),
          const SizedBox(height: 22),
          Text(tr('Today'), style: AppTheme.serif(21, color: AppTheme.night)),
          const SizedBox(height: 8),
          Container(
            key: const Key('membership_limits'),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.slate200),
            ),
            child: Column(
              children: <Widget>[
                _LimitRow(
                  icon: Icons.favorite_border_rounded,
                  label: tr('Proposals left today'),
                  value: premium ? tr('Unlimited') : '${store.proposalsLeft} / ${store.dailyProposalLimit}',
                ),
                const Divider(height: 1),
                _LimitRow(
                  icon: Icons.hourglass_empty_rounded,
                  label: tr('Proposals that can wait'),
                  value: premium ? tr('Unlimited') : '${store.pendingLimit}',
                ),
                const Divider(height: 1),
                _LimitRow(
                  icon: Icons.person_search_outlined,
                  label: tr('Free profiles left'),
                  value: premium || views == null ? tr('Unlimited') : '$views / ${store.freeProfileAllowance}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: TextButton.icon(
              key: const Key('membership_history'),
              onPressed: () => context.push(AppRoutes.plans),
              icon: const Icon(Icons.receipt_long_outlined, size: 18),
              label: Text(tr('Purchase history')),
            ),
          ),
        ],
      ),
    );
  }
}

/// Midnight panel with a gold arch: what Premium opens, or until when it runs.
class _MembershipHero extends StatelessWidget {
  const _MembershipHero({required this.premium, required this.until});

  final bool premium;
  final DateTime? until;

  @override
  Widget build(BuildContext context) {
    final List<(IconData, String, String)> perks = <(IconData, String, String)>[
      (Icons.person_search_outlined, tr('Every profile'), tr('Open every profile that fits you, not just the free ones.')),
      (Icons.favorite_border_rounded, tr('Unlimited proposals'), tr('No daily limit, and no cap on proposals waiting.')),
      (Icons.tune_rounded, tr('Premium filters'), tr('Search by education, work, city and country.')),
      (Icons.visibility_outlined, tr('See who visited you'), tr('The name and profile of everyone who opened yours.')),
    ];
    return Container(
      key: const Key('membership_hero'),
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      decoration: BoxDecoration(
        gradient: AppTheme.brandWash,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              ArchFrame(
                point: 0.3,
                borderColor: AppTheme.goldAccent,
                child: Container(
                  width: 48,
                  height: 60,
                  color: AppTheme.midnight,
                  alignment: const Alignment(0, 0.4),
                  child: const Icon(Icons.workspace_premium_rounded, color: AppTheme.goldAccent, size: 24),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(tr('Nikah Premium'), style: AppTheme.serif(26, color: Colors.white)),
                    const SizedBox(height: 2),
                    Text(
                      premium && until != null
                          ? trArgs('Active until {date}', <String, Object>{'date': AppStore.fmtDate(until!)})
                          : tr('You are on the free plan'),
                      style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.moonlight),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const StarRule(width: 140),
          const SizedBox(height: 12),
          for (final (IconData icon, String title, String detail) in perks)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(premium ? Icons.check_circle_rounded : icon, size: 20, color: AppTheme.goldAccent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(title, style: AppTheme.ts(14, FontWeight.w700, color: Colors.white)),
                        const SizedBox(height: 1),
                        Text(detail, style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.moonlight, height: 1.4)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('membership_plans'),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.goldAccent,
                foregroundColor: AppTheme.night,
                minimumSize: const Size(0, 50),
                shape: const StadiumBorder(),
                textStyle: AppTheme.ts(15, FontWeight.w800),
              ),
              onPressed: () => context.push(AppRoutes.plans),
              child: Text(premium ? tr('See your plan') : tr('See plans')),
            ),
          ),
          if (!premium) ...<Widget>[
            const SizedBox(height: 10),
            Center(
              child: Text(
                tr('Paid securely through Google Play. Cancel any time.'),
                style: AppTheme.ts(11.5, FontWeight.w500, color: AppTheme.moonlight.withValues(alpha: 0.8)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The credits left, where they came from, and how they work.
class _CreditsCard extends StatelessWidget {
  const _CreditsCard({required this.credits, required this.bought, required this.monthly});

  final int credits;
  final int bought;
  final int monthly;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('membership_credits'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text('$credits', style: AppTheme.serif(44, color: AppTheme.night, height: 1)),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text(
                    bought > 0
                        ? trArgs('{monthly} from this month, {bought} bought',
                            <String, Object>{'monthly': credits - bought, 'bought': bought})
                        : trArgs('left of {total} this month', <String, Object>{'total': monthly}),
                    style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate500),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            tr('One credit asks someone for their number. It comes back if they decline or do not answer. Bought credits never expire.'),
            style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate600, height: 1.45),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: <Widget>[
              FilledButton.tonalIcon(
                key: const Key('membership_wallet'),
                onPressed: () => context.push(AppRoutes.wallet),
                icon: const Icon(Icons.account_balance_wallet_outlined, size: 18),
                label: Text(tr('Open wallet')),
              ),
              OutlinedButton.icon(
                key: const Key('membership_buy_credits'),
                onPressed: () => context.push(AppRoutes.plans),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(tr('Buy more')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LimitRow extends StatelessWidget {
  const _LimitRow({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: AppTheme.slate500),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: AppTheme.ts(13.5, FontWeight.w600, color: AppTheme.slate700))),
          Text(value, style: AppTheme.ts(13.5, FontWeight.w800, color: AppTheme.night)),
        ],
      ),
    );
  }
}
