import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/data/backend.dart';
import 'package:nikah_app/providers/app_store.dart';

import '../helpers/fake_backend.dart';

void main() {
  late FakeBackend backend;
  late RemoteAppStore store;

  Future<void> settle() async {
    for (int i = 0; i < 4; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  Future<void> member(ReviewStage stage, {bool reviewer = false, bool pledged = true}) async {
    backend.auth.add(AuthUser(uid: 'me', isApproved: stage == ReviewStage.approved, isReviewer: reviewer));
    await settle();
    backend.account.add(AccountState(stage: stage));
    await settle();
    if (pledged) store.acceptPledge();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    backend = FakeBackend();
    store = RemoteAppStore(await SharedPreferences.getInstance(), backend);
    addTearDown(store.dispose);
  });

  test('a shared profile link is kept, even before sign-in is known, and the member goes on as usual', () async {
    expect(sharedProfileId('/p/abc_123'), 'abc_123');
    expect(sharedProfileId('/p/'), isNull);
    expect(sharedProfileId('/p/a/b'), isNull);
    expect(sharedProfileId('/p/<script>'), isNull);

    expect(guardRoute(store, '/p/early'), AppRoutes.splash);
    expect(store.pendingSharedProfile, 'early');

    backend.auth.add(null);
    await settle();
    expect(guardRoute(store, '/p/out'), AppRoutes.landing);
    expect(store.pendingSharedProfile, 'out');

    await member(ReviewStage.approved);
    expect(guardRoute(store, '/p/in'), AppRoutes.homeDiscovery);
    final ({String id, bool later})? link = store.takeSharedProfile();
    expect(link?.id, 'in');
    expect(link?.later, isFalse);
    expect(store.pendingSharedProfile, isNull, reason: 'handed over once');
  });

  test('holds on the splash until auth is known', () {
    expect(guardRoute(store, AppRoutes.homeDiscovery), AppRoutes.splash);
    expect(guardRoute(store, AppRoutes.splash), isNull);
  });

  test('signed-out members reach only public routes', () async {
    backend.auth.add(null);
    await settle();
    expect(guardRoute(store, AppRoutes.homeDiscovery), AppRoutes.landing);
    expect(guardRoute(store, AppRoutes.matchDetail('a')), AppRoutes.landing);
    expect(guardRoute(store, AppRoutes.reviewQueue), AppRoutes.landing);
    expect(guardRoute(store, AppRoutes.signIn), isNull);
  });

  test('a new member gives the quick-start details first', () async {
    await member(ReviewStage.draft);
    expect(guardRoute(store, AppRoutes.homeDiscovery), AppRoutes.quickStart);
    expect(guardRoute(store, AppRoutes.chat('a')), AppRoutes.quickStart);
    expect(guardRoute(store, AppRoutes.quickStart), isNull);
    expect(guardRoute(store, AppRoutes.verifyPhone), isNull, reason: 'Google sign-ins verify a number there');
  });

  test('after quick start they look around, and member-only pages stay closed', () async {
    backend.draft = <String, dynamic>{'quickStart': true, 'gender': 'male', 'fullName': 'Visitor', 'email': 'v@x.com'};
    await member(ReviewStage.draft);
    expect(store.isExplorer, isTrue);
    for (final String tab in <String>[AppRoutes.homeDiscovery, AppRoutes.homeProposals, AppRoutes.journeyActivity, AppRoutes.homeMatches, AppRoutes.homeProfile]) {
      expect(guardRoute(store, tab), isNull, reason: tab);
    }
    expect(guardRoute(store, AppRoutes.onboarding), isNull);
    expect(guardRoute(store, AppRoutes.startProfile), isNull);
    for (final String closed in <String>[AppRoutes.chat('a'), AppRoutes.matchDetail('a'), AppRoutes.filters, AppRoutes.search, AppRoutes.plans, AppRoutes.savedProfiles]) {
      expect(guardRoute(store, closed), AppRoutes.homeDiscovery, reason: closed);
    }
  });

  test('submitted members wait, rejected members can edit', () async {
    await member(ReviewStage.submitted);
    expect(guardRoute(store, AppRoutes.homeDiscovery), AppRoutes.reviewStatus);
    expect(guardRoute(store, AppRoutes.onboarding), AppRoutes.reviewStatus);
    expect(guardRoute(store, AppRoutes.verifyProfile), isNull);

    backend.account.add(const AccountState(stage: ReviewStage.rejected));
    await settle();
    expect(guardRoute(store, AppRoutes.onboarding), isNull);
    expect(guardRoute(store, AppRoutes.homeDiscovery), AppRoutes.reviewStatus);
  });

  test('approved members pledge once, then reach home', () async {
    await member(ReviewStage.approved, pledged: false);
    expect(guardRoute(store, AppRoutes.homeDiscovery), AppRoutes.approved);
    store.acceptPledge();
    expect(guardRoute(store, AppRoutes.approved), AppRoutes.homeDiscovery);
    expect(guardRoute(store, AppRoutes.homeDiscovery), isNull);
  });

  test('someone who joined as family goes to the family view, not the app', () async {
    backend.auth.add(const AuthUser(uid: 'me'));
    await settle();
    backend.account.add(const AccountState(familyOf: 'member1'));
    await settle();
    expect(guardRoute(store, AppRoutes.startProfile), AppRoutes.familyView);
    expect(guardRoute(store, AppRoutes.homeDiscovery), AppRoutes.familyView);
    expect(guardRoute(store, AppRoutes.chat('a')), AppRoutes.familyView);
    expect(guardRoute(store, AppRoutes.familyView), isNull);
    // With chat access they may open the member's chats from there.
    expect(guardRoute(store, Uri.parse(AppRoutes.familyChat('a', 'Sara')).path), isNull);
  });

  test('someone who looks for themselves and also helps a relative keeps their own app', () async {
    backend.draft = <String, dynamic>{'quickStart': true, 'fullName': 'Aisha', 'gender': 'female', 'email': 'a@x.com'};
    backend.auth.add(const AuthUser(uid: 'me'));
    await settle();
    backend.account.add(const AccountState(familyOf: 'member1'));
    await settle();
    expect(guardRoute(store, AppRoutes.homeDiscovery), isNull);
    expect(guardRoute(store, AppRoutes.familyView), isNull);
  });

  test('the team can be written to from any stage, and from a notification', () async {
    await member(ReviewStage.submitted);
    expect(guardRoute(store, AppRoutes.support), isNull);
    await member(ReviewStage.approved);
    expect(guardRoute(store, AppRoutes.support), isNull);
    expect(safeDeepLink(AppRoutes.support), AppRoutes.support);
  });

  test('the review queue needs the reviewer claim', () async {
    await member(ReviewStage.approved);
    expect(guardRoute(store, AppRoutes.reviewQueue), AppRoutes.homeDiscovery);
  });

  test('a reviewer reaches the queue', () async {
    await member(ReviewStage.approved, reviewer: true);
    expect(guardRoute(store, AppRoutes.reviewQueue), isNull);
  });
}
