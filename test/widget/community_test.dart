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

void main() {
  late FakeBackend backend;
  late RemoteAppStore store;

  Future<void> tapOnSupport(WidgetTester tester) async {
    await tester.scrollUntilVisible(find.byKey(const Key('open_support')), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const Key('open_support')));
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

  Future<void> open(WidgetTester tester, List<QaItem> items, {List<QaExpert> experts = const <QaExpert>[]}) async {
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{AppStore.kWelcomeSeen: true});
      backend = FakeBackend()
        ..qaPublished = items
        ..experts = experts;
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
      initialLocation: '/x',
      routes: <RouteBase>[
        GoRoute(path: '/x', builder: (_, _) => const CommunityScreen()),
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

  testWidgets('answers show as posts: topic, question, scholar and helpful', (WidgetTester tester) async {
    await open(tester, <QaItem>[_answered('q1')]);
    expect(find.text('Community'), findsOneWidget);
    for (final String key in <String>['qa_ask', 'qa_mine', 'qa_tile_saved', 'open_support', 'qa_search']) {
      expect(find.byKey(Key(key), skipOffstage: false), findsOneWidget, reason: key);
    }
    final Finder card = find.byKey(const Key('qa_q1'));
    await tester.scrollUntilVisible(card, 200, scrollable: find.byType(Scrollable).first);
    expect(find.descendant(of: card, matching: find.text('Mufti Ahmed')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.byIcon(Icons.verified_rounded)), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('Hanafi scholar')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('3h ago')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('Nikah')), findsOneWidget);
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

    await tapOn(tester, 'qa_tile_saved');
    expect(find.byKey(const Key('qa_q2')), findsOneWidget);
    expect(find.byKey(const Key('qa_q1')), findsNothing);

    await tapOn(tester, 'qa_save_q2');
    expect(find.byKey(const Key('qa_saved_empty')), findsOneWidget);
    expect(store.prefs.getStringList('bk_qa_saved'), isEmpty);
  });

  testWidgets('a scholar has a page with who they are and what was checked', (WidgetTester tester) async {
    await open(tester, <QaItem>[_answered('q1')], experts: <QaExpert>[_mufti]);
    expect(find.text('Our scholars'), findsOneWidget);
    expect(find.text('Legal experts'), findsNothing, reason: 'shown only when there is one');
    await tapOn(tester, 'qa_expert_e1');
    expect(tester.widget<Text>(find.byKey(const Key('expert_name'))).data, 'Mufti Ahmed');
    expect(find.text('Teaches fiqh.'), findsOneWidget);
    expect(find.text('Darul Uloom'), findsOneWidget);
    expect(find.text('Questions answered'), findsOneWidget);
    expect(find.text('Enrolment number'), findsNothing);
  });

  testWidgets('a legal expert is never ranked, and their page asks a legal question', (WidgetTester tester) async {
    await open(tester, <QaItem>[], experts: <QaExpert>[_mufti, _advocate]);
    await tapOn(tester, 'qa_expert_e2');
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
    expect(find.byKey(const Key('qa_topic_nikahnama'), skipOffstage: false), findsNothing);
    await tapOn(tester, 'qa_ask');
    expect(find.byKey(const Key('qa_ask_legal')), findsNothing);
    expect(find.byKey(const Key('qa_ask_topic_nikah')), findsOneWidget);
  });

  testWidgets('a topic narrows the answers, and tapping it again clears it', (WidgetTester tester) async {
    await open(tester, <QaItem>[_answered('q1'), _answered('q2', category: 'family')]);
    await tapOn(tester, 'qa_topic_family');
    expect(find.byKey(const Key('qa_q2')), findsOneWidget);
    expect(find.byKey(const Key('qa_q1')), findsNothing);
    await tapOn(tester, 'qa_topic_family');
    expect(find.byKey(const Key('qa_q1')), findsOneWidget);
  });

  testWidgets('how it works is one tap away', (WidgetTester tester) async {
    await open(tester, <QaItem>[_answered('q1')]);
    await tapOn(tester, 'qa_how');
    expect(find.byKey(const Key('qa_how_steps')), findsOneWidget);
  });

  testWidgets('the member writes to the team, and a reply is marked read', (WidgetTester tester) async {
    await open(tester, <QaItem>[]);
    Future<void> push(void Function() change) async {
      await tester.runAsync(() async {
        change();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pumpAndSettle();
    }

    await push(() => backend.supportUnread.add(2));
    await tester.scrollUntilVisible(find.byKey(const Key('support_unread')), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const Key('open_support')));
    await tester.pump(const Duration(milliseconds: 500));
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
    await open(tester, <QaItem>[]);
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
    await open(tester, <QaItem>[_answered('q1')], experts: <QaExpert>[_mufti, _advocate]);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 900));
    await tester.pumpAndSettle();
    await tapOn(tester, 'qa_ask');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
