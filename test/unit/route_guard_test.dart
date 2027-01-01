import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/data/backend.dart';
import 'package:nikah_app/models/ward_profile.dart';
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

  Future<void> member(ReviewStage stage, {bool reviewer = false, bool admin = false, bool pledged = true}) async {
    backend.auth.add(AuthUser(uid: 'me', isApproved: stage == ReviewStage.approved, isReviewer: reviewer || admin, isAdmin: admin));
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
    expect(guardRoute(store, AppRoutes.team), AppRoutes.landing);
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
    backend.draft = <String, dynamic>{'quickStart': true, 'dateOfBirth': 883612800000, 'gender': 'male', 'fullName': 'Visitor', 'email': 'v@x.com'};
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

  test('no profiles without a date of birth, or for someone too young to marry', () async {
    await member(ReviewStage.draft);
    final int year = DateTime.now().year;
    for (final (Gender gender, int? age, bool allowed) in <(Gender, int?, bool)>[
      (Gender.female, null, false), (Gender.female, 17, false), (Gender.female, 18, true),
      (Gender.male, null, false), (Gender.male, 20, false), (Gender.male, 21, true),
    ]) {
      final String who = '${gender.name} $age';
      await store.saveDraft(WardProfile(
        quickStart: true, gender: gender, hasGender: true, dateOfBirth: age == null ? null : DateTime(year - age),
      ));
      for (final String page in <String>[AppRoutes.homeDiscovery, AppRoutes.onboarding, AppRoutes.startProfile, AppRoutes.settings]) {
        expect(guardRoute(store, page), allowed ? isNull : AppRoutes.quickStart, reason: '$who $page');
      }
      expect(guardRoute(store, AppRoutes.deleteAccount), isNull, reason: '$who may always leave');
      expect(guardRoute(store, AppRoutes.support), isNull, reason: who);
    }
  });

  test('a live member is not stopped by a date of birth', () async {
    await member(ReviewStage.approved);
    expect(store.profile?.dateOfBirth, isNull);
    expect(guardRoute(store, AppRoutes.homeDiscovery), isNull);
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
    backend.draft = <String, dynamic>{'quickStart': true, 'dateOfBirth': 883612800000, 'fullName': 'Aisha', 'gender': 'female', 'email': 'a@x.com'};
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

  final List<String> teamPages = <String>[
    AppRoutes.team, AppRoutes.teamSettings, AppRoutes.teamProfile('a'), AppRoutes.teamFiles('a'),
    AppRoutes.teamReport('a.0123456789abcdef'), AppRoutes.teamChat('a'), AppRoutes.teamQuestion('a'),
  ];

  test('no page of the team opens for a member', () async {
    await member(ReviewStage.approved);
    for (final String page in teamPages) {
      expect(guardRoute(store, page), AppRoutes.homeDiscovery, reason: page);
    }
  });

  test('a reviewer with a profile keeps the app as it is, and opens all of the team but the chats', () async {
    await member(ReviewStage.approved, reviewer: true);
    expect(guardRoute(store, '/'), AppRoutes.homeDiscovery);
    expect(guardRoute(store, AppRoutes.homeProposals), isNull);
    for (final String page in teamPages) {
      expect(guardRoute(store, page), page == AppRoutes.teamChat('a') ? AppRoutes.team : null, reason: page);
    }
  });

  test('an admin opens the chats too, also while their own profile waits', () async {
    await member(ReviewStage.submitted, admin: true);
    expect(guardRoute(store, '/'), AppRoutes.reviewStatus);
    for (final String page in teamPages) {
      expect(guardRoute(store, page), isNull, reason: page);
    }
  });

  test('someone on the team without a profile goes straight to the team page, and to nothing with members in it', () async {
    await member(ReviewStage.draft, reviewer: true);
    for (final String page in <String>['/', AppRoutes.landing, AppRoutes.homeDiscovery, AppRoutes.homeProfile, AppRoutes.matchDetail('a'), AppRoutes.chat('a'), AppRoutes.onboarding]) {
      expect(guardRoute(store, page), AppRoutes.team, reason: page);
    }
    for (final String page in <String>[AppRoutes.team, AppRoutes.notifications, AppRoutes.support, AppRoutes.settingsLogin, AppRoutes.deleteAccount]) {
      expect(guardRoute(store, page), isNull, reason: page);
    }
    expect(guardRoute(store, AppRoutes.quickStart), isNull, reason: 'they may make a profile of their own');
  });

  test('a role taken away closes the team at once, before the sign-in is refreshed', () async {
    await member(ReviewStage.approved, reviewer: true);
    expect(guardRoute(store, AppRoutes.team), isNull);
    backend.account.add(const AccountState(stage: ReviewStage.approved, staff: 'none'));
    await settle();
    expect(store.isReviewer, isFalse);
    expect(guardRoute(store, AppRoutes.team), AppRoutes.homeDiscovery);
    expect(backend.calls, contains('refreshClaims'));
  });
}
