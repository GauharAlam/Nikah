// The Team page, on the production store with a fake server: who gets in, what
// each decision sends, and what the pages never do before the phone is unlocked.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/data/backend.dart';
import 'package:nikah_app/l10n/app_strings.dart';
import 'package:nikah_app/main.dart';
import 'package:nikah_app/models/notification_item.dart';
import 'package:nikah_app/models/team_work.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:nikah_app/screens/team/team_files_screen.dart';
import 'package:nikah_app/screens/team/team_parts.dart';
import 'package:nikah_app/screens/team/team_profile_screen.dart';
import 'package:nikah_app/screens/team/team_question_screen.dart';
import 'package:nikah_app/services/team_lock.dart';
import 'package:nikah_app/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_backend.dart';

DateTime ago(Duration d) => DateTime.now().subtract(d);
const String reportId = 'imran.0123456789abcdef';

TeamReport report({bool held = false, bool live = true, int reports = 2}) => TeamReport(
      id: reportId, uid: 'imran', name: 'Imran', age: 33, city: 'Delhi', reason: 'Asked for money',
      details: 'He told me to send 20,000.', context: 'conversation', live: live, held: held, high: true, reports: reports,
      at: ago(const Duration(minutes: 20)),
    );

final TeamInbox work = TeamInbox(
  reports: <TeamReport>[report()],
  profiles: <TeamProfileRow>[
    TeamProfileRow(uid: 'adeeba', name: 'Adeeba', age: 25, live: true, kind: TeamProfileKind.files, files: const <String>['name-proof', 'live-photo'], at: ago(const Duration(hours: 3))),
    TeamProfileRow(uid: 'iqbal', name: 'Iqbal', age: 31, holdReasons: const <String>['A phone number in their text'], at: ago(const Duration(hours: 1))),
  ],
  chats: <TeamChatRow>[TeamChatRow(uid: 'huma', name: 'Huma', age: 24, text: 'How do I add my abbu?', at: ago(const Duration(hours: 5)))],
  questions: <TeamQuestion>[
    TeamQuestion(id: 'q1', text: 'Can my elder brother be my wali for the nikah?', category: 'nikah', madhab: 'hanafi', at: ago(const Duration(hours: 1))),
  ],
  held: const <TeamHeld>[TeamHeld(uid: 'zaid', name: 'Zaid', age: 29, city: 'Pune')],
  reportsToHide: 3,
);

const TeamProfile iqbal = TeamProfile(
  uid: 'iqbal', name: 'Iqbal Ansari', age: 31, version: 4, holdReasons: <String>['A phone number in their text'],
  checks: <String>['A phone number in their text', 'No live photo yet'],
  facts: <String, Object?>{
    'gender': 'male', 'managedBy': 'self', 'aboutMe': 'Simple family. Call me on 98765 43210.', 'homeCity': 'Lucknow',
    'homeState': 'Uttar Pradesh', 'homeCountry': 'India', 'profession': 'Civil engineer', 'almaMaters': <Object?>['Integral University'],
  },
  photos: <TeamPhoto>[TeamPhoto(path: 'photos/iqbal/1.jpg', url: 'https://example.com/1.jpg'), TeamPhoto(path: 'photos/iqbal/2.jpg', url: 'https://example.com/2.jpg')],
  documents: <TeamDocument>[TeamDocument(type: 'name-proof', waiting: true, upload: 'a.jpg')],
);

TeamProfile adeeba({bool waiting = true, bool extra = false}) => TeamProfile(
      uid: 'adeeba', name: 'Adeeba Khan', age: 25, live: true, born: DateTime.utc(2001, 3, 14),
      photos: const <TeamPhoto>[TeamPhoto(path: 'p', url: 'https://example.com/p.jpg')],
      documents: <TeamDocument>[
        TeamDocument(type: 'name-proof', waiting: waiting, approved: !waiting, upload: 'id.jpg'),
        TeamDocument(
          type: 'live-photo', waiting: waiting, approved: !waiting, upload: 'live.jpg', earlier: 1,
          capture: TeamCapture(at: DateTime(2026, 12, 29, 11, 20), place: 'Bhopal, India', mocked: true),
        ),
        if (extra) const TeamDocument(type: 'education-proof', waiting: true, upload: 'degree.pdf'),
      ],
    );

/// Finished work leaves the list, as on the server.
class TeamBackend extends FakeBackend {
  bool offline = false;

  @override
  Future<TeamInbox> getTeamInbox() async {
    if (offline) throw const BackendException('No internet connection.');
    return super.getTeamInbox();
  }

  TeamInbox _without({String? report, String? profile, String? chat, String? question}) => TeamInbox(
        reports: teamInbox.reports.where((TeamReport r) => r.id != report).toList(),
        profiles: teamInbox.profiles.where((TeamProfileRow p) => p.uid != profile).toList(),
        chats: teamInbox.chats.where((TeamChatRow c) => c.uid != chat).toList(),
        questions: teamInbox.questions.where((TeamQuestion q) => q.id != question).toList(),
        held: teamInbox.held,
        reportsToHide: teamInbox.reportsToHide,
      );

  @override
  Future<void> resolveReport(String id, {required String decision, String note = ''}) async {
    await super.resolveReport(id, decision: decision, note: note);
    teamInbox = _without(report: id);
  }

  @override
  Future<void> holdProfile(String uid, String reason) async {
    await super.holdProfile(uid, reason);
    teamInbox = TeamInbox(reports: <TeamReport>[report(held: true, live: false)], reportsToHide: 3);
  }

  @override
  Future<void> reviewProfile(String uid, {required String decision, required int version, String reason = '', List<String> rejectedPhotos = const <String>[]}) async {
    await super.reviewProfile(uid, decision: decision, version: version, reason: reason, rejectedPhotos: rejectedPhotos);
    teamInbox = _without(profile: uid);
  }

  @override
  Future<void> closeTeamThread(String uid) async {
    await super.closeTeamThread(uid);
    teamInbox = _without(chat: uid);
  }

  @override
  Future<void> decideQuestion(String id, {required String action, String reason = '', String? category, String? madhab}) async {
    await super.decideQuestion(id, action: action, reason: reason, category: category, madhab: madhab);
    teamInbox = _without(question: id);
  }
}

void main() {
  late TeamBackend backend;
  late RemoteAppStore store;
  late GoRouter router;
  late LockAnswer phone;
  late DateTime now;

  setUpAll(() async {
    final FontLoader loader = FontLoader(AppTheme.fontFamily);
    for (final String weight in <String>['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      loader.addFont(Future<ByteData>.value(ByteData.sublistView(File('assets/fonts/PlusJakartaSans-$weight.ttf').readAsBytesSync())));
    }
    await loader.load();
  });

  Future<void> open(
    WidgetTester tester, {
    String role = 'admin',
    String invited = 'none',
    bool expert = false,
    ReviewStage stage = ReviewStage.draft,
    Map<String, dynamic>? draft,
    TeamInbox? inbox,
    bool unlock = true,
    bool offline = false,
    Size size = const Size(390, 844),
    double text = 1,
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues(<String, Object>{
      AppStore.kWelcomeSeen: true, 'bk_pledge_me': true, 'bk_expert_welcome_me': true,
    });
    phone = LockAnswer.yes;
    now = DateTime(2026, 12, 29, 12);
    backend = TeamBackend()
      ..teamInbox = inbox ?? work
      ..invitedTeam = invited
      ..draft = draft
      ..offline = offline
      ..teamProfiles = <String, TeamProfile>{'iqbal': iqbal, 'adeeba': adeeba(), 'zaid': const TeamProfile(uid: 'zaid', name: 'Zaid', held: true)}
      ..files = <String, List<String>>{
        'name-proof': <String>['https://example.com/id.jpg'],
        'live-photo': <String>['https://example.com/live.jpg'],
        'education-proof': <String>['https://example.com/degree.pdf?token=1'],
      }
      ..teamThreads = <String, TeamThread>{
        'huma': TeamThread(uid: 'huma', name: 'Huma Sheikh', waiting: true, messages: <TeamMessage>[
          TeamMessage(id: '1', fromTeam: false, text: 'How do I add my abbu?', at: DateTime.now()),
        ]),
      };
    store = RemoteAppStore(await SharedPreferences.getInstance(), backend);
    store.teamLock
      ..ask = (() async => phone)
      ..now = (() => now);
    addTearDown(store.dispose);
    router = buildRouter(store);
    await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(value: store, child: NikahApp(router: router, intro: false)));
    backend.auth.add(AuthUser(
      uid: 'me', email: 'me@example.com', emailProved: true, isExpert: expert,
      isReviewer: role != 'none', isAdmin: role == 'admin', isApproved: stage == ReviewStage.approved,
    ));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    backend.account.add(AccountState(stage: stage));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    if (unlock && find.byKey(const Key('team_unlock')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const Key('team_unlock')));
      await tester.pumpAndSettle();
    }
  }

  String at() => router.state.uri.path;

  Future<void> go(WidgetTester tester, String link) async {
    AppNav.openLink(router, link);
    await tester.pumpAndSettle();
  }

  /// Down the page to [what], also when the list has not built it yet.
  Future<void> down(WidgetTester tester, Finder what) async {
    if (what.evaluate().isEmpty) {
      final Finder list = find.byWidgetPredicate((Widget w) => w is Scrollable && w.axisDirection == AxisDirection.down);
      await tester.scrollUntilVisible(what, 200, scrollable: list.last);
    }
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
  }

  Future<void> tapOn(WidgetTester tester, String key) async {
    await down(tester, find.byKey(Key(key)));
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  const Map<String, dynamic> member = <String, dynamic>{'quickStart': true, 'dateOfBirth': 883612800000, 'gender': 'male', 'fullName': 'Salman'};

  group('getting in', () {
    testWidgets('someone added by email signs in and lands on the team page, never on the steps of a member', (WidgetTester tester) async {
      await open(tester, role: 'none', invited: 'reviewer', unlock: false);
      expect(backend.calls, containsAllInOrder(<String>['takeUpInvites', 'refreshClaims']));
      expect(at(), AppRoutes.team);
      expect(find.text('Is it you?'), findsOneWidget);
      expect(find.byKey(const Key('team_back')), findsNothing, reason: 'this is their first page');
      router.go(AppRoutes.homeDiscovery);
      await tester.pumpAndSettle();
      expect(at(), AppRoutes.team);
    });

    testWidgets('a member with a role keeps their app, with one more row that says how much waits', (WidgetTester tester) async {
      await open(tester, stage: ReviewStage.approved, draft: member);
      expect(at(), AppRoutes.homeDiscovery);
      router.go(AppRoutes.homeProfile);
      await tester.pumpAndSettle();
      expect(find.text('5 are waiting · 1 report'), findsOneWidget);
      await tapOn(tester, 'open_team');
      expect(at(), AppRoutes.team);
      await tapOn(tester, 'team_back');
      expect(at(), AppRoutes.homeProfile);
    });

    testWidgets('a member without a role sees nothing of it, and nothing is loaded', (WidgetTester tester) async {
      await open(tester, role: 'none', stage: ReviewStage.approved, draft: member);
      router.go(AppRoutes.homeProfile);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('open_team')), findsNothing);
      expect(backend.calls, isNot(contains('getTeamInbox')));
      expect(backend.calls.where((String c) => c == 'takeUpInvites'), hasLength(1));
      expect(store.prefs.getString('bk_invites_me'), 'me@example.com', reason: 'asked once on this phone, not at every start');
    });

    testWidgets('a member invited before their email was proved gets the role with the app open', (WidgetTester tester) async {
      await open(tester, role: 'none', invited: 'admin', stage: ReviewStage.approved, draft: member);
      expect(store.isAdmin, isTrue);
      expect(at(), AppRoutes.homeDiscovery, reason: 'nobody is thrown out of what they were doing');
      expect(store.teamInbox?.waiting, 5);
    });

    testWidgets('an expert on the team starts at the desk and finds the team in My page', (WidgetTester tester) async {
      await open(tester, role: 'reviewer', expert: true);
      expect(at(), AppRoutes.expertHome);
      await go(tester, AppRoutes.team);
      expect(at(), AppRoutes.team);
    });

    testWidgets('a role taken away closes the page at once', (WidgetTester tester) async {
      await open(tester);
      expect(find.byKey(const Key('team_list')), findsOneWidget);
      backend.account.add(const AccountState(staff: 'none'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(store.isReviewer, isFalse);
      expect(store.teamInbox, isNull);
      expect(at(), AppRoutes.quickStart);
    });

    testWidgets('a notification that started the app opens its page once the app knows who is signed in', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{'bk_pledge_me': true});
      backend = TeamBackend()
        ..teamInbox = work
        ..draft = member;
      store = RemoteAppStore(await SharedPreferences.getInstance(), backend);
      addTearDown(store.dispose);
      router = buildRouter(store);
      await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(value: store, child: NikahApp(router: router, intro: false)));
      await tester.pump();
      AppNav.openWhenReady(router, store, AppRoutes.teamReport(reportId));
      await tester.pump();
      backend.auth.add(const AuthUser(uid: 'me', isReviewer: true, isApproved: true));
      await tester.pump(const Duration(milliseconds: 50));
      backend.account.add(const AccountState(stage: ReviewStage.approved));
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
      expect(at(), AppRoutes.teamReport(reportId));
      router.pop();
      await tester.pumpAndSettle();
      expect(at(), AppRoutes.homeDiscovery, reason: 'the app is under it');
    });
  });

  group('the lock', () {
    testWidgets('no ID is opened, and no member loaded, before the phone says who it is', (WidgetTester tester) async {
      await open(tester, unlock: false);
      phone = LockAnswer.no;
      await go(tester, AppRoutes.teamFiles('adeeba'));
      await tapOn(tester, 'team_unlock');
      expect(find.text('Is it you?'), findsOneWidget);
      expect(backend.calls.where((String c) => c.startsWith('documentUrls') || c.startsWith('getTeamProfile')), isEmpty);

      phone = LockAnswer.yes;
      await tapOn(tester, 'team_unlock');
      expect(backend.calls, containsAll(<String>['getTeamProfile:adeeba', 'documentUrls:adeeba:name-proof:id.jpg']));
    });

    testWidgets('a phone without a lock is told what to do', (WidgetTester tester) async {
      await open(tester, unlock: false);
      phone = LockAnswer.noPhoneLock;
      await tapOn(tester, 'team_unlock');
      expect(find.byKey(const Key('team_no_phone_lock')), findsOneWidget);
      expect(find.byKey(const Key('team_list')), findsNothing);
    });

    testWidgets('it stays open between pages, and closes after two minutes in the background', (WidgetTester tester) async {
      await open(tester);
      now = now.add(const Duration(minutes: 30));
      await go(tester, AppRoutes.teamReport(reportId));
      expect(find.text('Asked for money'), findsOneWidget, reason: 'it was in use all the time');

      Future<void> awayFor(Duration d) async {
        for (final AppLifecycleState s in <AppLifecycleState>[AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
          tester.binding.handleAppLifecycleStateChanged(s);
        }
        now = now.add(d);
        for (final AppLifecycleState s in <AppLifecycleState>[AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
          tester.binding.handleAppLifecycleStateChanged(s);
        }
        await tester.pumpAndSettle();
      }

      await awayFor(const Duration(minutes: 1));
      expect(find.text('Asked for money'), findsOneWidget);
      await awayFor(const Duration(minutes: 3));
      expect(find.text('Is it you?'), findsOneWidget);
    });

    test('leaving the pages closes it a little later, and signing out at once', () async {
      DateTime clock = DateTime(2026);
      final TeamLock lock = TeamLock(ask: () async => LockAnswer.yes, now: () => clock)..enter();
      await lock.open();
      lock.leave();
      clock = clock.add(const Duration(minutes: 1));
      lock.enter();
      expect(lock.isOpen, isTrue);
      lock.leave();
      clock = clock.add(const Duration(minutes: 3));
      lock.enter();
      expect(lock.isOpen, isFalse);
      await lock.open();
      lock.close();
      expect(lock.isOpen, isFalse);
    });
  });

  group('the list', () {
    testWidgets('serious reports and hidden profiles come first, then the oldest', (WidgetTester tester) async {
      await open(tester);
      expect(find.text('5 are waiting'), findsOneWidget);
      expect(find.text('The oldest one came 5 hours ago'), findsOneWidget);
      double y(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(y('Look at these first'), lessThan(y('Iqbal, 31')));
      expect(y('Iqbal, 31'), lessThan(y('Imran, 33')), reason: 'older of the two');
      expect(y('Imran, 33'), lessThan(y('Then these')));
      expect(y('Then these'), lessThan(y('Huma, 24')));
      expect(y('Huma, 24'), lessThan(y('Adeeba, 25')));
      await tapOn(tester, 'team_show_questions');
      expect(find.text('For a scholar'), findsOneWidget);
      expect(find.text('Imran, 33'), findsNothing);
    });

    testWidgets('a reviewer has no chats there', (WidgetTester tester) async {
      await open(tester, role: 'reviewer', inbox: TeamInbox(reports: work.reports));
      expect(find.byKey(const Key('team_show_chats')), findsNothing);
      expect(find.text('1 is waiting'), findsOneWidget);
    });

    testWidgets('with nothing to do it says so', (WidgetTester tester) async {
      await open(tester, inbox: const TeamInbox());
      expect(find.byKey(const Key('team_all_done')), findsOneWidget);
      expect(find.textContaining('are on the admin website'), findsOneWidget);
    });

    testWidgets('a notification for the team loads the list again', (WidgetTester tester) async {
      await open(tester, inbox: const TeamInbox());
      NotificationItem news(String id) =>
          NotificationItem(id: id, type: NotificationType.fromServer('team_report'), title: 'New report', body: '', createdAt: DateTime.now());
      backend.notifications.add(<NotificationItem>[news('1')]);
      await tester.pumpAndSettle();
      backend.teamInbox = work;
      backend.notifications.add(<NotificationItem>[news('1'), news('2')]);
      await tester.pumpAndSettle();
      expect(find.text('Imran, 33'), findsOneWidget);
    });

    testWidgets('one that could not load offers to try again', (WidgetTester tester) async {
      await open(tester, unlock: false, offline: true);
      await tapOn(tester, 'team_unlock');
      expect(find.byKey(const Key('team_list')), findsNothing);
      backend.offline = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('team_list')), findsOneWidget);
    });
  });

  group('a report', () {
    testWidgets('hiding comes first, and the report stays open until it is closed', (WidgetTester tester) async {
      await open(tester);
      await go(tester, AppRoutes.teamReport(reportId));
      expect(find.textContaining('2 different members reported Imran.'), findsOneWidget);
      expect(find.textContaining('after 3 reports'), findsOneWidget);
      await tapOn(tester, 'team_hide');
      expect(backend.calls, contains('holdProfile:imran:Checking a report: Asked for money'));
      expect(find.byKey(const Key('team_show_again')), findsOneWidget);
      await tapOn(tester, 'team_uphold');
      expect(backend.calls, contains('resolveReport:$reportId:uphold'));
      expect(backend.calls, isNot(contains('releaseHold:imran')));
      expect(at(), AppRoutes.team);
    });

    testWidgets('when nothing was wrong with a hidden member, it asks to show them again', (WidgetTester tester) async {
      await open(tester, inbox: TeamInbox(reports: <TeamReport>[report(held: true, live: false)]));
      await go(tester, AppRoutes.teamReport(reportId));
      await tapOn(tester, 'team_dismiss');
      expect(backend.calls, isNot(contains('resolveReport:$reportId:dismiss')));
      await tapOn(tester, 'team_show_too');
      expect(backend.calls, containsAllInOrder(<String>['resolveReport:$reportId:dismiss', 'releaseHold:imran']));
    });

    testWidgets('one someone else closed says so', (WidgetTester tester) async {
      await open(tester, inbox: const TeamInbox());
      await go(tester, AppRoutes.teamReport(reportId));
      expect(find.byKey(const Key('team_gone')), findsOneWidget);
    });
  });

  group('a profile', () {
    testWidgets('shows what to look at, marks the number, and approves the version on screen', (WidgetTester tester) async {
      await open(tester);
      await go(tester, AppRoutes.teamProfile('iqbal'));
      expect(find.byKey(const Key('team_checks')), findsOneWidget);
      expect(find.text('Lucknow, Uttar Pradesh, India'), findsOneWidget);
      await tapOn(tester, 'team_approve');
      expect(backend.calls, contains('reviewProfile:iqbal:approve:4'));
      expect(at(), AppRoutes.team);
      expect(find.text('Iqbal, 31'), findsNothing);
    });

    testWidgets('asks for changes with a ready sentence, in English for the server', (WidgetTester tester) async {
      AppStrings.current = AppLanguage.hinglish;
      addTearDown(() => AppStrings.current = AppLanguage.english);
      await open(tester);
      store.setLanguage(AppLanguage.hinglish);
      await tester.pumpAndSettle();
      await go(tester, AppRoutes.teamProfile('iqbal'));
      await tapOn(tester, 'team_changes');
      expect(tester.widget<ElevatedButton>(find.byKey(const Key('team_reason_send'))).onPressed, isNull, reason: 'a reason is needed');
      await tapOn(tester, 'team_reason_0');
      await tapOn(tester, 'team_reason_send');
      expect(backend.calls, contains('reviewProfile:iqbal:changes:4:${teamChangeReasons.first}'));
    });

    testWidgets('a photo marked for a new one goes with the message, and cannot be approved', (WidgetTester tester) async {
      await open(tester);
      await go(tester, AppRoutes.teamProfile('iqbal'));
      await tester.tapAt(tester.getCenter(find.byKey(const Key('team_photo_0'))));
      await tester.pumpAndSettle();
      expect(tester.widget<ElevatedButton>(find.byKey(const Key('team_approve'))).onPressed, isNull);
      await tapOn(tester, 'team_changes');
      await tester.enterText(find.byKey(const Key('team_reason_own')), 'Please send a photo without sunglasses.');
      await tester.pumpAndSettle();
      await tapOn(tester, 'team_reason_send');
      expect(backend.calls, contains('reviewProfile:iqbal:changes:4:Please send a photo without sunglasses.:photos/iqbal/1.jpg'));
    });

    testWidgets('one that changed meanwhile is loaded again, not left', (WidgetTester tester) async {
      await open(tester);
      await go(tester, AppRoutes.teamProfile('iqbal'));
      backend.failOn = 'reviewProfile';
      await tapOn(tester, 'team_approve');
      expect(at(), AppRoutes.teamProfile('iqbal'));
      expect(backend.calls.where((String c) => c == 'getTeamProfile:iqbal'), hasLength(2));
    });

    testWidgets('a hidden member can be shown again, and has nothing to approve', (WidgetTester tester) async {
      await open(tester);
      await tapOn(tester, 'team_held_zaid');
      expect(at(), AppRoutes.teamProfile('zaid'));
      expect(find.byKey(const Key('team_approve')), findsNothing);
      await tapOn(tester, 'team_show_again');
      expect(backend.calls, contains('releaseHold:zaid'));
    });

    test('numbers, links and handles are marked, ordinary words are not', () {
      String marked(String text) => teamContactWords.allMatches(text).map((RegExpMatch m) => m[0]!).join('|');
      expect(marked('Call me on 98765 43210 or +91-98765-43210.'), '98765 43210|+91-98765-43210');
      expect(marked('Write to a.b@mail.com, www.me.in or @my_name'), 'a.b@mail.com|www.me.in|@my_name');
      expect(marked('Born in 1998, 5 brothers, B.Tech 2020, salary 12.5 LPA'), '');
      expect(teamMarked('Call 98765 43210 now', const TextStyle()).toPlainText(), 'Call 98765 43210 now');
    });
  });

  group('ID and live photo', () {
    testWidgets('both are approved as the very files on screen', (WidgetTester tester) async {
      await open(tester);
      await go(tester, AppRoutes.teamFiles('adeeba'));
      expect(find.text('14 March 2001'), findsOneWidget);
      expect(find.textContaining('11:20'), findsOneWidget);
      expect(find.textContaining('made-up place'), findsOneWidget);
      await down(tester, find.textContaining('Earlier uploads are on the admin website.'));
      backend.teamProfiles['adeeba'] = adeeba(waiting: false);
      await tapOn(tester, 'team_match');
      expect(backend.calls, containsAll(<String>['reviewDocument:adeeba:name-proof:approve:id.jpg', 'reviewDocument:adeeba:live-photo:approve:live.jpg']));
      expect(at(), AppRoutes.team);
    });

    testWidgets('a new one is asked for the file that is wrong', (WidgetTester tester) async {
      await open(tester);
      await go(tester, AppRoutes.teamFiles('adeeba'));
      await tapOn(tester, 'team_ask_new');
      await tapOn(tester, 'team_again_live-photo');
      expect(find.byKey(const Key('team_reason_1')), findsNothing, reason: 'the sentences about papers do not fit a photo');
      await tapOn(tester, 'team_reason_0');
      await tapOn(tester, 'team_reason_send');
      expect(backend.calls, contains('reviewDocument:adeeba:live-photo:resubmit:live.jpg:Your face is not clear in the live photo. Please take it again in good light.'));
      expect(at(), AppRoutes.teamFiles('adeeba'), reason: 'the ID still waits');
    });

    testWidgets('nothing can be approved that did not open', (WidgetTester tester) async {
      await open(tester);
      backend.failOn = 'documentUrls:adeeba:live-photo';
      await go(tester, AppRoutes.teamFiles('adeeba'));
      expect(tester.widget<ElevatedButton>(find.byKey(const Key('team_match'))).onPressed, isNull);
      await tester.tap(find.byIcon(Icons.refresh_rounded));
      await tester.pumpAndSettle();
      expect(tester.widget<ElevatedButton>(find.byKey(const Key('team_match'))).onPressed, isNotNull);
    });

    testWidgets('another document is decided on its own, and a PDF opens outside', (WidgetTester tester) async {
      await open(tester);
      backend.teamProfiles['adeeba'] = adeeba(extra: true);
      await go(tester, AppRoutes.teamFiles('adeeba'));
      await down(tester, find.byKey(const Key('team_ok_education-proof')));
      expect(find.byIcon(Icons.picture_as_pdf_outlined), findsOneWidget);
      await tapOn(tester, 'team_ok_education-proof');
      expect(backend.calls, contains('reviewDocument:adeeba:education-proof:approve:degree.pdf'));
      expect(backend.calls, isNot(contains('reviewDocument:adeeba:name-proof:approve:id.jpg')));
    });
  });

  group('a chat', () {
    testWidgets('a ready answer is put in the box to read first, then sent as the team', (WidgetTester tester) async {
      await open(tester);
      await go(tester, AppRoutes.teamChat('huma'));
      expect(find.text('Huma sees "MyQalb team", never your name.'), findsOneWidget);
      await tapOn(tester, 'team_ready_0');
      expect(backend.calls.where((String c) => c.startsWith('replyAsTeam')), isEmpty);
      expect(find.byKey(const Key('team_ready_0')), findsNothing);
      await tapOn(tester, 'team_send');
      expect(backend.calls, contains('replyAsTeam:huma:Open Me, then Family Circle, then Invite family. Send the code to your wali.'));
      expect(find.textContaining('Invite family'), findsOneWidget, reason: 'it stands in the chat now');
    });

    testWidgets('an answer that could not be sent stays in the box', (WidgetTester tester) async {
      await open(tester);
      await go(tester, AppRoutes.teamChat('huma'));
      await tester.enterText(find.byKey(const Key('team_input')), 'Wa alaikum assalam');
      await tester.pumpAndSettle();
      backend.failOn = 'replyAsTeam';
      await tapOn(tester, 'team_send');
      expect(find.widgetWithText(TextField, 'Wa alaikum assalam'), findsOneWidget);
    });

    testWidgets('it can be closed without an answer', (WidgetTester tester) async {
      await open(tester);
      await go(tester, AppRoutes.teamChat('huma'));
      await tapOn(tester, 'team_chat_done');
      expect(backend.calls, contains('closeTeamThread:huma'));
      expect(at(), AppRoutes.team);
      expect(find.text('Huma, 24'), findsNothing);
    });
  });

  group('a community question', () {
    testWidgets('goes to the right people, with a topic that belongs to them', (WidgetTester tester) async {
      await open(tester);
      await go(tester, AppRoutes.teamQuestion('q1'));
      expect(find.text('Send to scholars'), findsOneWidget);
      await tapOn(tester, 'team_who');
      await tapOn(tester, 'team_pick_legal');
      expect(find.text('Send to lawyers'), findsOneWidget);
      await tapOn(tester, 'team_topic');
      await tapOn(tester, 'team_pick_nikahnama');
      await tapOn(tester, 'team_accept');
      expect(backend.calls, contains('decideQuestion:q1:accept:legal/nikahnama'));
      expect(at(), AppRoutes.team);
    });

    testWidgets('is declined with a reason', (WidgetTester tester) async {
      await open(tester);
      await go(tester, AppRoutes.teamQuestion('q1'));
      await tapOn(tester, 'team_decline');
      await tapOn(tester, 'team_reason_5');
      await tapOn(tester, 'team_reason_send');
      expect(backend.calls, contains('decideQuestion:q1:decline:${teamDeclineReasons.last}'));
    });
  });

  group('team settings', () {
    testWidgets('open without the lock, and reports have no switch', (WidgetTester tester) async {
      await open(tester, unlock: false);
      await tapOn(tester, 'team_settings');
      expect(find.text('Always on'), findsOneWidget);
      await tapOn(tester, 'team_tell_teamQuestions');
      expect(store.wantsNotification('teamQuestions'), isFalse);
      await tapOn(tester, 'team_make_profile');
      expect(at(), AppRoutes.quickStart);
    });

    testWidgets('a reviewer has no switch for chats, and a member no second account section', (WidgetTester tester) async {
      await open(tester, role: 'reviewer', stage: ReviewStage.approved, draft: member);
      await go(tester, AppRoutes.teamSettings);
      expect(find.byKey(const Key('team_tell_teamChats')), findsNothing);
      expect(find.byKey(const Key('team_sign_out')), findsNothing);
    });
  });

  test('the ready sentences are the same as on the admin website, and members read them in their language', () {
    final String queue = File('admin/src/pages/ReviewQueue.tsx').readAsStringSync();
    final String documents = File('admin/src/pages/Documents.tsx').readAsStringSync();
    final String questions = File('admin/src/qa.ts').readAsStringSync();
    void same(Iterable<String> texts, String source) {
      for (final String t in texts) {
        expect(source.replaceAll(r"\'", "'"), contains(t));
        expect(AppStrings.table, contains(t));
      }
    }

    same(teamChangeReasons, queue);
    same(teamRejectReasons, queue);
    same(teamFileReasons.keys, documents);
    same(teamDeclineReasons, questions);
  });

  test('every text the server sends to the team has a translation', () {
    final String rules = File('functions/src/rules.ts').readAsStringSync();
    for (final String t in <String>[
      'A phone number in their text', 'Links, emails or social handles in their text', 'Money, loans or investing in their text', 'No name',
      'Under 18. This profile must be rejected.', 'A groom under 21. This profile must be rejected.', 'Very young. Look at the date of birth on the ID.', 'No government ID yet', 'No live photo yet',
      'Profile held for your check', 'New profile to check', 'A new member is live. Open it to check them.', 'It stays hidden until you check it.',
      'Changes to check', 'A document to check', 'New report', 'New report, high priority', 'A member wrote to the team', 'New community question',
    ]) {
      expect(rules, contains(t));
      expect(AppStrings.table, contains(t), reason: t);
    }
  });

  test('the list and a member read what the server sends', () {
    final TeamInbox i = TeamInbox.fromJson(<String, dynamic>{
      'reports': <dynamic>[<String, dynamic>{'id': reportId, 'uid': 'a', 'name': 'A', 'reason': 'Fake profile', 'high': false, 'reports': 2, 'at': 5000}],
      'profiles': <dynamic>[<String, dynamic>{'uid': 'b', 'name': 'B', 'kind': 'files', 'files': <dynamic>['live-photo'], 'at': 1000}],
      'chats': <dynamic>[], 'questions': <dynamic>[<String, dynamic>{'id': 'q', 'text': 'x', 'category': 'nikah', 'madhab': 'hanafi', 'public': false, 'at': 3000}],
      'held': <dynamic>[<String, dynamic>{'uid': 'c', 'name': 'C'}], 'reportsToHide': 3,
    });
    expect(i.waiting, 3);
    expect(i.oldest, DateTime.fromMillisecondsSinceEpoch(1000));
    expect(i.profiles.single.kind, TeamProfileKind.files);
    expect(i.questions.single.public, isFalse);
    expect(i.report(reportId)?.reports, 2);
    final TeamProfile p = TeamProfile.fromJson(<String, dynamic>{
      'uid': 'b', 'name': 'B', 'born': DateTime.utc(2001, 3, 14).millisecondsSinceEpoch, 'waiting': <String, dynamic>{'version': 3, 'kind': 'edit', 'holdReasons': <dynamic>[]},
      'facts': <String, dynamic>{'aboutMe': ' Hi '}, 'documents': <dynamic>[<String, dynamic>{'type': 'live-photo', 'status': 'approved', 'waiting': false, 'count': 1, 'capture': <String, dynamic>{'at': 9, 'place': 'Pune', 'mocked': true}}],
    });
    expect(p.version, 3);
    expect(p.isEdit, isTrue);
    expect(p.born?.day, 14);
    expect(p.fact('aboutMe'), 'Hi');
    expect(p.document('live-photo')?.approved, isTrue);
    expect(p.document('live-photo')?.capture?.mocked, isTrue);
  });

  group('small phone, large text', () {
    final Map<String, String> pages = <String, String>{
      'list': AppRoutes.team, 'report': AppRoutes.teamReport(reportId), 'profile': AppRoutes.teamProfile('iqbal'),
      'files': AppRoutes.teamFiles('adeeba'), 'chat': AppRoutes.teamChat('huma'), 'question': AppRoutes.teamQuestion('q1'),
      'settings': AppRoutes.teamSettings, 'finished work': AppRoutes.teamReport('gone.0123456789abcdef'),
    };
    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('every page holds in ${language.name}', (WidgetTester tester) async {
        AppStrings.current = language;
        addTearDown(() => AppStrings.current = AppLanguage.english);
        await open(tester, size: const Size(320, 640), text: 1.5, unlock: false);
        store.setLanguage(language);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'the lock');
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await tapOn(tester, 'team_unlock');
        backend.teamProfiles['adeeba'] = adeeba(extra: true);
        for (final MapEntry<String, String> p in pages.entries) {
          if (at() != p.value) await go(tester, p.value);
          expect(at(), p.value);
          expect(tester.takeException(), isNull, reason: p.key);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline), reason: p.key);
          final Finder list = find.byType(Scrollable).first;
          for (int i = 0; i < 6; i++) {
            await tester.drag(list, const Offset(0, -420), warnIfMissed: false);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: '${p.key}, further down');
          }
          await tester.pump(const Duration(seconds: 1));
        }
      });
    }
  });
}
