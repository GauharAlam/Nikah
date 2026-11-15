import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_router.dart';
import '../config/app_config.dart';
import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../services/plan_options.dart';
import '../services/purchase_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_brand.dart';
import '../widgets/app_snacks.dart';

/// The Premium paywall: what Premium unlocks, the plans with their store
/// prices, and the one-off extras. Payment goes through Google Play, and the
/// server checks every purchase before anything is granted.
class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key, this.purchases});

  /// Stands in for the store in tests.
  final PurchaseService? purchases;

  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  late final PurchaseService _purchases;
  List<ProductDetails>? _products;
  int? _chosen;
  bool _paying = false;

  @override
  void initState() {
    super.initState();
    // Made here, never lazily: dispose must not look anything up.
    _purchases = widget.purchases ?? PurchaseService(context.read<AppStore>());
    if (widget.purchases == null && AppConfig.isDemo) {
      _products = const <ProductDetails>[];
      return;
    }
    _purchases.listen(
      onError: (String m) {
        if (!mounted) return;
        setState(() => _paying = false);
        showAppSnack(context, tr(m));
      },
      onDone: () {
        if (!mounted) return;
        setState(() => _paying = false);
        showSuccessSnack(context, tr('Purchase verified.'));
      },
      onPending: () {
        if (mounted) showAppSnack(context, tr('Waiting for Google Play to confirm your payment.'));
      },
      onCancel: () {
        if (mounted) setState(() => _paying = false);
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

  Future<void> _buy(ProductDetails product) async {
    setState(() => _paying = true);
    try {
      await _purchases.buy(product);
    } on Object {
      if (!mounted) return;
      setState(() => _paying = false);
      showAppSnack(context, tr('Google Play could not start the payment. Please try again.'));
    }
  }

  void _close() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      GoRouter.maybeOf(context)?.go(AppRoutes.homePremium);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final List<ProductDetails>? products = _products;
    final List<PlanOption> plans =
        products == null ? const <PlanOption>[] : planOptions(products, store.subscriptionProductIds);
    final List<ProductDetails> extras = (products ?? const <ProductDetails>[])
        .where((ProductDetails p) => !store.subscriptionProductIds.contains(p.id))
        .toList();
    final int chosen = (_chosen ?? _defaultPlan(plans)).clamp(0, plans.isEmpty ? 0 : plans.length - 1);
    final List<PurchaseRecord> history = store.purchases;

    final Widget bottom = products == null
        ? const SizedBox(height: 120, child: Center(child: CircularProgressIndicator()))
        : plans.isEmpty
            ? const _Unavailable()
            : _Checkout(
                plans: plans,
                chosen: chosen,
                premium: store.isPremium,
                paying: _paying,
                onChoose: (int i) => setState(() => _chosen = i),
                onBuy: () => unawaited(_buy(plans[chosen].product)),
                onRestore: () => unawaited(_purchases.restore()),
              );

    return Scaffold(
      backgroundColor: AppTheme.canvas,
      bottomNavigationBar: bottom,
      body: Stack(
        children: <Widget>[
          Container(
            height: 360,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[AppTheme.sage.withValues(alpha: 0.55), AppTheme.canvas],
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              children: <Widget>[
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    key: const Key('paywall_close'),
                    tooltip: tr('Close'),
                    onPressed: _close,
                    icon: const Icon(Icons.close_rounded, size: 26, color: AppTheme.slate900),
                  ),
                ),
                const Center(child: _PremiumChip()),
                const SizedBox(height: 14),
                Text(
                  tr('Find your life partner sooner with Premium'),
                  textAlign: TextAlign.center,
                  style: AppTheme.ts(27, FontWeight.w800, color: AppTheme.slate900, height: 1.18),
                ),
                const SizedBox(height: 8),
                Text(
                  tr('Everything you need for a serious nikah search.'),
                  textAlign: TextAlign.center,
                  style: AppTheme.ts(14, FontWeight.w500, color: AppTheme.slate600),
                ),
                const SizedBox(height: 18),
                if (store.isPremium) ...<Widget>[
                  _ActiveBanner(until: store.premiumUntil!),
                  const SizedBox(height: 14),
                ],
                const _CompareCard(),
                if (extras.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 22),
                  Text(tr('Need just a little more?'),
                      style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900)),
                  const SizedBox(height: 2),
                  Text(tr('One-off extras. No subscription.'), style: AppTheme.bodySmall),
                  const SizedBox(height: 6),
                  PlanCatalogue(products: extras, onBuy: (ProductDetails p) => unawaited(_buy(p))),
                ],
                const SizedBox(height: 14),
                const EntitlementCard(),
                if (history.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 18),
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
          ),
        ],
      ),
    );
  }

  /// Monthly when there is one, otherwise the shortest plan.
  static int _defaultPlan(List<PlanOption> plans) {
    final int monthly = plans.indexWhere((PlanOption p) => (p.months - 1).abs() < 0.01);
    return monthly >= 0 ? monthly : 0;
  }
}

class _PremiumChip extends StatelessWidget {
  const _PremiumChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 7, 16, 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppTheme.goldAccent.withValues(alpha: 0.55), width: 1.4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const NikahLogoMark(size: 26),
          const SizedBox(width: 9),
          Text.rich(
            TextSpan(children: <TextSpan>[
              TextSpan(text: '${AppBrand.name} ', style: AppTheme.ts(16, FontWeight.w700, color: AppTheme.slate900)),
              TextSpan(text: tr('Premium'), style: AppTheme.ts(16, FontWeight.w700, color: AppTheme.green)),
            ]),
          ),
        ],
      ),
    );
  }
}

class _ActiveBanner extends StatelessWidget {
  const _ActiveBanner({required this.until});

  final DateTime until;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('paywall_active'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.successBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.sage),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.workspace_premium_rounded, color: AppTheme.goldAccent, size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              trArgs('You are Premium until {date}. Thank you for supporting Nikah.',
                  <String, Object>{'date': AppStore.fmtDate(until)}),
              style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.slate800, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

/// Free against Premium, with this app's real limits.
class _CompareCard extends StatelessWidget {
  const _CompareCard();

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final String credits = trArgs('{count}/month', <String, Object>{'count': store.monthlyCredits});
    final List<(IconData, String, String?, String?)> rows = <(IconData, String, String?, String?)>[
      (Icons.person_search_outlined, tr('Profiles you can open'), '${store.freeProfileAllowance}', tr('All')),
      (Icons.favorite_border_rounded, tr('Proposals a day'), '${store.dailyProposalLimit}', tr('Unlimited')),
      (Icons.hourglass_empty_rounded, tr('Proposals waiting at once'), '${store.pendingLimit}', tr('Unlimited')),
      (Icons.tune_rounded, tr('Education, work and city filters'), null, null),
      (Icons.phone_in_talk_outlined, tr('Contact credits'), credits, credits),
    ];
    final TextStyle head = AppTheme.ts(10.5, FontWeight.w800, color: AppTheme.slate500, letterSpacing: 0.9);
    return Container(
      key: const Key('paywall_compare'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.goldAccent.withValues(alpha: 0.6), width: 1.4),
        boxShadow: <BoxShadow>[
          BoxShadow(color: AppTheme.goldAccent.withValues(alpha: 0.12), blurRadius: 18, offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Divider(color: AppTheme.gold.withValues(alpha: 0.8))),
              const SizedBox(width: 8),
              const Icon(Icons.auto_awesome, size: 16, color: AppTheme.goldAccent),
              const SizedBox(width: 6),
              Flexible(
                flex: 4,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(tr('UNLOCK WITH PREMIUM'),
                      style: AppTheme.ts(12.5, FontWeight.w800, color: AppTheme.goldDeep, letterSpacing: 1.2)),
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.auto_awesome, size: 16, color: AppTheme.goldAccent),
              const SizedBox(width: 8),
              Expanded(child: Divider(color: AppTheme.gold.withValues(alpha: 0.8))),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              const Spacer(),
              SizedBox(width: 62, child: Text(tr('FREE'), textAlign: TextAlign.center, style: head)),
              SizedBox(
                width: 86,
                child: Text(tr('PREMIUM'), textAlign: TextAlign.center, style: head.copyWith(color: AppTheme.green)),
              ),
            ],
          ),
          for (int i = 0; i < rows.length; i++) ...<Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Row(
                children: <Widget>[
                  Icon(rows[i].$1, size: 19, color: AppTheme.slate600),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(rows[i].$2,
                        style: AppTheme.ts(13.5, FontWeight.w600, color: AppTheme.slate800)),
                  ),
                  SizedBox(
                    width: 62,
                    child: rows[i].$3 == null
                        ? const Icon(Icons.close_rounded, size: 17, color: AppTheme.slate400)
                        : Text(rows[i].$3!, textAlign: TextAlign.center,
                            style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.slate500)),
                  ),
                  SizedBox(
                    width: 86,
                    child: rows[i].$4 == null
                        ? const Icon(Icons.check_circle_rounded, size: 19, color: AppTheme.green)
                        : Text(rows[i].$4!, textAlign: TextAlign.center,
                            style: AppTheme.ts(13, FontWeight.w800, color: AppTheme.green)),
                  ),
                ],
              ),
            ),
            if (i < rows.length - 1) const Divider(height: 1, color: AppTheme.slate200),
          ],
        ],
      ),
    );
  }
}

/// The plan cards, the pay button and what renewal means. Stays on screen.
class _Checkout extends StatelessWidget {
  const _Checkout({
    required this.plans,
    required this.chosen,
    required this.premium,
    required this.paying,
    required this.onChoose,
    required this.onBuy,
    required this.onRestore,
  });

  final List<PlanOption> plans;
  final int chosen;
  final bool premium;
  final bool paying;
  final ValueChanged<int> onChoose;
  final VoidCallback onBuy;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final PlanOption plan = plans[chosen];
    final PlanOption? best = bestValue(plans);
    final String unit = tr(plan.unit);
    final String terms = plan.hasIntro
        ? trArgs(
            plan.introPeriods == 1
                ? '{price} for the first {unit}, then {regular}/{unit}. Renews automatically until you cancel in Google Play.'
                : '{price} for the first {count} periods, then {regular}/{unit}. Renews automatically until you cancel in Google Play.',
            <String, Object>{
              'price': plan.price, 'unit': unit, 'regular': plan.regularPrice, 'count': plan.introPeriods,
            },
          )
        : trArgs('Renews automatically at {regular}/{unit} until you cancel in Google Play.',
            <String, Object>{'regular': plan.regularPrice, 'unit': unit});
    final TextStyle linkStyle = AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate700).copyWith(
      decoration: TextDecoration.underline,
      decorationColor: AppTheme.slate500,
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: <BoxShadow>[
          BoxShadow(color: AppTheme.slate900.withValues(alpha: 0.08), blurRadius: 24, offset: const Offset(0, -6)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 22, 14, 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (int i = 0; i < plans.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _PlanCard(
                          plan: plans[i],
                          selected: i == chosen,
                          saving: savingPercent(plans[i], plans),
                          best: identical(plans[i], best),
                          onTap: () => onChoose(i),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (premium)
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: OutlinedButton.icon(
                    key: const Key('paywall_manage'),
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                      side: const BorderSide(color: AppTheme.green, width: 1.5),
                    ),
                    onPressed: () => unawaited(
                      launchUrl(PurchaseService.manageSubscriptions, mode: LaunchMode.externalApplication),
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 19, color: AppTheme.green),
                    label: Text(tr('Change or cancel in Google Play'),
                        style: AppTheme.ts(15, FontWeight.w700, color: AppTheme.green)),
                  ),
                )
              else
                _PayButton(
                  label: trArgs('Get Premium · {price}/{unit}', <String, Object>{'price': plan.price, 'unit': unit}),
                  paying: paying,
                  onPressed: onBuy,
                ),
              const SizedBox(height: 10),
              Text(
                terms,
                key: const Key('renewal_terms'),
                textAlign: TextAlign.center,
                style: AppTheme.ts(11.5, FontWeight.w500, color: AppTheme.slate500, height: 1.4),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  TextButton(
                    key: const Key('paywall_restore'),
                    onPressed: onRestore,
                    child: Text(tr('Restore purchases'), style: linkStyle),
                  ),
                  Text('·', style: AppTheme.bodySmall),
                  TextButton(
                    onPressed: () => unawaited(launchUrl(Uri.parse(AppConfig.termsUrl))),
                    child: Text(tr('Terms'), style: linkStyle),
                  ),
                  Text('·', style: AppTheme.bodySmall),
                  TextButton(
                    onPressed: () => unawaited(launchUrl(Uri.parse(AppConfig.privacyUrl))),
                    child: Text(tr('Privacy'), style: linkStyle),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.selected,
    required this.saving,
    required this.best,
    required this.onTap,
  });

  final PlanOption plan;
  final bool selected;
  final int saving;
  final bool best;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // A first-period discount is the stronger message; otherwise the saving
    // against the dearest plan, then best value.
    final int introOff = plan.hasIntro ? ((1 - plan.rawPrice / plan.regularRaw) * 100).floor() : 0;
    final String? badge = introOff >= 5
        ? trArgs('{percent}% OFF', <String, Object>{'percent': introOff})
        : best
            ? tr('BEST VALUE')
            : saving > 0
                ? trArgs('SAVE {percent}%', <String, Object>{'percent': saving})
                : null;
    final String detail = plan.hasIntro
        ? trArgs('then {price}', <String, Object>{'price': plan.regularPrice})
        : plan.months > 1.01
            ? trArgs('{price}/month', <String, Object>{'price': plan.money(plan.perMonth.roundToDouble())})
            : trArgs('Billed {plan}', <String, Object>{'plan': tr(plan.name.toLowerCase())});

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        Material(
          color: selected ? AppTheme.successBg.withValues(alpha: 0.6) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: selected ? AppTheme.green : AppTheme.slate300, width: selected ? 2 : 1.2),
          ),
          child: InkWell(
            key: Key('plan_${plan.id}'),
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 18, 8, 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(
                    tr(plan.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.ts(14, FontWeight.w700, color: selected ? AppTheme.green : AppTheme.slate700),
                  ),
                  const SizedBox(height: 6),
                  if (plan.hasIntro)
                    Text(
                      plan.regularPrice,
                      style: AppTheme.ts(11.5, FontWeight.w600, color: AppTheme.slate400).copyWith(
                        decoration: TextDecoration.lineThrough,
                        decorationColor: AppTheme.slate400,
                      ),
                    ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      plan.price,
                      style: AppTheme.ts(21, FontWeight.w800, color: AppTheme.slate900),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    detail,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: AppTheme.ts(11, FontWeight.w500, color: AppTheme.slate500),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: 8,
          right: 8,
          child: Icon(
            selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            size: 19,
            color: selected ? AppTheme.green : AppTheme.slate300,
          ),
        ),
        if (badge != null)
          Positioned(
            top: -11,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.goldAccent,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  badge,
                  style: AppTheme.ts(9.5, FontWeight.w800, color: AppTheme.goldInk, letterSpacing: 0.6),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _PayButton extends StatelessWidget {
  const _PayButton({required this.label, required this.paying, required this.onPressed});

  final String label;
  final bool paying;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: !paying,
      child: Material(
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          height: 56,
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: <Color>[AppTheme.emerald, AppTheme.emeraldDeep]),
          ),
          child: InkWell(
            key: const Key('paywall_buy'),
            onTap: paying ? null : onPressed,
            child: Center(
              child: paying
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(tr('Confirming your payment…'),
                                style: AppTheme.ts(15.5, FontWeight.w700, color: Colors.white)),
                          ),
                        ),
                      ],
                    )
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(Icons.diamond_outlined, size: 20, color: AppTheme.gold),
                          const SizedBox(width: 10),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(label, style: AppTheme.ts(17, FontWeight.w800, color: Colors.white)),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown where the plans would be when the store has none to offer: in the
/// demo, and in a build not installed from Google Play.
class _Unavailable extends StatelessWidget {
  const _Unavailable();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('paywall_unavailable'),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: <BoxShadow>[
          BoxShadow(color: AppTheme.slate900.withValues(alpha: 0.08), blurRadius: 24, offset: const Offset(0, -6)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Row(
            children: <Widget>[
              const Icon(Icons.storefront_outlined, size: 30, color: AppTheme.goldAccent),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(tr('Plans are not available'),
                        style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900)),
                    const SizedBox(height: 3),
                    Text(
                      tr('Premium can be bought once this copy of Nikah is installed from Google Play.'),
                      style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500, height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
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

/// One-off boosts and credit packs, each saying what it gives.
class PlanCatalogue extends StatelessWidget {
  const PlanCatalogue({super.key, required this.products, required this.onBuy});

  final List<ProductDetails> products;
  final ValueChanged<ProductDetails> onBuy;

  /// What a product gives, in our words. The store's own text is the fallback.
  static String? _grants(AppStore store, String id) {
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

  static IconData _icon(AppStore store, String id) {
    if (store.creditProductIds.contains(id)) return Icons.phone_in_talk_outlined;
    return switch (store.boostProductKinds[id]) {
      'daily_proposal_boost' => Icons.favorite_border_rounded,
      'pending_limit_boost' => Icons.hourglass_empty_rounded,
      'profile_views_boost' => Icons.person_search_outlined,
      _ => Icons.add_circle_outline_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final ProductDetails p in products.where((ProductDetails p) => !store.subscriptionProductIds.contains(p.id)))
          Container(
            margin: const EdgeInsets.only(top: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.slate200),
            ),
            child: ListTile(
              key: Key('plan_${p.id}'),
              leading: CircleAvatar(
                backgroundColor: AppTheme.successBg,
                child: Icon(_icon(store, p.id), size: 20, color: AppTheme.green),
              ),
              title: Text(p.title, style: AppTheme.ts(14, FontWeight.w700, color: AppTheme.slate900)),
              subtitle: Text(_grants(store, p.id) ?? p.description),
              trailing: FilledButton(onPressed: () => onBuy(p), child: Text(p.price)),
            ),
          ),
      ],
    );
  }
}
