// Screens on the production store with a fake server, so these prove what a
// real member sees, not what the demo simulates.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/data/backend.dart';
import 'package:nikah_app/models/chat_message.dart';
import 'package:nikah_app/models/match_profile.dart';
import 'package:nikah_app/models/meeting.dart';
import 'package:nikah_app/models/nikah_journey.dart';
import 'package:nikah_app/models/notification_item.dart';
import 'package:nikah_app/models/partner_prefs.dart';
import 'package:nikah_app/models/proposal.dart';
import 'package:nikah_app/models/verification_doc.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:nikah_app/services/live_capture.dart';
import 'package:nikah_app/services/purchase_service.dart';
import 'package:nikah_app/screens/community_screen.dart';
import 'package:nikah_app/screens/account_screens.dart';
import 'package:nikah_app/screens/activities_screen.dart';
import 'package:nikah_app/screens/settings_screen.dart';
import 'package:nikah_app/screens/chat_screen.dart';
import 'package:nikah_app/screens/discovery_screen.dart';
import 'package:nikah_app/screens/edit_profile_screen.dart';
import 'package:nikah_app/screens/family_circle_screen.dart';
import 'package:nikah_app/screens/landing_front_screen.dart';
import 'package:nikah_app/screens/match_detail_screen.dart';
import 'package:nikah_app/screens/journey_screen.dart';
import 'package:nikah_app/screens/matches_hub_screen.dart';
import 'package:nikah_app/screens/partner_preferences_screen.dart';
import 'package:nikah_app/screens/phone_signin_screen.dart';
import 'package:nikah_app/screens/plans_screen.dart';
import 'package:nikah_app/screens/profile_screen.dart';
import 'package:nikah_app/screens/quick_start_screen.dart';
import 'package:nikah_app/screens/premium_screen.dart';
import 'package:nikah_app/screens/proposals_screen.dart';
import 'package:nikah_app/screens/review_status_screen.dart';
import 'package:nikah_app/screens/saved_profiles_screen.dart';
import 'package:nikah_app/screens/schedule_meeting_screen.dart';
import 'package:nikah_app/screens/search_screen.dart';
import 'package:nikah_app/screens/verification_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nikah_app/widgets/app_buttons.dart';
import 'package:nikah_app/widgets/chat_ticks.dart';

import '../helpers/fake_backend.dart';
import '../helpers/test_app.dart' show useFakeImageTransport;

void main() {
  late FakeBackend backend;
  late RemoteAppStore store;

  Future<void> signIn(
    WidgetTester tester, {
    AccountState? account,
    bool approved = true,
    Map<String, dynamic>? draft,
    String phone = '+911',
  }) async {
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{AppStore.kWelcomeSeen: true});
      backend = FakeBackend()..draft = draft;
      store = RemoteAppStore(await SharedPreferences.getInstance(), backend);
      backend.auth.add(AuthUser(uid: 'me', isApproved: approved, phone: phone));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      backend.account.add(account ?? const AccountState(stage: ReviewStage.approved));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    addTearDown(store.dispose);
  }

  Future<void> show(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(
      value: store,
      child: MaterialApp(home: screen),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> showRouted(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final GoRouter router = GoRouter(
      initialLocation: '/x',
      routes: <RouteBase>[
        GoRoute(path: '/x', builder: (_, _) => screen),
        GoRoute(path: AppRoutes.verifyPhone, builder: (_, _) => const Scaffold(body: Text('verify screen'))),
        GoRoute(path: AppRoutes.support, builder: (_, GoRouterState s) => Scaffold(body: Text('support: ${s.extra}'))),
      ],
    );
    await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(
      value: store,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }

  group('partner preferences', () {
    testWidgets('shows what was saved, and saves a change at once', (WidgetTester tester) async {
      await signIn(tester, draft: <String, dynamic>{'partnerMinAge': 25, 'partnerMaxAge': 32, 'partnerCaste': 'Syed'});
      await showRouted(tester, const PartnerPreferencesScreen());

      expect(find.text('25-32 years'), findsOneWidget);
      expect(find.text('Syed'), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(const Key('partner_prefs_save')), 200,
          scrollable: find.byType(Scrollable).first);
      expect(tester.widget<PrimaryButton>(find.byKey(const Key('partner_prefs_save'))).onPressed, isNull,
          reason: 'nothing to save yet');
      await Scrollable.ensureVisible(tester.element(find.byKey(const Key('partner_sect_Sunni'))), alignment: 0.5);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('partner_sect_Sunni')));
      await tester.pump();
      await tester.scrollUntilVisible(find.byKey(const Key('partner_caste_strict')), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byKey(const Key('partner_caste_strict')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('partner_prefs_save')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('partner_prefs_save')));
      await tester.pumpAndSettle();

      expect(backend.partnerPrefs, const PartnerPrefs(
        minAge: 25, maxAge: 32, sects: <String>['Sunni'], caste: 'Syed', casteStrict: true,
      ));
      expect(find.textContaining('Preferences saved'), findsOneWidget);
    });

    testWidgets('several states can be chosen, and made the only ones', (WidgetTester tester) async {
      await signIn(tester);
      await showRouted(tester, const PartnerPreferencesScreen());
      expect(find.byKey(const Key('partner_states_strict')), findsNothing, reason: 'no states yet');
      await tester.scrollUntilVisible(find.byKey(const Key('pick_partner_states')), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byKey(const Key('pick_partner_states')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('partner_state_search')), 'del');
      await tester.pump();
      await tester.tap(find.byKey(const Key('partner_state_Delhi')));
      await tester.enterText(find.byKey(const Key('partner_state_search')), 'bih');
      await tester.pump();
      await tester.tap(find.byKey(const Key('partner_state_Bihar')));
      await tester.pump();
      expect(find.text('2/10 selected'), findsOneWidget);
      await tester.tap(find.byKey(const Key('partner_state_done')));
      await tester.pumpAndSettle();
      expect(find.text('Delhi, Bihar'), findsOneWidget);

      await tester.scrollUntilVisible(find.byKey(const Key('partner_states_strict')), 200,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('People from these states come first. Others are still shown.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('partner_states_strict')));
      await tester.pump();
      expect(find.text('Only members from these states will appear.'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('partner_prefs_save')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('partner_prefs_save')));
      await tester.pumpAndSettle();
      expect(backend.partnerPrefs, const PartnerPrefs(states: <String>['Delhi', 'Bihar'], statesStrict: true));
    });

    testWidgets('a refused save says why and keeps the screen open', (WidgetTester tester) async {
      await signIn(tester);
      await showRouted(tester, const PartnerPreferencesScreen());
      await tester.tap(find.byKey(const Key('partner_marital_Divorced')));
      await tester.pump();
      backend.failOn = 'partnerPrefs';
      await tester.scrollUntilVisible(find.byKey(const Key('partner_prefs_save')), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('partner_prefs_save')));
      await tester.pumpAndSettle();
      expect(find.text('refused'), findsOneWidget);
      expect(find.byType(PartnerPreferencesScreen), findsOneWidget);
      expect(store.profile!.partnerPrefs.isEmpty, isTrue);
    });
  });

  group('editing an approved profile', () {
    useFakeImageTransport();

    const Map<String, dynamic> approvedDraft = <String, dynamic>{
      'fullName': 'Ayesha Khan',
      'gender': 'female',
      'maritalStatus': 'Never married',
      'marriageReadiness': 'Ready within 6 months',
      'homeCity': 'Lucknow',
      'homeState': 'Uttar Pradesh',
      'homeCountry': 'India',
      'height': "5' 4\"",
      'almaMaters': <String>['Aligarh Muslim University'],
      'qualification': 'B.Tech / BE',
      'profession': 'Software Engineer / Developer',
      'madhab': 'Hanafi',
      'photos': <String>['photos/me/1.jpg', 'photos/me/2.jpg'],
      'stepVersion': 2,
    };

    testWidgets('shows what onboarding stored, in the same structured fields', (WidgetTester tester) async {
      await signIn(tester, draft: approvedDraft);
      await show(tester, const EditProfileScreen());

      expect(find.byKey(const Key('photo_tile_0')), findsOneWidget);
      expect(find.byKey(const Key('photo_tile_1')), findsOneWidget);
      expect(find.text('United Kingdom'), findsNothing);

      // The list builds lazily, so the later sections are scrolled to.
      for (final String value in <String>[
        'Lucknow, Uttar Pradesh, India', 'Aligarh Muslim University', 'B.Tech / BE', 'Software Engineer / Developer',
      ]) {
        await tester.scrollUntilVisible(find.text(value), 300, scrollable: find.byType(Scrollable).first);
        // The jump needs a frame before the next value is looked for.
        await tester.pump();
        expect(find.text(value), findsOneWidget);
      }
    });

    testWidgets('shows whose profile it is, fixed, with a way to ask our team', (WidgetTester tester) async {
      await signIn(tester, draft: approvedDraft);
      await showRouted(tester, const EditProfileScreen());

      await tester.scrollUntilVisible(find.byKey(const Key('fixed_gender')), 300, scrollable: find.byType(Scrollable).first);
      await tester.pump();
      expect(find.text('Female · Ladki (bride)'), findsOneWidget);
      expect(find.byKey(const Key('gender_Male')), findsNothing, reason: 'it cannot be changed here');

      await tester.tap(find.byKey(const Key('gender_wrong')));
      await tester.pumpAndSettle();
      expect(
        find.text('support: My profile says Female · Ladki (bride), but it should be Male · Ladka (groom). Please change it.'),
        findsOneWidget,
      );
    });

    testWidgets('saves the draft, then sends it for review', (WidgetTester tester) async {
      await signIn(tester, draft: approvedDraft);
      await showRouted(tester, const EditProfileScreen());

      await tester.scrollUntilVisible(find.byKey(const Key('full_name')), 200, scrollable: find.byType(Scrollable).first);
      await tester.pump();
      await tester.enterText(find.byKey(const Key('full_name')), 'Ayesha K');
      await tester.pump();
      await tester.tap(find.byTooltip('Save changes'));
      await tester.pumpAndSettle();

      // The draft must reach the server before it is sent for review.
      expect(backend.calls, containsAllInOrder(<String>['saveDraft', 'submitEdits']));
      expect(backend.savedDraft!['fullName'], 'Ayesha K');
      expect(backend.savedDraft!['homeCountry'], 'India');
      expect(backend.savedDraft!['qualification'], 'B.Tech / BE');
      expect(backend.savedDraft!['almaMaters'], <String>['Aligarh Muslim University']);
      expect(backend.savedDraft!['photos'], <String>['photos/me/1.jpg', 'photos/me/2.jpg']);
      expect(find.textContaining('Sent for review'), findsOneWidget);
    });

    testWidgets('a member from before the school of thought is asked for it on their next edit',
        (WidgetTester tester) async {
      await signIn(tester, draft: Map<String, dynamic>.of(approvedDraft)..remove('madhab'));
      await showRouted(tester, const EditProfileScreen());

      await tester.scrollUntilVisible(find.byKey(const Key('full_name')), 200, scrollable: find.byType(Scrollable).first);
      await tester.pump();
      await tester.enterText(find.byKey(const Key('full_name')), 'Ayesha K');
      await tester.pump();
      await tester.tap(find.byTooltip('Save changes'));
      await tester.pumpAndSettle();
      expect(find.text('Please fill in School of thought.'), findsOneWidget);
      expect(backend.calls, isNot(contains('submitEdits')));

      await tester.scrollUntilVisible(find.byKey(const Key('pick_madhab')), 300, scrollable: find.byType(Scrollable).first);
      await tester.pump();
      await tester.tap(find.byKey(const Key('pick_madhab')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salafi').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Save changes'));
      await tester.pumpAndSettle();
      expect(backend.savedDraft!['madhab'], 'Salafi');
      expect(backend.calls, contains('submitEdits'));
    });

    testWidgets('a refused edit says why and claims nothing', (WidgetTester tester) async {
      await signIn(tester, draft: approvedDraft);
      await showRouted(tester, const EditProfileScreen());

      await tester.scrollUntilVisible(find.byKey(const Key('full_name')), 200, scrollable: find.byType(Scrollable).first);
      await tester.pump();
      await tester.enterText(find.byKey(const Key('full_name')), 'Ayesha K');
      await tester.pump();
      backend.failOn = 'submitEdits';
      await tester.tap(find.byTooltip('Save changes'));
      await tester.pumpAndSettle();

      expect(find.text('refused'), findsOneWidget);
      expect(find.textContaining('Sent for review'), findsNothing);
      expect(find.byType(EditProfileScreen), findsOneWidget);
    });

    testWidgets('the last photo cannot be removed', (WidgetTester tester) async {
      await signIn(tester, draft: <String, dynamic>{
        ...approvedDraft,
        'photos': <String>['photos/me/1.jpg'],
      });
      await show(tester, const EditProfileScreen());

      await tester.tap(find.byTooltip('Remove photo'));
      await tester.pumpAndSettle();

      expect(backend.calls, isNot(contains('deletePhoto')));
      expect(find.byKey(const Key('photo_tile_0')), findsOneWidget);
    });
  });

  group('plans, boosts and limits', () {
    ProductDetails product(String id) => ProductDetails(
          id: id, title: 'Title $id', description: 'Store text', price: '₹${id.length}', rawPrice: 1, currencyCode: 'INR',
        );

    testWidgets('extras say what they give, at the store price', (WidgetTester tester) async {
      await signIn(tester);
      final List<String> bought = <String>[];
      await show(tester, Scaffold(
        body: SingleChildScrollView(
          child: PlanCatalogue(
            products: <ProductDetails>[
              product('nikah_unlock_profile'), product('nikah_monthly'),
              product('nikah_credits_small'), product('nikah_daily_intro_boost'),
            ],
            onBuy: (ProductDetails p) => bought.add(p.id),
          ),
        ),
      ));

      // Memberships belong to the plan cards, never this list.
      expect(find.byKey(const Key('plan_nikah_monthly')), findsNothing);
      for (final String id in <String>['nikah_unlock_profile', 'nikah_credits_small', 'nikah_daily_intro_boost']) {
        expect(find.byKey(Key('plan_$id')), findsOneWidget, reason: id);
      }
      expect(find.text('More proposals for today only.'), findsOneWidget);
      expect(find.text('Opens more profiles to view.'), findsOneWidget);
      await tester.tap(find.text('₹${'nikah_daily_intro_boost'.length}'));
      expect(bought, <String>['nikah_daily_intro_boost']);
    });

    ProductDetails priced(String id, double price) => ProductDetails(
          id: id, title: id, description: '', price: '₹${price.toStringAsFixed(0)}', rawPrice: price,
          currencyCode: 'INR', currencySymbol: '₹',
        );

    testWidgets('the paywall compares real limits, and buys the chosen plan', (WidgetTester tester) async {
      await signIn(tester);
      final _FakePurchases purchases = _FakePurchases(store, <ProductDetails>[
        priced('nikah_quarterly', 2700), priced('nikah_weekly', 300), priced('nikah_monthly', 1000),
        priced('nikah_credits_small', 199),
      ]);
      await show(tester, PlansScreen(purchases: purchases));

      // The comparison uses this app's limits, not anyone else's.
      final Finder compare = find.byKey(const Key('paywall_compare'));
      expect(find.descendant(of: compare, matching: find.text('Proposals a day')), findsOneWidget);
      expect(find.descendant(of: compare, matching: find.text('${store.dailyProposalLimit}')), findsOneWidget);
      expect(find.descendant(of: compare, matching: find.text('Profiles you can open')), findsOneWidget);
      expect(find.descendant(of: compare, matching: find.text('${store.freeProfileAllowance}')), findsWidgets);

      // Shortest first, monthly chosen, and the saving is worked out from store prices.
      final double weekly = tester.getTopLeft(find.byKey(const Key('plan_nikah_weekly'))).dy;
      final double monthly = tester.getTopLeft(find.byKey(const Key('plan_nikah_monthly'))).dy;
      final double quarterly = tester.getTopLeft(find.byKey(const Key('plan_nikah_quarterly'))).dy;
      expect(weekly < monthly && monthly < quarterly, isTrue);
      expect(find.text('Get Premium · ₹1000/month'), findsOneWidget);
      expect(find.text('BEST VALUE'), findsOneWidget);
      expect(find.text('SAVE 23%'), findsOneWidget);
      expect(find.text('₹900/month'), findsOneWidget);
      expect(find.text('Renews automatically at ₹1000/month until you cancel in Google Play.'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('plan_nikah_weekly')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('plan_nikah_weekly')));
      await tester.pump();
      expect(find.text('Get Premium · ₹300/week'), findsOneWidget);
      await tester.tap(find.byKey(const Key('paywall_buy')));
      await tester.pump();
      expect(purchases.bought, <String>['nikah_weekly']);
      expect(find.text('Confirming your payment…'), findsOneWidget);

      // Cancelling in Google Play gives the button back.
      purchases.cancel!();
      await tester.pump();
      expect(find.text('Get Premium · ₹300/week'), findsOneWidget);

      await tester.tap(find.byKey(const Key('paywall_restore')));
      expect(purchases.restored, isTrue);
    });

    testWidgets('a Premium member is sent to Google Play to change plans, not charged twice', (WidgetTester tester) async {
      await signIn(tester, account: AccountState(
        stage: ReviewStage.approved, premiumUntil: DateTime.now().add(const Duration(days: 20)), plan: 'nikah_monthly',
      ));
      await show(tester, PlansScreen(purchases: _FakePurchases(store, <ProductDetails>[priced('nikah_monthly', 1000)])));
      expect(find.byKey(const Key('paywall_active')), findsOneWidget);
      expect(find.byKey(const Key('paywall_manage')), findsOneWidget);
      expect(find.byKey(const Key('paywall_buy')), findsNothing);
    });

    testWidgets('with nothing from the store, the paywall says so instead of a dead button', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, PlansScreen(purchases: _FakePurchases(store, const <ProductDetails>[])));
      expect(find.byKey(const Key('paywall_compare')), findsOneWidget);
      expect(find.byKey(const Key('paywall_unavailable')), findsOneWidget);
      expect(find.byKey(const Key('paywall_buy')), findsNothing);
    });

    testWidgets('membership says what Premium opens and leads to the plans', (WidgetTester tester) async {
      await signIn(tester);
      await showRouted(tester, const PremiumScreen());
      expect(find.byKey(const Key('membership_hero')), findsOneWidget);
      expect(find.text('You are on the free plan'), findsOneWidget);
      expect(find.byKey(const Key('membership_plans')), findsOneWidget);
      expect(find.byKey(const Key('membership_credits')), findsOneWidget);
    });

    testWidgets('the entitlement card shows boosted limits', (WidgetTester tester) async {
      await signIn(tester, account: const AccountState(
        stage: ReviewStage.approved, proposalsSentToday: 5, bonusProposalsToday: 5,
        bonusPendingLimit: 10, monthlyCreditsUsed: 30, purchasedCredits: 3,
      ));
      await show(tester, const Scaffold(body: EntitlementCard()));
      expect(find.text('5 / 10'), findsOneWidget);
      expect(find.text('25'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('Free plan'), findsOneWidget);
    });

    testWidgets('running out of contact credits offers options, and sends nothing', (WidgetTester tester) async {
      await signIn(tester, account: const AccountState(stage: ReviewStage.approved, monthlyCreditsUsed: 30));
      // A number can be asked for only once a proposal is accepted and the chat is open.
      await tester.runAsync(() async {
        backend.matches.add(const <MatchThread>[MatchThread(pairId: 'me_p', otherId: 'p', isOpen: true)]);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await show(tester, const MatchDetailScreen(matchId: 'p'));
      // Mid-screen, clear of the section tabs pinned at the top.
      await Scrollable.ensureVisible(tester.element(find.byKey(const Key('detail_request_contact'))), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('detail_request_contact')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('upsell_contactCredits')), findsOneWidget);
      expect(backend.calls.where((String c) => c.startsWith('requestContact')), isEmpty);
    });

    testWidgets('a number cannot be asked for before a proposal is accepted', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const MatchDetailScreen(matchId: 'p'));
      expect(find.byKey(const Key('detail_request_contact')), findsNothing, reason: 'no proposal yet');
      expect(find.byKey(const Key('detail_incompatible')), findsOneWidget);
    });

    testWidgets('no number is asked for or shared while the chat waits for her wali', (WidgetTester tester) async {
      await signIn(tester);
      Future<void> wait(WaliWait? w) => tester.runAsync(() async {
            backend.matches.add(<MatchThread>[MatchThread(pairId: 'me_p', otherId: 'p', isOpen: true, waliWait: w)]);
            backend.contacts.add(const <ContactRequestRecord>[
              ContactRequestRecord(profileId: 'p', isIncoming: true, status: 'pending'),
            ]);
            await Future<void>.delayed(const Duration(milliseconds: 20));
          });
      await wait(WaliWait.theirs);
      await show(tester, const MatchDetailScreen(matchId: 'p'));
      expect(find.byKey(const Key('detail_contact_wali')), findsOneWidget);
      expect(find.byKey(const Key('detail_request_contact')), findsNothing);
      await wait(null);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('detail_contact_wali')), findsNothing);
      expect(find.byKey(const Key('detail_request_contact')), findsOneWidget);

      // A request from before she took her wali away: it can only be declined.
      await show(tester, const ProposalsScreen());
      final Finder share = find.byKey(const Key('contact_share_p'));
      expect(tester.widget<FilledButton>(share).onPressed, isNotNull);
      await wait(WaliWait.mine);
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(share).onPressed, isNull);
      expect(find.text('Numbers can be shared once her wali has joined.'), findsOneWidget);
    });

    testWidgets('a used-up daily limit offers options; a bought boost lifts it', (WidgetTester tester) async {
      await signIn(tester, account: const AccountState(stage: ReviewStage.approved, proposalsSentToday: 5));
      await show(tester, const MatchDetailScreen(matchId: 'p'));
      await tester.ensureVisible(find.byKey(const Key('detail_intro')));
      await tester.tap(find.byKey(const Key('detail_intro')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('upsell_dailyProposals')), findsOneWidget);
      expect(store.proposalsLeft, 0);

      await tester.runAsync(() async {
        backend.account.add(const AccountState(
          stage: ReviewStage.approved, proposalsSentToday: 5, bonusProposalsToday: 5,
        ));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      expect(store.proposalsLeft, 5);
      expect(store.dailyProposalLimit, 10);
    });
  });

  group('a screen rebuilds only for the areas it shows', () {
    testWidgets('chat activity leaves an inbox-only widget alone', (WidgetTester tester) async {
      await signIn(tester);
      int inboxBuilds = 0;
      int chatBuilds = 0;
      await show(tester, Column(children: <Widget>[
        Builder(builder: (BuildContext context) {
          context.watchStore(const <StoreArea>{StoreArea.inbox});
          inboxBuilds++;
          return const SizedBox();
        }),
        Builder(builder: (BuildContext context) {
          context.watchStore(const <StoreArea>{StoreArea.chat});
          chatBuilds++;
          return const SizedBox();
        }),
      ]));
      final int inboxBefore = inboxBuilds;
      final int chatBefore = chatBuilds;

      await tester.runAsync(() async {
        backend.matches.add(const <MatchThread>[MatchThread(pairId: 'me_p', otherId: 'p', isOpen: true, unread: 1)]);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pump();
      expect(chatBuilds, greaterThan(chatBefore));
      expect(inboxBuilds, inboxBefore, reason: 'a chat update must not rebuild the notifications view');

      // A store-wide change, such as the language, still reaches everyone.
      final int chatMid = chatBuilds;
      store.settingsChanged();
      await tester.pump();
      expect(inboxBuilds, greaterThan(inboxBefore));
      expect(chatBuilds, greaterThan(chatMid));
    });
  });

  group('family meetings', () {
    Future<void> slots(WidgetTester tester, List<MeetingSlot> list) async {
      await tester.runAsync(() async {
        backend.meetingStream.add(list);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pumpAndSettle();
    }

    MeetingSlot slot(String id, {required bool mine, MeetingSlotStatus status = MeetingSlotStatus.proposed}) =>
        MeetingSlot(
          id: id, format: MeetingFormat.video, at: DateTime.now().add(const Duration(days: 2)),
          status: status, proposedByMe: mine,
        );

    testWidgets('the person asked can accept; the answer goes to the server', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const ScheduleMeetingScreen(matchId: 'p'));
      await slots(tester, <MeetingSlot>[slot('m1', mine: false)]);
      expect(find.textContaining('Waiting for your answer'), findsOneWidget);

      await tester.tap(find.byKey(const Key('meeting_accept')));
      await tester.pumpAndSettle();
      expect(backend.calls, contains('respondMeeting:p:m1:accept'));
      expect(find.text('Meeting agreed.'), findsOneWidget);
    });

    testWidgets('a proposer cannot accept their own time, only withdraw it', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const ScheduleMeetingScreen(matchId: 'p'));
      await slots(tester, <MeetingSlot>[slot('m1', mine: true)]);
      expect(find.byKey(const Key('meeting_accept')), findsNothing);
      expect(find.text('Withdraw'), findsOneWidget);

      await tester.tap(find.byKey(const Key('meeting_cancel')));
      await tester.pumpAndSettle();
      expect(backend.calls, contains('respondMeeting:p:m1:cancel'));
    });

    testWidgets('a refusal from the server is shown, and nothing is claimed', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const ScheduleMeetingScreen(matchId: 'p'));
      await slots(tester, <MeetingSlot>[slot('m1', mine: false)]);
      backend.failOn = 'respondMeeting';
      await tester.tap(find.byKey(const Key('meeting_accept')));
      await tester.pumpAndSettle();
      expect(find.text('refused'), findsOneWidget);
      expect(find.text('Meeting agreed.'), findsNothing);
    });

    testWidgets('a number in the notes is refused before anything is sent', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const ScheduleMeetingScreen(matchId: 'p'));
      final Finder page = find.byType(Scrollable).first;
      for (final String field in <String>['meeting_date', 'meeting_time']) {
        await tester.scrollUntilVisible(find.byKey(Key(field)), 200, scrollable: page);
        await tester.tap(find.byKey(Key(field)));
        await tester.pumpAndSettle();
        if (field == 'meeting_date') {
          // Today at this very minute is not in the future.
          await tester.tap(find.byTooltip('Next month'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('15'));
        }
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
      }
      await tester.scrollUntilVisible(find.byKey(const Key('meeting_notes')), 200, scrollable: page);
      await tester.enterText(find.byKey(const Key('meeting_notes')), 'Call me on 98765 43210');
      final Finder send = find.byKey(const ValueKey<String>('submit_meeting'));
      await tester.scrollUntilVisible(send, 200, scrollable: page);
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(find.textContaining('Only one Google Meet link can be written here'), findsOneWidget);
      expect(backend.calls.where((String c) => c.startsWith('proposeMeeting')), isEmpty);

      // The link of the call itself is fine.
      await tester.enterText(find.byKey(const Key('meeting_notes')), 'https://meet.google.com/abc-defg-hij');
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(backend.calls.where((String c) => c.startsWith('proposeMeeting')), hasLength(1));
    });

    testWidgets('an agreed video call opens Google Meet; one still waiting does not', (WidgetTester tester) async {
      MeetingSlot call(String id, MeetingSlotStatus status, {MeetingFormat format = MeetingFormat.video}) => MeetingSlot(
            id: id, format: format, at: DateTime.now().add(const Duration(days: 2)),
            status: status, proposedByMe: false, notes: 'https://meet.google.com/abc-defg-hij',
          );
      await signIn(tester);
      await show(tester, const ScheduleMeetingScreen(matchId: 'p'));
      await slots(tester, <MeetingSlot>[call('m1', MeetingSlotStatus.proposed)]);
      expect(find.byKey(const Key('meeting_join')), findsNothing);
      await slots(tester, <MeetingSlot>[call('m1', MeetingSlotStatus.accepted)]);
      expect(find.byKey(const Key('meeting_join')), findsOneWidget);
      await slots(tester, <MeetingSlot>[slot('m2', mine: true, status: MeetingSlotStatus.accepted)]);
      expect(find.byKey(const Key('meeting_join')), findsNothing, reason: 'no link, no button');
    });

    testWidgets('past and closed times are not listed, and no guardian is promised', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const ScheduleMeetingScreen(matchId: 'p'));
      await slots(tester, <MeetingSlot>[
        slot('gone', mine: false, status: MeetingSlotStatus.declined),
        slot('old', mine: true, status: MeetingSlotStatus.rescheduled),
      ]);
      expect(find.byKey(const Key('meeting_gone')), findsNothing);
      expect(find.byKey(const Key('meeting_old')), findsNothing);
      expect(find.textContaining('Wali'), findsNothing);
      // Nothing can be sent until a date and time are chosen.
      final Finder send = find.byKey(const ValueKey<String>('submit_meeting'));
      await tester.scrollUntilVisible(send, 300, scrollable: find.byType(Scrollable).first);
      expect(tester.widget<PrimaryButton>(send).onPressed, isNull);
    });
  });

  group('saved profiles', () {
    Future<void> saved(WidgetTester tester, List<String> ids) => tester.runAsync(() async {
          backend.bookmarks.add(ids);
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });

    testWidgets('the bookmark follows the server, not the tap', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const MatchDetailScreen(matchId: 'p'));
      await tester.tap(find.byKey(const Key('detail_save')));
      await tester.pumpAndSettle();
      expect(backend.calls, contains('bookmark:p:true'));
      expect(store.isBookmarked('p'), isFalse);

      await saved(tester, <String>['p']);
      await tester.pump();
      expect(store.isBookmarked('p'), isTrue);
    });

    testWidgets('a refused save says why', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const MatchDetailScreen(matchId: 'p'));
      backend.failOn = 'bookmark';
      await tester.tap(find.byKey(const Key('detail_save')));
      await tester.pumpAndSettle();
      expect(find.text('refused'), findsOneWidget);
      expect(find.text('Saved.'), findsNothing);
    });

    testWidgets('the list shows only profiles the server returns', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const SavedProfilesScreen());
      expect(find.text('Nothing saved yet'), findsOneWidget);

      backend.hiddenProfiles.add('gone');
      await saved(tester, <String>['a', 'gone']);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('saved_a')), findsOneWidget);
      expect(find.byKey(const Key('saved_gone')), findsNothing);
    });

    testWidgets('more than a server page of saved profiles still loads', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const SavedProfilesScreen());
      await saved(tester, <String>[for (int i = 0; i < 45; i++) 'p$i']);
      await tester.pumpAndSettle();
      expect(backend.calls.where((String c) => c == 'getProfiles').length, 2);
      expect(store.bookmarkedProfiles, hasLength(45));
    });
  });

  group('withdrawing a proposal', () {
    Proposal sent(ProposalStatus status) => Proposal(
          id: 'p1',
          profileId: 'p',
          direction: ProposalDirection.outgoing,
          status: status,
          createdAt: DateTime(2026),
        );

    Future<void> open(WidgetTester tester, ProposalStatus status) async {
      await signIn(tester);
      await tester.runAsync(() async {
        backend.proposals.add(<Proposal>[sent(status)]);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await show(tester, const Scaffold(body: ProposalsScreen()));
    }

    testWidgets('it reaches the server only after confirming', (WidgetTester tester) async {
      await open(tester, ProposalStatus.pending);
      await tester.tap(find.byKey(const Key('withdraw_proposal_p')));
      await tester.pumpAndSettle();
      expect(backend.calls, isNot(contains('withdraw:p')));

      await tester.tap(find.byKey(const Key('confirm_withdraw')));
      await tester.pumpAndSettle();
      expect(backend.calls, contains('withdraw:p'));
      expect(find.text('Proposal withdrawn.'), findsOneWidget);
    });

    testWidgets('a refusal is not shown as done', (WidgetTester tester) async {
      await open(tester, ProposalStatus.pending);
      backend.failOn = 'withdraw';
      await tester.tap(find.byKey(const Key('withdraw_proposal_p')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_withdraw')));
      await tester.pumpAndSettle();
      expect(find.text('Proposal withdrawn.'), findsNothing);
      expect(find.text('Could not withdraw. Please try again.'), findsOneWidget);
    });

    testWidgets('an answered proposal cannot be withdrawn', (WidgetTester tester) async {
      await open(tester, ProposalStatus.accepted);
      expect(find.byKey(const Key('withdraw_proposal_p')), findsNothing);
    });
  });

  testWidgets('a profile shows every photo the member added, each once', (WidgetTester tester) async {
    await signIn(tester);
    backend.fullProfiles['p'] = MatchProfile.fromCard(<String, dynamic>{
      'id': 'p',
      'name': 'Member p',
      'age': 27,
      'photos': <String>['https://example.com/1.jpg', 'https://example.com/2.jpg', 'https://example.com/3.jpg'],
    });
    await tester.runAsync(() => store.loadFullProfile('p'));
    await show(tester, const MatchDetailScreen(matchId: 'p'));

    String position() => tester.widget<Semantics>(find.byKey(const Key('photo_position'))).properties.label!;
    expect(position(), 'Photo 1 of 3');
    await tester.drag(find.byKey(const Key('photo_p')), const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(position(), 'Photo 2 of 3');
  });

  testWidgets('there is one line for each photo, and none for a single photo', (WidgetTester tester) async {
    await signIn(tester);
    final Finder lines = find.byWidgetPredicate((Widget w) {
      final Key? key = w.key;
      return key is ValueKey<String> && key.value.startsWith('photo_line_');
    });
    for (final int count in <int>[1, 2, 5]) {
      backend.fullProfiles['m$count'] = MatchProfile.fromCard(<String, dynamic>{
        'id': 'm$count',
        'name': 'Member',
        'age': 27,
        'photos': <String>[for (int i = 0; i < count; i++) 'https://example.com/$i.jpg'],
      });
      await tester.runAsync(() => store.loadFullProfile('m$count'));
      await show(tester, MatchDetailScreen(key: ValueKey<int>(count), matchId: 'm$count'));
      expect(lines, findsNWidgets(count == 1 ? 0 : count), reason: '$count photos');
    }
  });

  group('looking around before a profile', () {
    Future<void> explorer(WidgetTester tester) async {
      await signIn(
        tester,
        approved: false,
        account: const AccountState(stage: ReviewStage.draft),
        draft: <String, dynamic>{'quickStart': true, 'dateOfBirth': 883612800000, 'gender': 'male', 'fullName': 'Visitor', 'email': 'v@x.com'},
      );
      backend.preview = <MatchProfile>[
        MatchProfile.fromCard(<String, dynamic>{'id': 'sara', 'name': 'Sara', 'age': 27, 'photosHidden': true, 'preview': true}),
        MatchProfile.fromCard(<String, dynamic>{'id': 'hiba', 'name': 'Hiba', 'age': 26, 'photosHidden': true, 'preview': true}),
      ];
    }

    testWidgets('Today shows a few profiles with photos locked, and asks for a profile to act', (WidgetTester tester) async {
      await explorer(tester);
      expect(store.isExplorer, isTrue);
      await showRouted(tester, const DiscoveryScreen());
      expect(backend.calls, contains('previewIntroductions'));
      expect(backend.calls.where((String c) => c.startsWith('fetchIntroductions')), isEmpty, reason: 'member-only list is never asked for');
      expect(find.byKey(const Key('discovery_card_sara')), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const Key('discovery_card_sara')), matching: find.text('Make your profile to see photos')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('explore_progress')), findsOneWidget);

      await tester.tap(find.byKey(const Key('discovery_intro_sara')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('create_profile_gate')), findsOneWidget);
      expect(store.pendingIntent?.profileId, 'sara', reason: 'what they wanted is remembered');
      expect(backend.calls.where((String c) => c.startsWith('sendProposal')), isEmpty);
      await tester.tap(find.byKey(const Key('gate_later')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('discovery_open_filters')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('create_profile_gate')), findsOneWidget);
    });

    testWidgets('member tabs offer to make a profile', (WidgetTester tester) async {
      await explorer(tester);
      await showRouted(tester, const ProposalsScreen());
      expect(find.byKey(const Key('create_profile_banner')), findsOneWidget);
      // Community: the server answers approved members only, so it is never asked.
      await showRouted(tester, const CommunityScreen());
      expect(find.byKey(const Key('create_profile_banner')), findsOneWidget);
      expect(find.byKey(const Key('qa_ask')), findsNothing);
      expect(backend.calls.where((String c) => c.startsWith('qa') || c == 'listExperts'), isEmpty);
      expect(find.text('Your profile has not been approved yet.'), findsNothing);
      await showRouted(tester, const ProfileScreen());
      expect(find.byKey(const Key('me_support')), findsOneWidget, reason: 'the team is there for everyone');
    });

    testWidgets('once live, the proposal they tried to send is offered', (WidgetTester tester) async {
      await signIn(tester);
      await store.rememberIntent(const PendingIntent('p', 'Sara'));
      await showRouted(tester, const DiscoveryScreen());
      expect(find.byKey(const Key('remembered_proposal')), findsOneWidget);
      expect(find.text('You wanted to send Sara a proposal. Send it now?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('remembered_send')));
      await tester.pumpAndSettle();
      expect(store.pendingIntent, isNull, reason: 'offered once');
    });
  });

  group('how a profile looks', () {
    useFakeImageTransport();

    MatchProfile marked(String id) => MatchProfile.fromCard(<String, dynamic>{
          'id': id,
          'name': 'Member $id',
          'age': 27,
          'photos': <String>['https://example.com/$id-blur.jpg'],
          'photosMasked': true,
          'premium': true,
          'madhab': 'Hanafi',
        });

    testWidgets('Today marks a Premium member and a masked photo, and the bell sits top right',
        (WidgetTester tester) async {
      await signIn(tester);
      backend.pages = <IntroductionPage>[IntroductionPage(<MatchProfile>[marked('p'), card('q')], null)];
      await tester.runAsync(() async {
        backend.notifications.add(<NotificationItem>[
          NotificationItem(id: 'n1', type: NotificationType.intro, title: 'A proposal', body: 'Hi', createdAt: DateTime.now()),
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final GoRouter router = GoRouter(
        initialLocation: '/x',
        routes: <RouteBase>[
          GoRoute(path: '/x', builder: (_, _) => const DiscoveryScreen()),
          GoRoute(path: AppRoutes.notifications, builder: (_, _) => const Scaffold(body: Text('notifications page'))),
        ],
      );
      await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(
        value: store,
        child: MaterialApp.router(routerConfig: router),
      ));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('premium_tag_p')), findsOneWidget);
      expect(find.byKey(const Key('masked_tag_p')), findsOneWidget);

      final Finder bell = find.byKey(const Key('today_notifications'));
      expect(bell, findsOneWidget);
      expect(find.descendant(of: bell, matching: find.text('1')), findsOneWidget, reason: 'the unread count');
      final double right = tester.getTopRight(bell).dx;
      for (final String other in <String>['discovery_open_search', 'discovery_open_filters', 'today_membership']) {
        expect(tester.getTopRight(find.byKey(Key(other))).dx, lessThan(right), reason: '$other sits left of the bell');
      }
      await tester.tap(bell);
      await tester.pumpAndSettle();
      expect(find.text('notifications page'), findsOneWidget);
    });

    testWidgets('a full profile shows Premium, the school of thought and why the photo is blurred',
        (WidgetTester tester) async {
      await signIn(tester);
      backend.fullProfiles['p'] = marked('p');
      await show(tester, const MatchDetailScreen(matchId: 'p'));
      expect(find.byKey(const Key('detail_premium')), findsOneWidget);
      expect(find.byKey(const Key('detail_masked_note')), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Hanafi'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('School of thought'), findsWidgets);
    });

    testWidgets('a plain profile carries neither mark', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const MatchDetailScreen(matchId: 'p'));
      expect(find.byKey(const Key('detail_premium')), findsNothing);
      expect(find.byKey(const Key('detail_masked_note')), findsNothing);
    });

    testWidgets('Me shows a round photo and Premium, with no second way to notifications or settings',
        (WidgetTester tester) async {
      await signIn(
        tester,
        account: AccountState(stage: ReviewStage.approved, premiumUntil: DateTime.now().add(const Duration(days: 30))),
        draft: <String, dynamic>{'fullName': 'Ayesha Khan', 'gender': 'female'},
      );
      await showRouted(tester, const ProfileScreen());
      expect(find.byKey(const Key('me_avatar')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('me_avatar')), matching: find.byType(ClipOval)), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('me_avatar')), matching: find.text('A')), findsOneWidget,
          reason: 'the initial stands in without a photo');
      expect(find.byKey(const Key('me_premium')), findsOneWidget);
      expect(find.byKey(const Key('me_settings')), findsOneWidget);
      expect(find.byKey(const Key('me_notifications')), findsNothing, reason: 'the bell lives on Today');
      for (final String gone in <String>['Notifications', 'Privacy & modesty']) {
        await tester.scrollUntilVisible(find.text('Sign out'), 300, scrollable: find.byType(Scrollable).first);
        expect(find.text(gone), findsNothing);
      }
    });

    testWidgets('a free member has no Premium badge on Me', (WidgetTester tester) async {
      await signIn(tester, draft: <String, dynamic>{'fullName': 'Ayesha Khan', 'gender': 'female'});
      await showRouted(tester, const ProfileScreen());
      expect(find.byKey(const Key('me_premium')), findsNothing);
    });

    testWidgets('Settings lists only what is not on the Me tab', (WidgetTester tester) async {
      await signIn(tester);
      await showRouted(tester, const SettingsScreen());
      final Finder last = find.byKey(const Key('export_data'));
      const List<String> gone = <String>[
        'Partner preferences', 'Safety Centre', 'Edit Biodata', 'About MyQalb', 'Mask my profile', 'Show my caste',
      ];
      for (int i = 0; i < 20 && last.evaluate().isEmpty; i++) {
        for (final String g in gone) {
          expect(find.text(g), findsNothing, reason: '$g is on the Me tab');
        }
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
        await tester.pumpAndSettle();
      }
      expect(last, findsOneWidget);
    });

    testWidgets('the photo mask and the caste are switched on Me itself', (WidgetTester tester) async {
      await signIn(tester, draft: <String, dynamic>{'fullName': 'Ayesha Khan', 'gender': 'female'});
      await showRouted(tester, const ProfileScreen());
      final Finder mask = find.byKey(const Key('photos_after_match_setting'));
      final Finder caste = find.byKey(const Key('show_caste'));
      Switch knob(Finder row) => tester.widget<Switch>(find.descendant(of: row, matching: find.byType(Switch)));
      // Below "Your profile", so it is built only once scrolled to.
      await tester.scrollUntilVisible(mask, 200, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      expect((knob(mask).value, knob(caste).value), (false, true));

      await tester.tap(find.descendant(of: mask, matching: find.byType(Switch)));
      await tester.pumpAndSettle();
      expect(backend.calls, contains('privacy:matches'));
      // The words work too, not only the knob.
      await tester.tap(find.text('Show my caste'));
      await tester.pumpAndSettle();
      expect((knob(mask).value, knob(caste).value), (true, false));
      expect(store.profile?.showCaste, isFalse);
    });
  });

  group('profile visitors', () {
    testWidgets('opening a full profile records a visit', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const MatchDetailScreen(matchId: 'p'));
      expect(backend.calls, contains('visit:p'));
    });

    testWidgets('browsing privately records no visit, and the switch reaches the server', (WidgetTester tester) async {
      await signIn(tester, account: const AccountState(stage: ReviewStage.approved, browsePrivately: true));
      await show(tester, const MatchDetailScreen(matchId: 'p'));
      expect(backend.calls.where((String c) => c.startsWith('visit:')), isEmpty);

      await showRouted(tester, const SettingsScreen());
      await tester.scrollUntilVisible(find.byKey(const Key('browse_privately')), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.byKey(const Key('browse_privately')));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byKey(const Key('browse_privately')), matching: find.byType(Switch)));
      await tester.pumpAndSettle();
      expect(backend.calls, contains('browsePrivately:false'));
    });

    testWidgets('a Premium member sees who visited', (WidgetTester tester) async {
      await signIn(tester);
      backend.visitors = VisitorsPage(
        premium: true, week: 1, total: 1, fresh: 1,
        visits: <ProfileVisit>[
          ProfileVisit(
            at: DateTime.now().subtract(const Duration(hours: 3)),
            count: 2,
            profile: MatchProfile.fromCard(<String, dynamic>{'id': 'v1', 'name': 'Yusuf', 'age': 29}),
          ),
        ],
      );
      await showRouted(tester, const ActivitiesScreen());
      expect(find.byKey(const Key('visitor_v1')), findsOneWidget);
      expect(find.text('Yusuf, 29'), findsOneWidget);
      expect(find.text('Visited 2 times · last 3h ago'), findsOneWidget);
      expect(find.byKey(const Key('visitors_upgrade')), findsNothing);
    });

    testWidgets('a free member gets times only, and an offer to see who', (WidgetTester tester) async {
      await signIn(tester);
      backend.visitors = VisitorsPage(
        week: 2, total: 5,
        visits: <ProfileVisit>[ProfileVisit(at: DateTime.now().subtract(const Duration(days: 1)))],
      );
      await showRouted(tester, const ActivitiesScreen());
      expect(find.byKey(const Key('visitor_hidden')), findsOneWidget);
      expect(find.text('Someone visited 1d ago'), findsOneWidget);
      expect(find.byKey(const Key('visitors_upgrade')), findsOneWidget);
    });
  });

  group('landing and sign-in', () {
    testWidgets('landing asks one thing: new here, or coming back', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const LandingScreen());
      expect(find.widgetWithText(FilledButton, 'Create account'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
      expect(find.byType(FilledButton), findsNWidgets(2));
    });

    testWidgets('a code is sent only for a valid number, and a wrong code shows why', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const PhoneSignInScreen());
      final Finder submit = find.byKey(const Key('auth_submit'));
      await tester.enterText(find.byKey(const Key('phone_input')), '123');
      await tester.pump();
      await tester.tap(submit);
      await tester.pump();
      expect(find.byKey(const Key('otp_input')), findsNothing);

      await tester.enterText(find.byKey(const Key('phone_input')), '9876543210');
      await tester.pump();
      await tester.tap(submit);
      await tester.pump();
      backend.failNext = const BackendException('That code is not correct.');
      await tester.enterText(find.byKey(const Key('otp_input')), '111111');
      await tester.pump();
      await tester.tap(submit);
      await tester.pump();
      expect(find.text('That code is not correct.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 31));
    });
  });

  group('review status', () {
    testWidgets('a pending profile says so, and shows the code for a family profile', (WidgetTester tester) async {
      await signIn(tester, approved: false, account: const AccountState(stage: ReviewStage.submitted, subjectCode: 'ABC234'));
      await show(tester, const ReviewStatusScreen());
      expect(find.text('Your profile is under review'), findsOneWidget);
      expect(find.byKey(const Key('subject_code')), findsOneWidget);
    });

    testWidgets('a request for changes shows the reason and a way to edit', (WidgetTester tester) async {
      await signIn(tester, approved: false, account: const AccountState(stage: ReviewStage.changesRequested, rejectionReason: 'Clearer photo please'));
      await show(tester, const ReviewStatusScreen());
      expect(find.text('Clearer photo please'), findsOneWidget);
      expect(find.byKey(const Key('edit_after_rejection')), findsOneWidget);
    });
  });

  group('verification', () {
    testWidgets('each state shows its label and the reason for a new upload', (WidgetTester tester) async {
      await signIn(tester);
      await tester.runAsync(() async {
        backend.documents.add(VerificationDoc.blank.map((VerificationDoc d) => d.id == 'name-proof'
            ? d.copyWith(status: VerificationDocStatus.resubmissionRequired, rejectionReason: 'Too dark')
            : d.id == 'education-proof'
                ? d.copyWith(status: VerificationDocStatus.underReview)
                : d).toList());
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await show(tester, const VerificationScreen());
      expect(find.text('Too dark'), findsOneWidget);
      expect(find.textContaining('reviewing your upload'), findsOneWidget);
    });

    testWidgets('a live photo reaches the server with its time and place, a document without', (WidgetTester tester) async {
      await signIn(tester);
      final LiveCapture capture = LiveCapture(at: DateTime(2026, 12, 26), latitude: 25.6, longitude: 85.1, accuracy: 1500, place: 'Patna');
      await tester.runAsync(() => store.uploadVerificationDoc(VerificationDoc.livePhoto, <String>['/none/1.jpg'], capture: capture));
      expect(backend.lastCapture?.toMap(), capture.toMap());
      await tester.runAsync(() => store.uploadVerificationDoc('education-proof', <String>['/none/2.jpg']));
      expect(backend.lastCapture, isNull);
    });

    testWidgets('a new-upload request opens the source choice', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const VerificationScreen());
      await tester.ensureVisible(find.byKey(const Key('verification_doc_name-proof')));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byKey(const Key('verification_doc_name-proof')), matching: find.byType(InkWell)).first);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('doc_file')), findsOneWidget);
    });
  });

  group('quick start without a mobile number', () {
    // Google sign-ins have no number; SMS codes cost money, so it is optional
    // unless the requirePhone setting is on.
    Future<void> open(WidgetTester tester) async {
      await signIn(tester, phone: '', approved: false, account: const AccountState(stage: ReviewStage.draft));
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final GoRouter router = GoRouter(
        initialLocation: AppRoutes.quickStart,
        routes: <RouteBase>[
          GoRoute(path: AppRoutes.quickStart, builder: (_, _) => const QuickStartScreen()),
          GoRoute(path: AppRoutes.registered, builder: (_, _) => const Scaffold(body: Text('registered'))),
          GoRoute(path: AppRoutes.verifyPhone, builder: (_, _) => const Scaffold(body: Text('verify phone'))),
          GoRoute(path: AppRoutes.familyView, builder: (_, _) => const Scaffold(body: Text('family view'))),
          GoRoute(path: AppRoutes.homeDiscovery, builder: (_, _) => const Scaffold(body: Text('today'))),
          GoRoute(path: AppRoutes.deleteAccount, builder: (_, _) => const Scaffold(body: Text('delete page'))),
        ],
      );
      await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(
        value: store,
        child: MaterialApp.router(routerConfig: router),
      ));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('quick_name')), 'Sara Khan');
      await tester.enterText(find.byKey(const Key('quick_email')), 'sara@example.com');
      await tester.tap(find.byKey(const Key('quick_groom')));
      await tester.pump();
    }

    Future<void> press(WidgetTester tester, String key) async {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    /// Picks the first of January, [age] years ago.
    Future<void> born(WidgetTester tester, int age) async {
      await press(tester, 'quick_dob');
      await tester.tap(find.text('${DateTime.now().year - age}'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    testWidgets('needs a date of birth, and it fills the profile', (WidgetTester tester) async {
      await open(tester);
      expect(find.text('Your date of birth'), findsOneWidget);
      await press(tester, 'quick_continue');
      expect(find.text('Choose the date of birth.'), findsOneWidget);
      expect(backend.savedDraft, isNull);

      await born(tester, 24);
      expect(find.text('1/1/${DateTime.now().year - 24}'), findsOneWidget);
      await press(tester, 'quick_continue');
      expect(find.text('registered'), findsOneWidget);
      expect(backend.savedDraft?['dateOfBirth'], DateTime(DateTime.now().year - 24).millisecondsSinceEpoch);
    });

    testWidgets('a groom of 20 is stopped and nothing is saved, a bride of 20 goes on', (WidgetTester tester) async {
      await open(tester);
      await press(tester, 'quick_bride');
      await born(tester, 20);
      expect(find.byKey(const Key('quick_too_young')), findsNothing, reason: 'said only when they ask to go on');
      await press(tester, 'quick_continue');
      expect(find.byKey(const Key('quick_too_young')), findsOneWidget);
      expect(find.text('For nikah, a bride must be at least 18 years old and a groom at least 21.'), findsOneWidget);
      expect(find.text('registered'), findsNothing);
      expect(backend.savedDraft, isNull);

      await press(tester, 'quick_groom');
      expect(find.byKey(const Key('quick_too_young')), findsNothing);
      await press(tester, 'quick_continue');
      expect(find.text('registered'), findsOneWidget);
    });

    testWidgets('a bride of 17 is stopped, and can delete the account from there', (WidgetTester tester) async {
      await open(tester);
      await press(tester, 'quick_family');
      expect(find.text('Date of birth of the person getting married'), findsOneWidget);
      await born(tester, 17);
      await press(tester, 'quick_continue');
      await press(tester, 'quick_delete');
      expect(find.text('delete page'), findsOneWidget);
      expect(backend.savedDraft, isNull);
    });

    testWidgets('the Minimum age setting raises it', (WidgetTester tester) async {
      await open(tester);
      await tester.runAsync(() async {
        backend.limits.add(const AppLimits(minAge: 23));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await born(tester, 22);
      await press(tester, 'quick_continue');
      expect(find.text('For nikah, a bride must be at least 23 years old and a groom at least 23.'), findsOneWidget);
    });

    testWidgets('says bride and groom in plain words, and whose profile it makes', (WidgetTester tester) async {
      await open(tester);
      expect(find.text('Ladki · a woman'), findsOneWidget);
      expect(find.text('Ladka · a man'), findsOneWidget);
      // Looking for a groom: the profile is a bride's.
      expect(find.text('This profile is for a bride (ladki). You will see grooms (ladke).'), findsOneWidget);
      expect(find.text('You can change this until you submit. After that it cannot be changed.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('quick_bride')));
      await tester.pumpAndSettle();
      expect(find.text('This profile is for a groom (ladka). You will see brides (ladkiyan).'), findsOneWidget);
      await born(tester, 25);
      await tester.ensureVisible(find.byKey(const Key('quick_continue')));
      await tester.tap(find.byKey(const Key('quick_continue')));
      await tester.pumpAndSettle();
      expect(backend.savedDraft?['gender'], 'male');
    });

    testWidgets('is optional, and the member goes on', (WidgetTester tester) async {
      await open(tester);
      expect(find.text('Mobile number (optional)'), findsOneWidget);
      await born(tester, 25);
      await tester.ensureVisible(find.byKey(const Key('quick_continue')));
      await tester.tap(find.byKey(const Key('quick_continue')));
      await tester.pumpAndSettle();
      expect(find.text('registered'), findsOneWidget);
      expect(backend.savedDraft?['email'], 'sara@example.com');
    });

    testWidgets('a wali with a family code is not held up by the form', (WidgetTester tester) async {
      await open(tester);
      await tester.ensureVisible(find.byKey(const Key('have_family_code')));
      await tester.tap(find.byKey(const Key('have_family_code')));
      await tester.pumpAndSettle();
      expect(find.text('family view'), findsOneWidget);
    });

    testWidgets('is required again once the setting is on', (WidgetTester tester) async {
      await open(tester);
      await tester.runAsync(() async {
        backend.limits.add(const AppLimits(requirePhone: true));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pumpAndSettle();
      expect(find.text('Not verified yet'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('quick_continue')));
      await tester.tap(find.byKey(const Key('quick_continue')));
      await tester.pumpAndSettle();
      expect(find.text('registered'), findsNothing);
      expect(find.text('Verify your mobile number to continue.'), findsOneWidget);
    });
  });

  group('chat', () {
    Future<void> openChat(WidgetTester tester, {bool open = true, bool asked = true}) async {
      await signIn(tester);
      if (asked) store.rememberWaliChoice('a');
      await tester.runAsync(() async {
        backend.matches.add(<MatchThread>[MatchThread(pairId: 'p', otherId: 'a', isOpen: open)]);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await show(tester, const ChatScreen(matchId: 'a'));
    }

    testWidgets('a yes from both shows the good news, and until then nothing does', (WidgetTester tester) async {
      await signIn(tester);
      Future<void> match(MatchThread t, {JourneyNote note = const JourneyNote()}) => tester.runAsync(() async {
            backend.journeyNotes.add(<String, JourneyNote>{'a': note});
            backend.matches.add(<MatchThread>[t]);
            await Future<void>.delayed(const Duration(milliseconds: 20));
          });
      await match(const MatchThread(pairId: 'p', otherId: 'a', isOpen: true, talked: true, answered: true, myStep: 'families'),
          note: const JourneyNote(istikhara: true, decision: JourneyDecision.yes));
      await show(tester, const JourneyScreen(matchId: 'a'));
      expect(find.text('You said yes.'), findsOneWidget, reason: 'the current step is open');
      expect(find.byKey(const Key('journey_agreed')), findsNothing);

      await match(const MatchThread(pairId: 'p', otherId: 'a', isOpen: true, agreed: true));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('journey_agreed')), findsOneWidget);
      expect(find.byKey(const Key('journey_change')), findsNothing);

      await match(const MatchThread(pairId: 'p', otherId: 'a', isOpen: false, end: ChatEnd.theirs));
      await tester.pumpAndSettle();
      expect(find.text('This journey has ended'), findsOneWidget);
    });

    testWidgets('a match who answered the questions waits under Needs your attention', (WidgetTester tester) async {
      await signIn(tester);
      await tester.runAsync(() async {
        backend.matches.add(const <MatchThread>[MatchThread(pairId: 'p', otherId: 'a', isOpen: true, theyAnswered: true)]);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await show(tester, const MatchesHubScreen());
      expect(find.byKey(const Key('nudge_answers_a')), findsOneWidget);
    });

    testWidgets('the chat icon in Journey counts the messages not read yet', (WidgetTester tester) async {
      await signIn(tester);
      Future<void> unread(int a, int b) => tester.runAsync(() async {
            MatchThread one(String id, int n) => MatchThread(
                pairId: 'me_$id', otherId: id, isOpen: true, unread: n, lastMessage: 'Salam', lastMessageAt: DateTime(2026));
            backend.matches.add(<MatchThread>[one('a', a), one('b', b)]);
            await Future<void>.delayed(const Duration(milliseconds: 20));
          });
      await showRouted(tester, const MatchesHubScreen());
      Finder number(String n) => find.descendant(of: find.byKey(const Key('journey_chats')), matching: find.text(n));
      expect(number('0'), findsNothing);
      await unread(2, 1);
      await tester.pumpAndSettle();
      expect(number('3'), findsOneWidget, reason: 'it changes while the page is open');
      await unread(99, 1);
      await tester.pumpAndSettle();
      expect(number('99+'), findsOneWidget);
      await unread(0, 0);
      await tester.pumpAndSettle();
      expect(tester.widget<Badge>(find.descendant(of: find.byKey(const Key('journey_chats')), matching: find.byType(Badge))).isLabelVisible,
          isFalse, reason: 'gone once read');
    });

    testWidgets('an ended conversation cannot be written to', (WidgetTester tester) async {
      await openChat(tester, open: false);
      expect(find.byKey(const Key('chat_closed')), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('every new chat asks about the wali before the first message', (WidgetTester tester) async {
      await openChat(tester, asked: false);
      expect(find.byKey(const Key('chat_wali_choice')), findsOneWidget);
      expect(find.byKey(const Key('chat_input')), findsNothing, reason: 'choosing comes first');
      await tester.tap(find.byKey(const Key('chat_wali_without')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat_wali_choice')), findsNothing);
      expect(find.byKey(const Key('chat_input')), findsOneWidget);
      expect(store.waliChoiceMade('a'), isTrue, reason: 'asked once for this chat');
      expect(store.waliChoiceMade('b'), isFalse, reason: 'and again in the next');
      expect(find.byKey(const Key('chat_wali_open')), findsOneWidget, reason: 'it can be changed later');
    });

    testWidgets('choosing to add a wali opens the sheet, and closing it has not chosen', (WidgetTester tester) async {
      await openChat(tester, asked: false);
      await tester.tap(find.byKey(const Key('chat_wali_add')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('wali_sheet')), findsOneWidget);
      expect(find.byKey(const Key('wali_invite')), findsOneWidget);
      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat_wali_choice')), findsOneWidget);
    });

    testWidgets('a new chat of a woman waits for her wali, with no way around, and opens by itself', (WidgetTester tester) async {
      await openChat(tester, asked: false);
      Future<void> wait(WaliWait? w) => tester.runAsync(() async {
            backend.matches.add(<MatchThread>[MatchThread(pairId: 'p', otherId: 'a', isOpen: true, waliWait: w)]);
            await Future<void>.delayed(const Duration(milliseconds: 20));
          });
      await wait(WaliWait.mine);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat_wali_needed')), findsOneWidget);
      expect(find.byKey(const Key('chat_wali_without')), findsNothing);
      expect(find.byKey(const Key('chat_input')), findsNothing);
      // Her mother is in her chats already, and that does not count. Only men of the family can be invited here.
      await tester.runAsync(() async {
        backend.familyAdmin.add(const FamilyAdmin(members: <FamilyMember>[
          FamilyMember(uid: 'm', name: 'Ammi', relationship: 'mother', permissions: <String>['read_chats']),
        ], invitations: <FamilyInvitation>[
          FamilyInvitation(id: 's', name: 'Aapa', relationship: 'sister', status: 'pending', permissions: <String>['read_chats']),
        ]));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pumpAndSettle();
      expect(find.text('Add your wali to start'), findsOneWidget);
      await tester.tap(find.byKey(const Key('chat_wali_add')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('wali_sheet')), findsOneWidget);
      expect(find.textContaining('Does not count as your wali'), findsOneWidget);
      await tester.tap(find.byKey(const Key('wali_invite')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('invite_wali_note')), findsOneWidget);
      await tester.tap(find.byKey(const Key('invite_relationship')));
      await tester.pumpAndSettle();
      for (final String word in <String>['Father', 'Brother', 'Uncle', 'Guardian']) {
        expect(find.text(word), findsWidgets);
      }
      for (final String word in <String>['Mother', 'Sister', 'Aunt', 'Other']) {
        expect(find.text(word), findsNothing);
      }
      await tester.tap(find.text('Uncle').last);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(200, 20));
      await tester.pumpAndSettle();

      // Invited: she sees whom it waits for. An invitation alone does not open it.
      await tester.runAsync(() async {
        backend.familyAdmin.add(FamilyAdmin(invitations: <FamilyInvitation>[
          FamilyInvitation(id: 'i', name: 'Abu', relationship: 'father', status: 'pending',
              expiresAt: DateTime.now().add(const Duration(days: 3)), permissions: const <String>['read_chats']),
        ]));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pumpAndSettle();
      expect(find.text('Waiting for your wali'), findsOneWidget);
      expect(find.textContaining('Abu has to install'), findsOneWidget);
      expect(find.byKey(const Key('chat_input')), findsNothing);

      // The man sees why, and has nothing to do.
      await wait(WaliWait.theirs);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat_wali_needed')), findsNothing);
      expect(find.textContaining('wali joins. We will tell you.'), findsOneWidget);
      expect(find.byKey(const Key('chat_input')), findsNothing);

      store.rememberWaliChoice('a');
      await wait(null);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat_input')), findsOneWidget);
    });

    testWidgets('a chat that waits for her wali is under Needs your attention', (WidgetTester tester) async {
      await signIn(tester);
      await tester.runAsync(() async {
        backend.matches.add(const <MatchThread>[
          MatchThread(pairId: 'p', otherId: 'a', isOpen: true, waliWait: WaliWait.mine),
          MatchThread(pairId: 'q', otherId: 'b', isOpen: true, waliWait: WaliWait.theirs),
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await show(tester, const MatchesHubScreen());
      expect(find.byKey(const Key('nudge_wali_a')), findsOneWidget);
      expect(find.byKey(const Key('nudge_wali_b')), findsNothing);
    });

    testWidgets('a number or link says why and never leaves the phone', (WidgetTester tester) async {
      await openChat(tester);
      for (final String text in <String>['Call me on 98765 43210', 'see www.example.com']) {
        await tester.enterText(find.byKey(const Key('chat_input')), text);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('chat_blocked')), findsOneWidget, reason: text);
        await tester.tap(find.byKey(const Key('chat_send')));
        await tester.pumpAndSettle();
      }
      expect(backend.sentIds, isEmpty);
      await tester.enterText(find.byKey(const Key('chat_input')), 'We are 4 brothers, 2 sisters');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat_blocked')), findsNothing);
      await tester.tap(find.byKey(const Key('chat_send')));
      await tester.pumpAndSettle();
      expect(backend.sentIds, hasLength(1));
    });

    testWidgets('one tick when sent, two blue ones once it is read', (WidgetTester tester) async {
      await openChat(tester);
      final DateTime at = DateTime.now().subtract(const Duration(minutes: 5));
      Future<void> matches(DateTime? read) async {
        await tester.runAsync(() async {
          backend.matches.add(<MatchThread>[
            MatchThread(pairId: 'p', otherId: 'a', isOpen: true, lastMessage: 'Salam', lastMessageAt: at, lastFromMe: true, theirReadAt: read),
          ]);
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
        await tester.pumpAndSettle();
      }

      await tester.runAsync(() async {
        backend.messages.add(<ChatMessage>[
          ChatMessage(id: 'm1', text: 'Salam', time: '10:00', createdAt: at, sender: MessageSender.user),
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await matches(null);
      TickState tick() => tester.widget<ChatTicks>(find.byKey(const ValueKey<String>('ticks_m1'))).state;
      expect(tick(), TickState.sent);
      expect(store.lastMessageSeen('a'), isFalse);
      await matches(DateTime.now());
      expect(tick(), TickState.seen);
      expect(store.lastMessageSeen('a'), isTrue, reason: 'the list of chats shows the same');
    });

    testWidgets('a failed message offers a retry and never claims it arrived', (WidgetTester tester) async {
      await openChat(tester);
      backend.failSend = const BackendException('offline');
      store.sendMessage('a', 'Salam');
      await tester.pumpAndSettle();
      expect(find.text('Not sent'), findsOneWidget);
      final String id = store.messages('a').single.id;
      await tester.tap(find.byKey(Key('retry_$id')));
      await tester.pumpAndSettle();
      expect(backend.sentIds, <String>[id, id]);
    });

    testWidgets('reply ideas fill the box and never send on their own', (WidgetTester tester) async {
      await openChat(tester);
      final Finder idea = find.descendant(
        of: find.byKey(const Key('reply_ideas')),
        matching: find.text('Assalamu alaikum, how are you?'),
      );
      expect(idea, findsOneWidget);
      await tester.tap(idea);
      await tester.pump();
      final TextField box = tester.widget<TextField>(find.byKey(const Key('chat_input')));
      expect(box.controller!.text, 'Assalamu alaikum, how are you? ');
      expect(store.messages('a'), isEmpty);
      expect(backend.sentIds, isEmpty);
      // Once there is text, short phrases that fit after it take their place.
      expect(find.descendant(of: find.byKey(const Key('reply_ideas')), matching: find.text('MashaAllah')), findsOneWidget);
    });

    testWidgets('the screen shows no invented online status', (WidgetTester tester) async {
      await openChat(tester);
      expect(find.textContaining('Online'), findsNothing);
      expect(store.messages('a'), isA<List<ChatMessage>>());
    });

    testWidgets('reply ideas are never cut off, even with large text', (WidgetTester tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openChat(tester);
      final Rect row = tester.getRect(find.byKey(const Key('reply_ideas')));
      final Finder words = find.descendant(
        of: find.byKey(const Key('reply_ideas')),
        matching: find.text('Assalamu alaikum, how are you?'),
      );
      final Rect text = tester.getRect(words);
      expect(text.top, greaterThanOrEqualTo(row.top));
      expect(text.bottom, lessThanOrEqualTo(row.bottom), reason: 'the whole line shows');
      expect(tester.takeException(), isNull);
    });

    testWidgets('a new conversation opens with a salam card', (WidgetTester tester) async {
      await openChat(tester);
      expect(find.byKey(const Key('chat_welcome')), findsOneWidget);
    });

    testWidgets('messages are grouped under the day they were sent', (WidgetTester tester) async {
      await openChat(tester);
      final DateTime now = DateTime.now();
      await tester.runAsync(() async {
        backend.messages.add(<ChatMessage>[
          ChatMessage(id: 'm1', text: 'Salam', time: '10:00', createdAt: now.subtract(const Duration(days: 1)), sender: MessageSender.match),
          ChatMessage(id: 'm2', text: 'Wa alaikum assalam', time: '10:01', createdAt: now.subtract(const Duration(minutes: 2)), sender: MessageSender.user),
          ChatMessage(id: 'm3', text: 'How are you?', time: '10:02', createdAt: now.subtract(const Duration(minutes: 1)), sender: MessageSender.user),
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat_welcome')), findsNothing);
      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      for (final String id in <String>['m1', 'm2', 'm3']) {
        expect(find.byKey(Key('chat_bubble_$id')), findsOneWidget);
      }
      // Two in a row from the same person sit close together.
      final double gap = tester.getTopLeft(find.byKey(const Key('chat_bubble_m3'))).dy -
          tester.getBottomLeft(find.byKey(const Key('chat_bubble_m2'))).dy;
      expect(gap, lessThan(6));
    });
  });

  group('search', () {
    testWidgets('shows results, and an empty message when nothing matches', (WidgetTester tester) async {
      await signIn(tester);
      backend.pages = <IntroductionPage>[IntroductionPage(<dynamic>[card('a')].cast(), null), const IntroductionPage(<Never>[], null)];
      await show(tester, const SearchScreen());
      expect(find.byKey(const Key('search_result_a')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('search_input')), 'zzz');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('No profiles found'), findsOneWidget);
    });
  });

  group('family hub', () {
    testWidgets('shows who has what access, and removes them', (WidgetTester tester) async {
      await signIn(tester);
      await tester.runAsync(() async {
        backend.familyAdmin.add(const FamilyAdmin(members: <FamilyMember>[
          FamilyMember(uid: 'g', name: 'Abu', relationship: 'father', permissions: <String>['view_profile']),
        ]));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await show(tester, const FamilyCircleScreen());
      expect(find.textContaining('Abu'), findsOneWidget);
      expect(find.text('See a summary of my profile'), findsOneWidget);
      await tester.tap(find.byKey(const Key('remove_g')));
      await tester.pumpAndSettle();
      expect(backend.calls, contains('removeGuardian:g'));
    });

    testWidgets('the invitation sheet offers only real permissions', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const FamilyCircleScreen());
      await tester.tap(find.byKey(const Key('invite_family')));
      await tester.pumpAndSettle();
      for (final String p in familyPermissionLabels.keys) {
        expect(find.byKey(Key('perm_$p')), findsOneWidget);
      }
    });
  });

  group('delete account', () {
    testWidgets('explains what stays, and needs agreement first', (WidgetTester tester) async {
      await signIn(tester);
      await showRouted(tester, const DeleteAccountScreen());
      expect(find.textContaining('Payment records'), findsOneWidget);
      await tester.tap(find.byKey(const Key('delete_confirm')));
      await tester.pumpAndSettle();
      expect(backend.calls, isNot(contains('deleteAccount')));
    });

    testWidgets('an old session is sent to verify before anything is deleted', (WidgetTester tester) async {
      await signIn(tester);
      await showRouted(tester, const DeleteAccountScreen());
      backend.failNext = const BackendException('verify', code: 'requires-recent-login');
      await tester.tap(find.byKey(const Key('delete_agree')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('delete_confirm')));
      await tester.pumpAndSettle();
      expect(find.text('verify screen'), findsOneWidget);
    });

    testWidgets('someone with a password types it instead of getting an SMS', (WidgetTester tester) async {
      await signIn(tester);
      await tester.runAsync(() async {
        backend.auth.add(const AuthUser(uid: 'me', isApproved: true, email: 'a@x.com', emailProved: true, hasPassword: true));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await showRouted(tester, const DeleteAccountScreen());
      backend.failNext = const BackendException('verify', code: 'requires-recent-login');
      await tester.tap(find.byKey(const Key('delete_agree')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('delete_confirm')));
      // The button is busy behind the dialog, so nothing settles.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.enterText(find.byKey(const Key('confirm_password')), 'a-long-password');
      await tester.tap(find.byKey(const Key('confirm_password_go')));
      await tester.pumpAndSettle();
      expect(backend.calls, contains('signInWithEmail:a@x.com'));
      expect(find.text('Thank you. Tap Delete once more to finish.'), findsOneWidget);
      expect(backend.calls.where((String c) => c == 'deleteAccount'), hasLength(1), reason: 'only the first, refused try');
    });

    testWidgets('a failure is shown and can be tried again', (WidgetTester tester) async {
      await signIn(tester);
      await showRouted(tester, const DeleteAccountScreen());
      backend.failNext = const BackendException('Something went wrong.');
      await tester.tap(find.byKey(const Key('delete_agree')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('delete_confirm')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('delete_error')), findsOneWidget);
    });
  });

  testWidgets('blocked members can be lifted, and an empty list says so', (WidgetTester tester) async {
    await signIn(tester);
    backend.blocks = const <BlockedMember>[BlockedMember('b', 'Sara')];
    await show(tester, const BlockedMembersScreen());
    expect(find.text('Sara'), findsOneWidget);
    backend.blocks = const <BlockedMember>[];
    await tester.tap(find.text('Unblock'));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('unblock:b'));
    expect(find.text('Nobody is blocked'), findsOneWidget);
  });
}

/// The store, without Google Play: fixed products, and a record of what was asked.
class _FakePurchases extends PurchaseService {
  _FakePurchases(super.store, this.products);

  final List<ProductDetails> products;
  final List<String> bought = <String>[];
  bool restored = false;
  void Function()? cancel;

  @override
  Future<List<ProductDetails>> loadProducts() async => products;

  @override
  void listen({
    required void Function(String) onError,
    required void Function() onDone,
    void Function()? onPending,
    void Function()? onCancel,
  }) => cancel = onCancel;

  @override
  Future<void> buy(ProductDetails product) async => bought.add(product.id);

  @override
  Future<void> restore() async => restored = true;

  @override
  void dispose() {}
}
