// Credit wallet, inside the Me tab: the credits left this month and bought,
// the Premium bonus, and every credit bought, used or given back.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../models/match_profile.dart';
import '../models/wallet.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/arch.dart';
import '../widgets/tab_bar_inset.dart';

/// The wallet page. Balances come from the server with the history, so the
/// two always agree.
class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  WalletSummary? _wallet;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final AppStore store = context.read<AppStore>();
    try {
      final WalletSummary wallet = await store.walletHistory();
      if (!mounted) return;
      setState(() {
        _wallet = wallet;
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final WalletSummary? wallet = _wallet;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(tr('Credit wallet'))),
      body: wallet == null
          ? Center(
              child: _failed
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(tr('Your wallet could not load.'), style: AppTheme.ts(14, FontWeight.w600, color: AppTheme.slate600)),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          key: const Key('wallet_retry'),
                          onPressed: () {
                            setState(() => _failed = false);
                            _load();
                          },
                          child: Text(tr('Try again')),
                        ),
                      ],
                    )
                  : const CircularProgressIndicator(),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                key: const Key('wallet_list'),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(20, 4, 20, 28 + tabBarInset(context)),
                children: <Widget>[
                  _BalanceHero(wallet: wallet),
                  const SizedBox(height: 14),
                  _PremiumPerk(wallet: wallet),
                  const SizedBox(height: 22),
                  Row(
                    children: <Widget>[
                      Expanded(child: Text(tr('History'), style: AppTheme.serif(21, color: AppTheme.night))),
                      TextButton.icon(
                        key: const Key('wallet_buy'),
                        onPressed: () => context.push(AppRoutes.plans),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text(tr('Buy more')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  _History(entries: wallet.entries),
                  const SizedBox(height: 16),
                  Text(
                    tr('One credit asks someone for their number. It comes back if they decline or do not answer. This month\'s credits are used first and renew on the 1st. Bought credits never expire.'),
                    key: const Key('wallet_rules'),
                    style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500, height: 1.5),
                  ),
                ],
              ),
            ),
    );
  }
}

/// The total, counting up, with this month's and the bought balance below.
class _BalanceHero extends StatelessWidget {
  const _BalanceHero({required this.wallet});

  final WalletSummary wallet;

  @override
  Widget build(BuildContext context) {
    final double usedShare = wallet.allowance == 0 ? 0 : wallet.monthlyLeft / wallet.allowance;
    return Container(
      key: const Key('wallet_hero'),
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      decoration: BoxDecoration(gradient: AppTheme.brandWash, borderRadius: BorderRadius.circular(28)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              ArchFrame(
                point: 0.3,
                borderColor: AppTheme.goldAccent,
                child: Container(
                  width: 44,
                  height: 54,
                  color: AppTheme.midnight,
                  alignment: const Alignment(0, 0.4),
                  child: const Icon(Icons.account_balance_wallet_rounded, color: AppTheme.goldAccent, size: 22),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(tr('Credits you can use'), style: AppTheme.ts(12.5, FontWeight.w700, color: AppTheme.moonlight)),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: wallet.total.toDouble()),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOutCubic,
                      builder: (_, double v, _) => Text(
                        '${v.round()}',
                        key: const Key('wallet_total'),
                        style: AppTheme.serif(46, color: Colors.white, height: 1.05),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const StarRule(width: 140),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _Bucket(
                  key: const Key('wallet_monthly'),
                  label: tr('This month'),
                  value: '${wallet.monthlyLeft} / ${wallet.allowance}',
                  note: tr('Renews on the 1st'),
                  share: usedShare,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Bucket(
                  key: const Key('wallet_bought'),
                  label: tr('Bought'),
                  value: '${wallet.wallet}',
                  note: tr('Never expire'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bucket extends StatelessWidget {
  const _Bucket({super.key, required this.label, required this.value, required this.note, this.share});

  final String label;
  final String value;
  final String note;

  /// How full this month's allowance still is, from 0 to 1.
  final double? share;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: AppTheme.ts(11.5, FontWeight.w700, color: AppTheme.moonlight)),
          const SizedBox(height: 2),
          Text(value, style: AppTheme.ts(20, FontWeight.w800, color: Colors.white)),
          const SizedBox(height: 6),
          if (share != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: share!.clamp(0, 1)),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (_, double v, _) => LinearProgressIndicator(
                  value: v,
                  minHeight: 5,
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.goldAccent),
                ),
              ),
            )
          else
            const SizedBox(height: 5),
          const SizedBox(height: 6),
          Text(note, style: AppTheme.ts(11, FontWeight.w500, color: AppTheme.moonlight.withValues(alpha: 0.85))),
        ],
      ),
    );
  }
}

/// Premium members see their bonus; everyone else sees what Premium adds.
class _PremiumPerk extends StatelessWidget {
  const _PremiumPerk({required this.wallet});

  final WalletSummary wallet;

  @override
  Widget build(BuildContext context) {
    final bool premium = wallet.premium;
    final bool hasBonus = wallet.premiumAllowance > wallet.freeAllowance;
    if (!premium && !hasBonus) return const SizedBox.shrink();
    final String text = premium
        ? (hasBonus
            ? trArgs('Premium bonus: {premium} credits every month instead of {free}.',
                <String, Object>{'premium': wallet.premiumAllowance, 'free': wallet.freeAllowance})
            : tr('Your Premium plan is active.'))
        : trArgs('Premium members get {premium} credits every month instead of {free}.',
            <String, Object>{'premium': wallet.premiumAllowance, 'free': wallet.freeAllowance});
    return Material(
      key: Key(premium ? 'wallet_premium_bonus' : 'wallet_upsell'),
      color: premium ? AppTheme.successBg : AppTheme.ivoryWarm,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: premium ? null : () => context.push(AppRoutes.plans),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: AppTheme.night, borderRadius: BorderRadius.circular(12)),
                child: Icon(
                  premium ? Icons.workspace_premium_rounded : Icons.auto_awesome_rounded,
                  size: 19,
                  color: AppTheme.goldAccent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.slate800, height: 1.4))),
              if (!premium) ...<Widget>[
                const SizedBox(width: 8),
                Text(tr('See plans'), style: AppTheme.ts(12.5, FontWeight.w800, color: AppTheme.brand)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Every credit, newest first.
class _History extends StatelessWidget {
  const _History({required this.entries});

  final List<WalletEntry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Container(
        key: const Key('wallet_empty'),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.slate200),
        ),
        child: Row(
          children: <Widget>[
            const Icon(Icons.receipt_long_outlined, color: AppTheme.slate400),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                tr('No credits used yet. When you ask someone for their number, it shows here.'),
                style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate600, height: 1.4),
              ),
            ),
          ],
        ),
      );
    }
    // Names fill in as the profiles arrive.
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.discovery});
    return Container(
      key: const Key('wallet_history'),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.slate200),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          for (int i = 0; i < entries.length; i++) ...<Widget>[
            if (i > 0) const Divider(height: 1, indent: 58, color: AppTheme.slate200),
            _EntryRow(key: Key('wallet_entry_$i'), entry: entries[i], store: store),
          ],
        ],
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({super.key, required this.entry, required this.store});

  final WalletEntry entry;
  final AppStore store;

  String _name() {
    final String? id = entry.otherId;
    if (id == null) return tr('a member');
    final MatchProfile p = store.profileById(id);
    return p.name.isEmpty ? tr('a member') : p.name;
  }

  @override
  Widget build(BuildContext context) {
    final (IconData icon, String title) = switch (entry.kind) {
      WalletEntryKind.bought => (Icons.shopping_bag_outlined, tr('Credits bought')),
      WalletEntryKind.storeRefund => (Icons.undo_rounded, tr('Purchase refunded')),
      WalletEntryKind.teamGift => (Icons.redeem_outlined, tr('Gift from the Nikah team')),
      WalletEntryKind.inviteReward => (Icons.card_giftcard_outlined, tr('A friend joined with your invite')),
      WalletEntryKind.inviteWelcome => (Icons.waving_hand_outlined, tr('Welcome credit from an invite')),
      WalletEntryKind.contactRequest =>
        (Icons.phone_forwarded_outlined, trArgs('Asked {name} for their number', <String, Object>{'name': _name()})),
      WalletEntryKind.contactRefund =>
        (Icons.replay_rounded, trArgs('Credit back: {name} did not share', <String, Object>{'name': _name()})),
    };
    final bool plus = entry.delta > 0;
    final String when = DateFormat('d MMM yyyy').format(entry.at);
    final String bucket = entry.fromMonthly ? tr('This month\'s credits') : tr('Bought credits');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: plus ? AppTheme.brandSoft : AppTheme.slate100,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: plus ? AppTheme.brand : AppTheme.slate600),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: AppTheme.ts(13.5, FontWeight.w700, color: AppTheme.slate900)),
                const SizedBox(height: 1),
                Text('$when · $bucket', style: AppTheme.ts(11.5, FontWeight.w500, color: AppTheme.slate500)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            plus ? '+${entry.delta}' : '${entry.delta}',
            style: AppTheme.ts(15, FontWeight.w800, color: plus ? AppTheme.success : AppTheme.slate700),
          ),
        ],
      ),
    );
  }
}
