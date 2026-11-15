import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:intl/intl.dart';

/// One membership plan as the paywall shows it: what is paid today, what it
/// renews at, and how long each period is. Every price comes from the store;
/// nothing here invents one.
class PlanOption {
  const PlanOption({
    required this.product,
    required this.months,
    required this.price,
    required this.rawPrice,
    required this.regularPrice,
    required this.regularRaw,
    required this.currencyCode,
    required this.currencySymbol,
    this.introPeriods = 0,
  });

  /// What is bought. On Android this carries the offer token of the chosen offer.
  final ProductDetails product;

  /// Length of one billing period in months: a week is 12/52.
  final double months;

  /// Paid for the first period, as the store formats it.
  final String price;
  final double rawPrice;

  /// Paid for every period after any introductory price.
  final String regularPrice;
  final double regularRaw;

  final String currencyCode;
  final String currencySymbol;

  /// How many periods the introductory price lasts. 0 when there is none.
  final int introPeriods;

  String get id => product.id;
  bool get hasIntro => introPeriods > 0 && rawPrice < regularRaw;

  /// The regular price spread over a month, to compare plans fairly.
  double get perMonth => regularRaw / months;

  /// 'week', 'month', '3 months', 'year' and so on.
  String get unit {
    if ((months - 12 / 52).abs() < 0.01) return 'week';
    if ((months - 1).abs() < 0.01) return 'month';
    if ((months - 12).abs() < 0.01) return 'year';
    if (months > 1 && months == months.roundToDouble()) return '${months.round()} months';
    return 'period';
  }

  /// 'Weekly', 'Monthly', 'Quarterly', 'Yearly'.
  String get name {
    if ((months - 12 / 52).abs() < 0.01) return 'Weekly';
    if ((months - 1).abs() < 0.01) return 'Monthly';
    if ((months - 3).abs() < 0.01) return 'Quarterly';
    if ((months - 6).abs() < 0.01) return 'Half-yearly';
    if ((months - 12).abs() < 0.01) return 'Yearly';
    return product.title;
  }

  /// [amount] in this plan's currency, without paise when it is a whole number.
  String money(double amount) {
    final bool whole = (amount - amount.roundToDouble()).abs() < 0.005;
    return NumberFormat.currency(
      locale: currencyCode == 'INR' ? 'en_IN' : 'en_US',
      symbol: currencySymbol,
      decimalDigits: whole ? 0 : 2,
    ).format(amount);
  }
}

/// The membership plans among [products], shortest first, one per plan.
///
/// Google lists a subscription once for its base plan and once for each offer
/// the member may take, such as a lower first month. The lowest price on offer
/// is chosen, because Google only lists offers this member is eligible for.
List<PlanOption> planOptions(List<ProductDetails> products, Set<String> subscriptionIds) {
  final Map<String, PlanOption> best = <String, PlanOption>{};
  for (final ProductDetails p in products) {
    if (!subscriptionIds.contains(p.id)) continue;
    final (String key, PlanOption option) = _optionOf(p);
    final PlanOption? seen = best[key];
    if (seen == null || option.rawPrice < seen.rawPrice) best[key] = option;
  }
  final List<PlanOption> out = best.values.toList()
    ..sort((PlanOption a, PlanOption b) => a.months.compareTo(b.months));
  return out;
}

/// How much less a month [plan] costs than the most expensive plan per month,
/// in whole percent, or 0 when the difference is too small to mention.
int savingPercent(PlanOption plan, List<PlanOption> all) {
  if (all.length < 2) return 0;
  final double dearest = all.map((PlanOption o) => o.perMonth).reduce((double a, double b) => a > b ? a : b);
  if (dearest <= 0) return 0;
  final int percent = ((1 - plan.perMonth / dearest) * 100).floor();
  return percent >= 5 ? percent : 0;
}

/// The plan cheapest per month, when there is a real choice. Null otherwise.
PlanOption? bestValue(List<PlanOption> all) {
  if (all.length < 2) return null;
  final PlanOption cheapest = all.reduce((PlanOption a, PlanOption b) => a.perMonth <= b.perMonth ? a : b);
  return savingPercent(cheapest, all) > 0 ? cheapest : null;
}

(String, PlanOption) _optionOf(ProductDetails p) {
  if (p is GooglePlayProductDetails && p.subscriptionIndex != null) {
    final SubscriptionOfferDetailsWrapper offer =
        p.productDetails.subscriptionOfferDetails![p.subscriptionIndex!];
    final List<PricingPhaseWrapper> phases = offer.pricingPhases;
    final PricingPhaseWrapper first = phases.first;
    final PricingPhaseWrapper regular = phases.last;
    final bool intro = phases.length > 1;
    return (
      '${p.id}/${offer.basePlanId}',
      PlanOption(
        product: p,
        months: monthsOf(regular.billingPeriod),
        price: first.formattedPrice,
        rawPrice: first.priceAmountMicros / 1e6,
        regularPrice: regular.formattedPrice,
        regularRaw: regular.priceAmountMicros / 1e6,
        currencyCode: regular.priceCurrencyCode,
        currencySymbol: p.currencySymbol,
        introPeriods: intro ? first.billingCycleCount.clamp(1, 99) : 0,
      ),
    );
  }
  // Another store, or a test: one price, and the length from the product id.
  final String id = p.id.toLowerCase();
  final double months = id.contains('week')
      ? 12 / 52
      : id.contains('quarter')
          ? 3
          : id.contains('year') || id.contains('annual')
              ? 12
              : 1;
  return (
    p.id,
    PlanOption(
      product: p,
      months: months,
      price: p.price,
      rawPrice: p.rawPrice,
      regularPrice: p.price,
      regularRaw: p.rawPrice,
      currencyCode: p.currencyCode,
      currencySymbol: p.currencySymbol,
    ),
  );
}

/// Months in an ISO 8601 period such as P1W, P1M, P3M or P1Y.
double monthsOf(String period) {
  final RegExpMatch? m = RegExp(r'^P(?:(\d+)Y)?(?:(\d+)M)?(?:(\d+)W)?(?:(\d+)D)?$').firstMatch(period);
  if (m == null) return 1;
  int part(int i) => int.tryParse(m.group(i) ?? '') ?? 0;
  final double months = part(1) * 12 + part(2) + part(3) * 12 / 52 + part(4) * 12 / 365;
  return months > 0 ? months : 1;
}
