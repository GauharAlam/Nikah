// The Community tab, on the production store with a fake server.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/data/backend.dart';
import 'package:nikah_app/models/qa.dart';
import 'package:nikah_app/models/support.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:nikah_app/screens/community_screen.dart';
import 'package:nikah_app/screens/expert_screen.dart';
import 'package:nikah_app/screens/home_shell.dart';
import 'package:nikah_app/screens/profile_screen.dart';
import 'package:nikah_app/screens/qa_screens.dart';
import 'package:nikah_app/screens/support_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_backend.dart';

QaItem _answered(String id, {String category = 'nikah', String madhab = 'hanafi', String name = 'Ahmed', int helpful = 3}) =>
    QaItem(
      id: id,
      category: category,
      madhab: madhab,
      text: 'Question $id about the mahr and the nikah?',
      status: QaStatus.published,
      publishedAt: DateTime.now().subtract(const Duration(hours: 3)),
      helpful: helpful,
      answer: QaAnswer(
        body: 'The answer.',
        references: const <QaReference>[
          QaReference(type: 'quran', source: 'An-Nisa', detail: '4:4'),
          QaReference(type: 'hadith', source: 'Bukhari', detail: '5135'),
        ],
        name: name,
        title: 'Mufti',
        madhab: madhab,
      ),
    );

const QaExpert _mufti = QaExpert(
    id: 'e1', name: 'Ahmed', title: 'Mufti', madhab: 'hanafi', languages: <String>['Urdu', 'Hindi'], answered: 12,
    about: 'Teaches fiqh.', institution: 'Darul Uloom');
const QaExpert _advocate = QaExpert(
    id: 'e2', name: 'Nasreen', title: 'Advocate', madhab: qaLegal, city: 'Delhi', enrolment: 'D/123/2015',
    barCouncil: 'Bar Council of Delhi');
const QaExpert _counsellor = QaExpert(
    id: 'e4', name: 'Sana', title: 'Counsellor', madhab: qaAdvisor, city: 'Pune',
    studies: <ExpertStudy>[ExpertStudy(course: 'MA Psychology', place: 'Jamia', year: 2014)],
    work: <ExpertWork>[
      ExpertWork(role: 'Family counsellor', place: 'City Centre', from: 2016),
      ExpertWork(role: 'Teacher', place: 'City School', from: 2014, to: 2016),
      ExpertWork(role: 'Volunteer', place: 'Women Aid'),
    ]);

void main() {
  late FakeBackend backend;
  late RemoteAppStore store;

  /// From the top of the Me tab.
  Future<void> tapOnSupport(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('me_support')));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> tapOn(WidgetTester tester, String key) async {
    // The page on top first, then rows further down it.
    final Finder shown = find.byKey(Key(key));
    final Finder it = shown.evaluate().isNotEmpty ? shown : find.byKey(Key(key), skipOffstage: false);
    if (it.evaluate().isEmpty) {
      await tester.scrollUntilVisible(it, 200, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(it);
    await tester.pumpAndSettle();
    await tester.tap(it);
    await tester.pumpAndSettle();
  }

  /// The page of one expert, from the Experts side.
  Future<void> openExpert(WidgetTester tester, String id, {ExpertKind kind = ExpertKind.scholar}) async {
    await tapOn(tester, 'qa_tab_experts');
    await tapOn(tester, 'qa_kind_${kind.name}');
    await tapOn(tester, 'qa_expert_$id');
  }

  Future<void> open(WidgetTester tester, List<QaItem> items, {List<QaExpert> experts = const <QaExpert>[], String at = '/x', String? failOn}) async {
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{AppStore.kWelcomeSeen: true});
      backend = FakeBackend()
        ..qaPublished = items
        ..experts = experts
        ..failOn = failOn;
      store = RemoteAppStore(await SharedPreferences.getInstance(), backend);
      backend.auth.add(const AuthUser(uid: 'me', isApproved: true, phone: '+911'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      backend.account.add(const AccountState(stage: ReviewStage.approved));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    addTearDown(store.dispose);
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final GoRouter router = GoRouter(
      initialLocation: at,
      routes: <RouteBase>[
        GoRoute(path: '/x', builder: (_, _) => const CommunityScreen()),
        StatefulShellRoute.indexedStack(
          builder: (_, _, StatefulNavigationShell shell) => HomeShell(shell: shell),
          branches: <StatefulShellBranch>[
            for (final String path in <String>['/t0', '/t1', '/t2', '/t3'])
              StatefulShellBranch(routes: <RouteBase>[GoRoute(path: path, builder: (_, _) => const SizedBox())]),
            StatefulShellBranch(routes: <RouteBase>[GoRoute(path: '/me', builder: (_, _) => const ProfileScreen())]),
          ],
        ),
        GoRoute(path: AppRoutes.qaAsk, builder: (_, GoRouterState s) => QaAskScreen(madhab: s.uri.queryParameters['madhab'])),
        GoRoute(path: AppRoutes.qaMine, builder: (_, _) => const Scaffold(body: Text('my questions page'))),
        GoRoute(path: AppRoutes.qaSaved, builder: (_, _) => const QaSavedScreen()),
        GoRoute(path: AppRoutes.support, builder: (_, _) => const SupportScreen()),
        GoRoute(path: '/home/matches/qa/expert/:id', builder: (_, GoRouterState s) => ExpertScreen(id: s.pathParameters['id']!)),
        GoRoute(path: '/home/matches/qa/:id', builder: (_, GoRouterState s) => Scaffold(body: Text('question ${s.pathParameters['id']}'))),
      ],
    );
    await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(
      value: store,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('the page of a scholar shows what they studied, where and when', (WidgetTester tester) async {
    final QaExpert e = QaExpert.fromJson(const <String, Object?>{
      'id': 'e3', 'name': 'Bilal', 'title': 'Mufti', 'madhab': 'hanafi', 'institution': 'Darul Uloom Deoband, Nadwa',
      'studies': <Object?>[
        <String, Object?>{'course': 'Ifta (Mufti course)', 'place': 'Darul Uloom Deoband', 'year': 2015},
        <String, Object?>{'course': 'Alim (Dars-e-Nizami)', 'place': 'Nadwa', 'year': null},
      ],
    });
    await open(tester, const <QaItem>[], experts: <QaExpert>[e]);
    await openExpert(tester, 'e3');
    expect(find.byKey(const Key('expert_studies')), findsOneWidget);
    for (final String text in <String>['Ifta (Mufti course)', 'Darul Uloom Deoband', 'Completed in 2015', 'Alim (Dars-e-Nizami)', 'Nadwa']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.textContaining('Completed in'), findsOneWidget, reason: 'no year, no line');
    expect(find.text('Studied at'), findsNothing, reason: 'said once');
  });

  testWidgets('the tab opens on questions and answers, with a pencil to ask', (WidgetTester tester) async {
    await open(tester, <QaItem>[_answered('q1')]);
    expect(find.text('Community'), findsOneWidget);
    for (final String key in <String>['qa_ask', 'qa_menu', 'qa_search', 'qa_filter']) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    expect(find.text('Chat with our team', skipOffstage: false), findsNothing, reason: 'it is in the Me tab');
    final Finder card = find.byKey(const Key('qa_q1'));
    expect(find.descendant(of: card, matching: find.text('Mufti Ahmed')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.byIcon(Icons.verified_rounded)), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('Hanafi scholar')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('Nikah · 3h ago')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('3')), findsOneWidget);

    await tapOn(tester, 'qa_q1');
    expect(find.text('question q1'), findsOneWidget);
  });

  testWidgets('helpful can be marked from the card', (WidgetTester tester) async {
    await open(tester, <QaItem>[_answered('q1')]);
    await tapOn(tester, 'qa_like_q1');
    expect(backend.calls, contains('qaHelpful:q1:true'));
    expect(find.descendant(of: find.byKey(const Key('qa_like_q1')), matching: find.byIcon(Icons.thumb_up_alt_rounded)),
        findsOneWidget);
  });

  testWidgets('a saved answer is kept on this phone and has its own page', (WidgetTester tester) async {
    await open(tester, <QaItem>[_answered('q1'), _answered('q2')]);
    await tapOn(tester, 'qa_save_q2');
    expect(store.prefs.getStringList('bk_qa_saved'), <String>['q2']);

    await tapOn(tester, 'qa_menu');
    await tapOn(tester, 'qa_menu_saved');
    expect(find.byKey(const Key('qa_q2')), findsOneWidget);
    expect(find.byKey(const Key('qa_q1')), findsNothing);

    await tapOn(tester, 'qa_save_q2');
    expect(find.byKey(const Key('qa_saved_empty')), findsOneWidget);
    expect(store.prefs.getStringList('bk_qa_saved'), isEmpty);
  });

  testWidgets('a scholar has a page with who they are and what was checked', (WidgetTester tester) async {
    await open(tester, <QaItem>[_answered('q1')], experts: <QaExpert>[_mufti]);
    await openExpert(tester, 'e1');
    expect(tester.widget<Text>(find.byKey(const Key('expert_name'))).data, 'Mufti Ahmed');
    expect(find.text('Teaches fiqh.'), findsOneWidget);
    expect(find.text('Darul Uloom'), findsOneWidget);
    expect(find.text('Questions answered'), findsOneWidget);
    expect(find.text('Enrolment number'), findsNothing);
  });

  testWidgets('a legal expert is never ranked, and their page asks a legal question', (WidgetTester tester) async {
    await open(tester, <QaItem>[], experts: <QaExpert>[_mufti, _advocate]);
    await openExpert(tester, 'e2', kind: ExpertKind.legal);
    expect(find.text('D/123/2015'), findsOneWidget);
    expect(find.text('Bar Council of Delhi'), findsOneWidget);
    expect(find.text('Questions answered'), findsNothing);
    expect(find.textContaining('not legal advice'), findsOneWidget);
    await tapOn(tester, 'expert_ask');
    expect(find.byKey(const Key('qa_ask_topic_nikahnama')), findsOneWidget, reason: 'opens on the legal topics');
    await tapOn(tester, 'qa_ask_scholar');
    expect(find.byKey(const Key('qa_ask_topic_nikahnama')), findsNothing);
    expect(find.byKey(const Key('qa_ask_madhab_hanafi')), findsOneWidget);
  });

  testWidgets('without a legal expert, asking offers scholars only', (WidgetTester tester) async {
    await open(tester, <QaItem>[], experts: <QaExpert>[_mufti]);
    await tapOn(tester, 'qa_filter');
    expect(find.byKey(const Key('qa_topic_nikahnama')), findsNothing);
    await tapOn(tester, 'qa_filter_clear');
    await tapOn(tester, 'qa_ask');
    expect(find.byKey(const Key('qa_ask_scholar')), findsNothing, reason: 'nothing to choose');
    expect(find.byKey(const Key('qa_ask_topic_nikah')), findsOneWidget);
  });

  testWidgets('experts are kept apart by kind, each a list', (WidgetTester tester) async {
    await open(tester, <QaItem>[_answered('q1')], experts: <QaExpert>[_mufti, _advocate]);
    await tapOn(tester, 'qa_tab_experts');
    expect(find.byKey(const Key('qa_ask')), findsNothing, reason: 'the pencil belongs to the questions');
    expect(find.byKey(const Key('qa_q1')), findsNothing);
    Finder on(String id) => find.byKey(Key('qa_expert_$id'));
    expect(on('e1'), findsOneWidget);
    expect(on('e2'), findsNothing);
    expect(find.descendant(of: on('e1'), matching: find.text('Hanafi scholar')), findsOneWidget);
    await tapOn(tester, 'qa_kind_legal');
    expect(on('e1'), findsNothing);
    expect(find.descendant(of: on('e2'), matching: find.text('Lawyer')), findsOneWidget);
    expect(find.descendant(of: on('e2'), matching: find.text('Delhi')), findsOneWidget);
    await tapOn(tester, 'qa_kind_advisor');
    expect(find.byKey(const Key('qa_kind_empty')), findsOneWidget, reason: 'said plainly when nobody is there');
    await tapOn(tester, 'qa_tab_questions');
    expect(find.byKey(const Key('qa_q1')), findsOneWidget);
  });

  testWidgets('a relationship advisor has a full page, and a question for them carries no madhab', (WidgetTester tester) async {
    await open(tester, <QaItem>[], experts: <QaExpert>[_mufti, _counsellor]);
    await openExpert(tester, 'e4', kind: ExpertKind.advisor);
    expect(find.text('Relationship advisor'), findsOneWidget);
    expect(find.text('Family counsellor, City Centre'), findsOneWidget, reason: 'where they are now, under the name');
    final Finder work = find.byKey(const Key('expert_work'), skipOffstage: false);
    for (final String text in <String>['Family counsellor', 'City Centre', '2016 to now', '2014 to 2016', 'Volunteer']) {
      expect(find.descendant(of: work, matching: find.text(text, skipOffstage: false)), findsOneWidget, reason: text);
    }
    expect(find.text('MA Psychology', skipOffstage: false), findsOneWidget);
    expect(find.textContaining('not counselling or treatment'), findsOneWidget);

    await tapOn(tester, 'expert_ask');
    expect(find.byKey(const Key('qa_ask_madhab_hanafi')), findsNothing);
    await tapOn(tester, 'qa_ask_topic_conflict');
    await tester.enterText(find.byKey(const Key('qa_ask_text'), skipOffstage: false), 'How do we stop arguing about small things?');
    await tapOn(tester, 'qa_send');
    expect(find.text('my questions page'), findsOneWidget);
    expect((backend.lastQuestion?['madhab'], backend.lastQuestion?['category']), (qaAdvisor, 'conflict'));
  });

  testWidgets('when the experts cannot be loaded, it says so and can be tried again', (WidgetTester tester) async {
    await open(tester, <QaItem>[], experts: <QaExpert>[_mufti], failOn: 'listExperts');
    expect(find.byKey(const Key('qa_empty')), findsOneWidget, reason: 'the questions do not need them');
    await tapOn(tester, 'qa_tab_experts');
    expect(find.byKey(const Key('qa_expert_e1')), findsNothing);
    expect(find.byKey(const Key('qa_kind_empty')), findsNothing, reason: 'not loaded is not the same as nobody');
    backend.failOn = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('qa_expert_e1')), findsOneWidget);
  });

  testWidgets('a topic narrows the answers, and its cross clears it', (WidgetTester tester) async {
    await open(tester, <QaItem>[_answered('q1'), _answered('q2', category: 'family')]);
    expect(find.byKey(const Key('qa_topic_family')), findsNothing, reason: 'filters stay out of the way');
    await tapOn(tester, 'qa_filter');
    await tapOn(tester, 'qa_topic_family');
    await tapOn(tester, 'qa_filter_apply');
    expect(find.byKey(const Key('qa_q2')), findsOneWidget);
    expect(find.byKey(const Key('qa_q1')), findsNothing);
    await tester.tap(find.descendant(of: find.byKey(const Key('qa_chosen_topic')), matching: find.byType(Icon)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('qa_q1')), findsOneWidget);
    expect(find.byKey(const Key('qa_chosen_topic')), findsNothing);
  });

  testWidgets('how it works is in the menu', (WidgetTester tester) async {
    await open(tester, <QaItem>[_answered('q1')]);
    await tapOn(tester, 'qa_menu');
    await tapOn(tester, 'qa_menu_how');
    expect(find.byKey(const Key('qa_how_steps')), findsOneWidget);
  });

  testWidgets('the member writes to the team, and a reply is marked read', (WidgetTester tester) async {
    await open(tester, <QaItem>[], at: '/me');
    Future<void> push(void Function() change) async {
      await tester.runAsync(() async {
        change();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pumpAndSettle();
    }

    Finder unread(String key) => find.descendant(of: find.byKey(Key(key)), matching: find.text('2'));
    expect(unread('me_support'), findsNothing);
    expect(unread('tab_me'), findsNothing);
    await push(() => backend.supportUnread.add(2));
    expect(unread('me_support'), findsOneWidget);
    expect(unread('tab_me'), findsOneWidget, reason: 'seen from every tab');
    await tapOnSupport(tester);
    await push(() => backend.supportMessages.add(const <SupportMessage>[]));
    expect(find.byKey(const Key('support_welcome')), findsOneWidget);
    expect(backend.calls, isNot(contains('supportRead')), reason: 'nothing shown yet');

    await tester.tap(find.byKey(const Key('support_topic_0')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('support_input')), 'My number is 98765 43210');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('support_send')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('support:My number is 98765 43210'), reason: 'the team may need a number');

    await push(() => backend.supportMessages.add(<SupportMessage>[
          SupportMessage(id: '1', fromTeam: false, text: 'My number is 98765 43210', at: DateTime.now()),
          SupportMessage(id: '2', fromTeam: true, text: 'Thank you, we will look.', at: DateTime.now()),
        ]));
    expect(find.text('Thank you, we will look.'), findsOneWidget);
    expect(backend.calls, contains('supportRead'));
    expect(store.supportUnread, 0);
  });

  testWidgets('a message to the team that fails comes back into the box', (WidgetTester tester) async {
    await open(tester, <QaItem>[], at: '/me');
    await tapOnSupport(tester);
    await tester.runAsync(() async {
      backend.supportMessages.add(const <SupportMessage>[]);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await tester.pumpAndSettle();
    backend.failOn = 'support';
    await tester.enterText(find.byKey(const Key('support_input')), 'Help me');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('support_send')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const Key('support_input'))).controller!.text, 'Help me');
  });

  testWidgets('nothing is cut off with large text', (WidgetTester tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, <QaItem>[_answered('q1')], experts: <QaExpert>[_mufti, _advocate, _counsellor]);
    Future<void> down() async {
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await tapOn(tester, 'qa_filter');
    expect(tester.takeException(), isNull);
    await tapOn(tester, 'qa_filter_apply');
    await tapOn(tester, 'qa_ask');
    await down();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await openExpert(tester, 'e4', kind: ExpertKind.advisor);
    await down();
  });
}
