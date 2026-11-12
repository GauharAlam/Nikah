import 'dart:async';

import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../services/purchase_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snacks.dart';
import '../widgets/empty_state.dart';

/// Membership plans, boosts and credit packs, with prices from the store.
class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key});

  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  late final PurchaseService _purchases;
  List<ProductDetails>? _products;

  @override
  void initState() {
    super.initState();
    _purchases = PurchaseService(context.read<AppStore>());
    if (AppConfig.isDemo) {
      _products = const <ProductDetails>[];
      return;
    }
    _purchases.listen(
      onError: (String m) {
        if (mounted) showAppSnack(context, m);
      },
      onDone: () {
        if (mounted) showSuccessSnack(context, tr('Purchase verified.'));
      },
      onPending: () {
        if (mounted) showAppSnack(context, 'Waiting for the store to confirm your payment.');
      },
    );
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final List<ProductDetails> products = await _purchases.loadProducts();
      if (mounted) setState(() => _products = products);
    } on Object {
      if (mounted) setState(() => _products = const <ProductDetails>[]);
    }
  }

  @override
  void dispose() {
    _purchases.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<ProductDetails>? products = _products;
    final List<PurchaseRecord> history = context.watch<AppStore>().purchases;
    return Scaffold(
      backgroundColor: AppTheme.ivoryWarm,
      appBar: AppBar(title: Text(tr('Plans'))),
      body: products == null
          ? const Center(child: CircularProgressIndicator())
          : products.isEmpty
              ? EmptyState(
                  icon: Icons.storefront_outlined,
                  title: tr('Plans are not available'),
                  body: tr('Purchases are not available in this build yet.'),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: <Widget>[
                    const EntitlementCard(),
                    const SizedBox(height: 8),
                    PlanCatalogue(
                      products: products,
                      onBuy: (ProductDetails p) => unawaited(_purchases.buy(p)),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        tr('Subscriptions renew automatically at the price shown until you cancel in your store account, at least 24 hours before the renewal date. Prices are set by the store and include any local tax it applies.'),
                        key: const Key('renewal_terms'),
                        style: AppTheme.bodySmall,
                      ),
                    ),
                    TextButton(
                      onPressed: () => unawaited(_purchases.restore()),
                      child: Text(tr('Restore purchases')),
                    ),
                    if (history.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 12),
                      Text(tr('Purchase history'),
                          style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900)),
                      for (final PurchaseRecord r in history)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(r.productId),
                          subtitle: Text(<String>[
                            AppStore.fmtDate(r.createdAt),
                            if (r.state == 'refunded') tr('Refunded'),
                            if (r.expiresAt != null) '${tr('Until')} ${AppStore.fmtDate(r.expiresAt!)}',
                          ].join(' · ')),
                        ),
                    ],
                  ],
                ),
    );
  }
}

/// What the member holds right now, so a purchase is never a guess.
class EntitlementCard extends StatelessWidget {
  const EntitlementCard({super.key});

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final bool premium = store.isPremium;
    final int? views = store.freeProfilesLeft;
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: <Widget>[
              Expanded(child: Text(label, style: AppTheme.bodySmall)),
              Text(value, style: AppTheme.ts(13.5, FontWeight.w800, color: AppTheme.slate900)),
            ],
          ),
        );
    return Card(
      key: const Key('entitlements'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(tr('What you have now'),
                style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900)),
            row(
              tr('Plan'),
              premium
                  ? '${tr('Premium')} · ${tr('Until')} ${AppStore.fmtDate(store.premiumUntil!)}'
                  : tr('Free plan'),
            ),
            row(tr('Contact Credits'), '${store.contactCredits}'),
            row(
              tr('Proposals left today'),
              premium ? tr('Unlimited') : '${store.proposalsLeft} / ${store.dailyProposalLimit}',
            ),
            row(tr('Proposals that can wait'), premium ? tr('Unlimited') : '${store.pendingLimit}'),
            row(tr('Free profiles left'), premium || views == null ? tr('Unlimited') : '$views'),
          ],
        ),
      ),
    );
  }
}

/// Store products in two groups: memberships, then one-off boosts and credits.
class PlanCatalogue extends StatelessWidget {
  const PlanCatalogue({super.key, required this.products, required this.onBuy});

  final List<ProductDetails> products;
  final ValueChanged<ProductDetails> onBuy;

  /// What a product gives, in our words. The store's own text is the fallback.
  static String? _grants(AppStore store, String id) {
    if (store.subscriptionProductIds.contains(id)) {
      return tr('Every profile, unlimited proposals and all filters while it runs.');
    }
    if (store.creditProductIds.contains(id)) {
      return tr('Contact credits that never expire. One comes back if a request is declined.');
    }
    return switch (store.boostProductKinds[id]) {
      'daily_proposal_boost' => tr('More proposals for today only.'),
      'pending_limit_boost' => tr('Lets more proposals wait for an answer at once.'),
      'profile_views_boost' => tr('Opens more profiles to view.'),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final List<ProductDetails> plans = products
        .where((ProductDetails p) => store.subscriptionProductIds.contains(p.id))
        .toList();
    final List<ProductDetails> extras = products
        .where((ProductDetails p) => !store.subscriptionProductIds.contains(p.id))
        .toList();
    Widget heading(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
          child: Text(text, style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900)),
        );
    Widget tile(ProductDetails p) => Card(
          child: ListTile(
            key: Key('plan_${p.id}'),
            title: Text(p.title),
            subtitle: Text(_grants(store, p.id) ?? p.description),
            trailing: FilledButton(onPressed: () => onBuy(p), child: Text(p.price)),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (plans.isNotEmpty) heading(tr('Membership plans')),
        ...plans.map(tile),
        if (extras.isNotEmpty) heading(tr('Instant boosts and credits')),
        ...extras.map(tile),
      ],
    );
  }
}
