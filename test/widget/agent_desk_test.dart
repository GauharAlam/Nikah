// The app of an agent, and of the people they add, on the production store with
// a fake server: how each gets in, what they can do, and what they never see.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/data/backend.dart';
import 'package:nikah_app/l10n/app_strings.dart';
import 'package:nikah_app/main.dart';
import 'package:nikah_app/models/agent_desk.dart';
import 'package:nikah_app/models/notification_item.dart';
import 'package:nikah_app/models/ward_profile.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:nikah_app/screens/agent/agent_parts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_backend.dart';

AgentPerson person(String id, AgentStep step, {bool counts = false, int points = 0}) => AgentPerson(
      id: id,
      name: 'Person $id',
      city: 'Patna',
      step: step,
      age: step == AgentStep.waiting ? 24 : null,
      hint: step == AgentStep.waiting ? '4321' : '',
      expiresAt: step == AgentStep.waiting ? DateTime.now().add(const Duration(days: 9, hours: 2)) : null,
      points: points,
      showsCounts: counts,
    );

AgentDesk desk({List<AgentPerson> people = const <AgentPerson>[], int waitingMax = 20, int points = 0, int pointsEach = 50, int refused = 0}) => AgentDesk(
      name: 'Salma Bano',
      city: 'Lucknow',
      phone: '+919800000001',
      people: people,
      waitingMax: waitingMax,
      points: points,
      pointsEach: pointsEach,
      refused: refused,
    );

const AgentOffer offer = AgentOffer(agent: 'Salma Bano', name: 'Aisha Khan', city: 'Patna', state: 'Bihar');

void main() {
  late FakeBackend backend;
  late RemoteAppStore store;
  late GoRouter router;

  Future<void> open(
    WidgetTester tester, {
    AgentDesk? page,
    bool claim = false,
    bool invited = false,
    AgentOffer? added,
    AccountState account = const AccountState(stage: ReviewStage.draft),
    bool approved = false,
    Map<String, dynamic>? draft,
    String phone = '+919800000001',
  }) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{AppStore.kWelcomeSeen: true, 'bk_pledge_me': true});
    backend = FakeBackend()
      ..agentDesk = page
      ..invitedAgent = invited
      ..agentOffer = added
      ..draft = draft;
    store = RemoteAppStore(await SharedPreferences.getInstance(), backend);
    addTearDown(store.dispose);
    router = buildRouter(store);
    await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(value: store, child: NikahApp(router: router, intro: false)));
    backend.auth.add(AuthUser(uid: 'me', phone: phone, isAgent: claim, isApproved: approved));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    backend.account.add(account);
    // The splash has a spinner, so it is stepped past before settling.
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  String at() => router.state.uri.path;

  Future<void> tapOn(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  Future<void> write(WidgetTester tester, String key, String text) async {
    final Finder field = find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextFormField));
    await tester.ensureVisible(field);
    await tester.enterText(field, text);
    await tester.pump();
  }

  group('an agent', () {
    testWidgets('signs in with the number the team added and gets their own page, never one of a member', (WidgetTester tester) async {
      await open(tester, invited: true, page: desk());
      expect(backend.calls, containsAllInOrder(<String>['takeUpInvites', 'refreshClaims', 'getAgentDesk']));
      expect(at(), AppRoutes.agentHome);
      expect(find.text('Salma Bano'), findsOneWidget);
      // Nobody added yet: the three steps of the work.
      expect(find.text('How it works'), findsOneWidget);
      for (final String page in <String>[
        AppRoutes.homeDiscovery, AppRoutes.homeProposals, AppRoutes.quickStart, AppRoutes.onboarding, AppRoutes.search, AppRoutes.settings,
        AppRoutes.expertHome, AppRoutes.team, AppRoutes.addedBy, AppRoutes.agentShare,
      ]) {
        router.go(page);
        await tester.pumpAndSettle();
        expect(at(), AppRoutes.agentHome, reason: page);
      }
    });

    testWidgets('is not asked for an email and password, which they can set later', (WidgetTester tester) async {
      await open(tester, claim: true, page: desk());
      expect(store.loginStep, LoginStep.none);
      await tapOn(tester, 'agent_tab_me');
      expect(at(), AppRoutes.agentMe);
      await tester.scrollUntilVisible(find.byKey(const Key('agent_login')), 200);
      await tapOn(tester, 'agent_login');
      expect(at(), AppRoutes.settingsLogin);
    });

    testWidgets('sees the step of each person, and only those at one step after a tap', (WidgetTester tester) async {
      await open(tester, claim: true, page: desk(points: 100, refused: 2, people: <AgentPerson>[
        person('a', AgentStep.waiting), person('b', AgentStep.filling), person('c', AgentStep.checking),
        person('d', AgentStep.live, points: 50), person('e', AgentStep.private), person('f', AgentStep.notLive),
      ]));
      expect(tester.widget<Text>(find.byKey(const Key('agent_points'))).data, '100');
      Finder count(String name, String n) => find.descendant(of: find.byKey(Key('agent_count_$name')), matching: find.text(n));
      expect(count('waiting', '1'), findsOneWidget);
      expect(count('going', '2'), findsOneWidget);
      expect(count('live', '1'), findsOneWidget);
      await tapOn(tester, 'agent_count_going');
      expect(find.text('Person b'), findsOneWidget);
      expect(find.text('Person c'), findsOneWidget);
      expect(find.text('Person a'), findsNothing);
      await tapOn(tester, 'agent_count_going');
      await tester.scrollUntilVisible(find.byKey(const Key('agent_refused')), 200);
      expect(find.text('2 people said no.'), findsOneWidget);
    });

    testWidgets('sees numbers only of someone who allows it', (WidgetTester tester) async {
      await open(tester, claim: true, page: desk(people: <AgentPerson>[person('a', AgentStep.live, counts: true), person('b', AgentStep.live)]));
      backend.agentCounts = const AgentCounts(sent: 3, received: 8, matches: 1);
      await tapOn(tester, 'agent_person_a');
      expect(backend.calls, contains('agentPerson:a'));
      expect(find.byKey(const Key('agent_person_counts')), findsOneWidget);
      expect(find.text('8'), findsOneWidget);
      await tester.tapAt(const Offset(20, 40));
      await tester.pumpAndSettle();
      await tapOn(tester, 'agent_person_b');
      expect(backend.calls, isNot(contains('agentPerson:b')));
      expect(find.byKey(const Key('agent_person_counts')), findsNothing);
      // Live: nothing to send, and nobody to take out.
      expect(find.byKey(const Key('agent_whatsapp')), findsNothing);
      expect(find.byKey(const Key('agent_remove')), findsNothing);
    });

    testWidgets('takes out someone who has not said yes', (WidgetTester tester) async {
      await open(tester, claim: true, page: desk(people: <AgentPerson>[person('a', AgentStep.waiting)]));
      await tapOn(tester, 'agent_person_a');
      expect(find.textContaining('10 days left'), findsOneWidget);
      await tapOn(tester, 'agent_remove');
      backend.agentDesk = desk();
      await tapOn(tester, 'agent_remove_yes');
      expect(backend.calls, contains('agentRemove:a'));
      expect(find.text('Person a'), findsNothing);
    });

    testWidgets('cannot add more while too many are waiting', (WidgetTester tester) async {
      await open(tester, claim: true, page: desk(waitingMax: 1, people: <AgentPerson>[person('a', AgentStep.waiting)]));
      await tapOn(tester, 'agent_add');
      expect(at(), AppRoutes.agentHome);
      expect(find.textContaining('still waiting to say yes'), findsOneWidget);
    });

    testWidgets('must fill in every detail and have asked the person before adding them', (WidgetTester tester) async {
      await open(tester, claim: true, page: desk());
      await tapOn(tester, 'agent_add');
      expect(at(), AppRoutes.agentAdd);
      await tapOn(tester, 'agent_save');
      for (final String line in <String>[
        'Choose one.', 'Enter a name.', 'Choose their city.', 'Write a mobile number of 10 digits.',
        'MyQalb is for people with a degree, or studying for one.', 'Ask them first. Add them only when they agree.',
      ]) {
        expect(find.text(line), findsOneWidget, reason: line);
      }
      expect(backend.calls.where((String c) => c.startsWith('agentAdd')), isEmpty);
    });

    testWidgets('adds someone with a few details, then sends them the link', (WidgetTester tester) async {
      await open(tester, claim: true, page: desk());
      await tapOn(tester, 'agent_add');
      await tapOn(tester, 'agent_bride');
      await write(tester, 'agent_name', 'Aisha Khan');
      await write(tester, 'agent_age', '24');
      await tapOn(tester, 'agent_city');
      Future<void> pick(String row, String search, String option) async {
        await tester.tap(find.text(row).last);
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('option_search')), search);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ListTile, option).first);
        await tester.pumpAndSettle();
      }

      await pick('State / Region', 'Bihar', 'Bihar');
      await pick('City', 'Patna', 'Patna');
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      await write(tester, 'agent_phone', '9876544321');
      await tapOn(tester, 'agent_graduate');
      await tapOn(tester, 'agent_agreed');

      // The server's answer is shown in place, and nothing typed is lost.
      backend.failNext = const BackendException('You have already added this number.', code: 'already-exists');
      await tapOn(tester, 'agent_save');
      expect(tester.widget<Text>(find.byKey(const Key('agent_error'))).data, 'You have already added this number.');

      await tapOn(tester, 'agent_save');
      expect(
        backend.calls,
        contains('agentAdd:{"name":"Aisha Khan","gender":"female","age":24,"city":"Patna","state":"Bihar","phone":"9876544321","graduate":true,"agreed":true}'),
      );
      expect(find.byKey(const Key('agent_added')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('agent_message'))).data, allOf(contains('ends with 4321'), isNot(contains('9876544321'))));
      await tapOn(tester, 'agent_again');
      expect(find.text('Aisha Khan'), findsNothing);
    });

    testWidgets('sees that no points are promised when the team set none', (WidgetTester tester) async {
      await open(tester, claim: true, page: desk(pointsEach: 0));
      expect(find.textContaining('points for each'), findsNothing);
      expect(find.text('See how it goes'), findsOneWidget);
    });

    testWidgets('loses the page the moment the team switches them off', (WidgetTester tester) async {
      await open(tester, claim: true, page: desk());
      expect(at(), AppRoutes.agentHome);
      backend.account.add(const AccountState(stage: ReviewStage.draft, agent: false));
      await tester.pumpAndSettle();
      expect(store.agentDesk, isNull);
      expect(at(), isNot(startsWith(AppRoutes.agentHome)));
    });

    testWidgets('gets the list again when somebody says yes', (WidgetTester tester) async {
      await open(tester, claim: true, page: desk(people: <AgentPerson>[person('a', AgentStep.waiting)]));
      backend.notifications.add(const <NotificationItem>[]);
      await tester.pumpAndSettle();
      backend.agentDesk = desk(people: <AgentPerson>[person('a', AgentStep.filling)]);
      backend.notifications.add(<NotificationItem>[
        NotificationItem(id: 'n', type: NotificationType.agent, title: 'Someone you added said yes', body: '', createdAt: DateTime.now()),
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Filling the form'), findsOneWidget);
    });

    testWidgets('every page fits a small phone with large text, in every language', (WidgetTester tester) async {
      addTearDown(() => AppStrings.current = AppLanguage.english);
      await open(tester, claim: true, page: desk(points: 1250, refused: 3, people: <AgentPerson>[for (final AgentStep s in AgentStep.values) person(s.name, s, counts: s == AgentStep.live, points: s == AgentStep.live ? 50 : 0)]));
      backend.agentCounts = const AgentCounts(sent: 30, received: 80, matches: 4);
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      for (final AppLanguage l in AppLanguage.values) {
        store.setLanguage(l);
        for (final String p in <String>[AppRoutes.agentMe, AppRoutes.agentAdd, AppRoutes.agentHome]) {
          router.go(p);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$l $p');
        }
        for (final AgentStep s in AgentStep.values) {
          final Finder row = find.byKey(Key('agent_person_${s.name}'));
          await tester.scrollUntilVisible(row, 120, scrollable: find.byType(Scrollable).first);
          await tester.ensureVisible(row);
          await tester.pumpAndSettle();
          tester.widget<InkWell>(find.descendant(of: row, matching: find.byType(InkWell)).first).onTap!();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$l ${s.name}');
          router.pop();
          await tester.pumpAndSettle();
        }
      }
    });

    test('the message names the number to use, and never holds the whole of it', () {
      final String text = agentInvite(name: 'Aisha Khan', hint: '4321', agent: 'Salma Bano');
      expect(text, contains('Assalamu alaikum Aisha Khan'));
      expect(text, contains('ends with 4321'));
      expect(text, contains('Continue with phone number'));
      final Uri link = whatsAppLink(text, phone: '9876544321');
      expect(link.toString(), startsWith('https://wa.me/919876544321?text='));
      expect(link.queryParameters['text'], text);
      expect(whatsAppLink(text).path, '/');
    });

    test('the message quotes the button as the app shows it in each language', () {
      addTearDown(() => AppStrings.current = AppLanguage.english);
      for (final AppLanguage l in AppLanguage.values) {
        AppStrings.current = l;
        expect(agentInvite(name: 'A', hint: '1', agent: 'B'), contains('"${tr('Continue with phone number')}"'), reason: l.label);
      }
    });
  });

  group('someone an agent added', () {
    testWidgets('is asked before anything else, and a yes fills in what was written', (WidgetTester tester) async {
      await open(tester, added: offer);
      expect(at(), AppRoutes.addedBy);
      expect(find.text('Salma Bano added you to MyQalb'), findsOneWidget);
      expect(find.text('Patna, Bihar'), findsOneWidget);
      router.go(AppRoutes.homeDiscovery);
      await tester.pumpAndSettle();
      expect(at(), AppRoutes.addedBy);
      await tapOn(tester, 'added_by_yes');
      // How many proposals they have stays theirs unless they switch it on.
      expect(backend.calls, contains('agentAnswer:true:false'));
      expect(store.agentOffer, isNull);
      expect(at(), isNot(AppRoutes.addedBy));
      final WardProfile p = store.profile!;
      expect(<Object>[p.displayName, p.gender, p.hasGender, p.city, p.homeState, p.country], <Object>['Aisha Khan', Gender.female, true, 'Patna', 'Bihar', 'India']);
      // Not a profile yet: the first page shows it, to be corrected.
      expect(p.quickStart, isFalse);
    });

    testWidgets('can read the question on a small phone with large text, in every language', (WidgetTester tester) async {
      addTearDown(() => AppStrings.current = AppLanguage.english);
      await open(tester, added: offer);
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      for (final AppLanguage l in AppLanguage.values) {
        store.setLanguage(l);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: l.label);
        expect(find.byKey(const Key('added_by_yes')).hitTestable(), findsOneWidget, reason: l.label);
      }
    });

    testWidgets('can let the agent see their numbers', (WidgetTester tester) async {
      await open(tester, added: offer);
      await tapOn(tester, 'added_by_counts');
      await tapOn(tester, 'added_by_yes');
      expect(backend.calls, contains('agentAnswer:true:true'));
    });

    testWidgets('goes on alone after a no, with nothing filled in', (WidgetTester tester) async {
      await open(tester, added: offer);
      await tapOn(tester, 'added_by_no');
      expect(backend.calls, contains('agentAnswer:false:false'));
      expect(at(), isNot(AppRoutes.addedBy));
      expect(store.profile?.displayName ?? '', isEmpty);
    });

    testWidgets('is not stuck when the agent took it back meanwhile', (WidgetTester tester) async {
      await open(tester, added: offer);
      backend.failNext = const BackendException('This is not open any more.', code: 'not-found');
      await tapOn(tester, 'added_by_yes');
      expect(store.agentOffer, isNull);
      expect(store.profile?.displayName ?? '', isEmpty);
    });

    testWidgets('who joined with Google is asked once their number is verified', (WidgetTester tester) async {
      await open(tester, phone: '');
      expect(backend.calls, isNot(contains('takeUpInvites')));
      backend.agentOffer = offer;
      backend.auth.add(const AuthUser(uid: 'me', phone: '+919876544321'));
      await tester.pumpAndSettle();
      expect(at(), AppRoutes.addedBy);
    });

    testWidgets('changes later what the agent sees', (WidgetTester tester) async {
      await open(
        tester,
        approved: true,
        draft: const WardProfile(displayName: 'Aisha', quickStart: true).toJson(),
        account: const AccountState(stage: ReviewStage.approved, agentLink: AgentLink(name: 'Salma Bano', share: AgentShare.status)),
      );
      router.go(AppRoutes.agentShare);
      await tester.pumpAndSettle();
      expect(at(), AppRoutes.agentShare);
      await tapOn(tester, 'agent_share_none');
      expect(backend.calls, contains('agentShare:none'));
      // A member never reaches the pages of an agent, nor the question.
      for (final String page in <String>[AppRoutes.agentHome, AppRoutes.agentAdd, AppRoutes.addedBy]) {
        router.go(page);
        await tester.pumpAndSettle();
        expect(at(), AppRoutes.homeDiscovery, reason: page);
      }
    });
  });
}
