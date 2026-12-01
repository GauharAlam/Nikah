import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:nikah_app/services/plan_options.dart';

ProductDetails _plain(String id, double price) => ProductDetails(
      id: id, title: id, description: '', price: '₹$price', rawPrice: price, currencyCode: 'INR', currencySymbol: '₹',
    );

PricingPhaseWrapper _phase(String period, int rupees, {int cycles = 0, bool forever = true}) => PricingPhaseWrapper(
      billingCycleCount: cycles,
      billingPeriod: period,
      formattedPrice: '₹$rupees.00',
      priceAmountMicros: rupees * 1000000,
      priceCurrencyCode: 'INR',
      recurrenceMode: forever ? RecurrenceMode.infiniteRecurring : RecurrenceMode.finiteRecurring,
    );

/// A Google subscription with a base plan, and optionally a lower first month.
List<GooglePlayProductDetails> _google(String id, String period, int price, {int? intro}) {
  return GooglePlayProductDetails.fromProductDetails(ProductDetailsWrapper(
    description: '',
    name: id,
    productId: id,
    productType: ProductType.subs,
    title: id,
    subscriptionOfferDetails: <SubscriptionOfferDetailsWrapper>[
      SubscriptionOfferDetailsWrapper(
        basePlanId: 'base', offerTags: const <String>[], offerIdToken: 'base-token',
        pricingPhases: <PricingPhaseWrapper>[_phase(period, price)],
      ),
      if (intro != null)
        SubscriptionOfferDetailsWrapper(
          basePlanId: 'base', offerId: 'intro', offerTags: const <String>[], offerIdToken: 'intro-token',
          pricingPhases: <PricingPhaseWrapper>[_phase(period, intro, cycles: 1, forever: false), _phase(period, price)],
        ),
    ],
  ));
}

void main() {
  const Set<String> subs = <String>{'nikah_weekly', 'nikah_monthly', 'nikah_quarterly'};

  test('reads billing periods', () {
    expect(monthsOf('P1M'), 1);
    expect(monthsOf('P3M'), 3);
    expect(monthsOf('P1Y'), 12);
    expect(monthsOf('P1W'), closeTo(12 / 52, 1e-9));
    expect(monthsOf('nonsense'), 1);
  });

  test('one option per plan, shortest first, extras left out', () {
    final List<PlanOption> plans = planOptions(<ProductDetails>[
      _plain('nikah_quarterly', 2700), _plain('nikah_credits_small', 99), _plain('nikah_weekly', 300), _plain('nikah_monthly', 1000),
    ], subs);
    expect(plans.map((PlanOption p) => p.id), <String>['nikah_weekly', 'nikah_monthly', 'nikah_quarterly']);
    expect(plans.map((PlanOption p) => p.name), <String>['Weekly', 'Monthly', 'Quarterly']);
    expect(plans.map((PlanOption p) => p.unit), <String>['week', 'month', '3 months']);
  });

  test('savings compare the regular price a month, and are never invented', () {
    final List<PlanOption> plans = planOptions(<ProductDetails>[
      _plain('nikah_weekly', 300), _plain('nikah_monthly', 1000), _plain('nikah_quarterly', 2700),
    ], subs);
    expect(savingPercent(plans[0], plans), 0);
    expect(savingPercent(plans[1], plans), 23);
    expect(savingPercent(plans[2], plans), 30);
    expect(bestValue(plans)!.id, 'nikah_quarterly');
    expect(plans[2].money(plans[2].perMonth), '₹900');

    final List<PlanOption> one = planOptions(<ProductDetails>[_plain('nikah_monthly', 1000)], subs);
    expect(savingPercent(one.single, one), 0);
    expect(bestValue(one), isNull);
  });

  test('a Google intro offer is chosen, and shows what it renews at', () {
    final List<PlanOption> plans = planOptions(<ProductDetails>[
      ..._google('nikah_monthly', 'P1M', 2500, intro: 1875),
      ..._google('nikah_weekly', 'P1W', 990),
    ], subs);
    final PlanOption monthly = plans.firstWhere((PlanOption p) => p.id == 'nikah_monthly');
    expect(monthly.price, '₹1875.00');
    expect(monthly.regularPrice, '₹2500.00');
    expect(monthly.hasIntro, isTrue);
    expect(monthly.introPeriods, 1);
    // The offer token of the intro offer is what gets bought.
    expect((monthly.product as GooglePlayProductDetails).offerToken, 'intro-token');
    // Savings use the regular price, so an intro offer cannot inflate them.
    expect(monthly.perMonth, 2500);

    final PlanOption weekly = plans.firstWhere((PlanOption p) => p.id == 'nikah_weekly');
    expect(weekly.hasIntro, isFalse);
    expect(weekly.months, closeTo(12 / 52, 1e-9));
  });
}
