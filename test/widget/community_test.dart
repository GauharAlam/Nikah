// The Community tab, on the production store with a fake server.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/data/backend.dart';
import 'package:nikah_app/models/qa.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:nikah_app/screens/qa_screens.dart';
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

void main() {
  late FakeBackend backend;
  late RemoteAppStore store;

  Future<void> tapOn(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, List<QaItem> items, {Map<String, Object>? prefs}) async {
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{AppStore.kWelcomeSeen: true, ...?prefs});
      backend = FakeBackend()..qaPublished = items;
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
        GoRoute(path: '/x', builder: (_, _) => const QaHomeScreen()),
        GoRoute(path: AppRoutes.qaAsk, builder: (_, _) => const Scaffold(body: Text('ask page'))),
        GoRoute(path: AppRoutes.qaMine, builder: (_, _) => const Scaffold(body: Text('my questions page'))),
        GoRoute(path: '/home/matches/qa/:id', builder: (_, GoRouterState s) => Scaffold(body: Text('question ${s.pathParameters['id']}'))),
      ],
    );
    await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(
      value: store,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('answers show as posts: scholar, question, topics, helpful, references', (WidgetTester tester) async {
    await open(tester, <QaItem>[_answered('q1')]);
    expect(find.text('Community'), findsOneWidget);
    for (final String key in <String>['qa_tile_questions', 'qa_ask', 'qa_tile_experts', 'qa_mine', 'qa_tile_saved']) {
      expect(find.byKey(Key(key)), findsOneWidget);
    }
    expect(find.text('Trending topics'), findsOneWidget);
    final Finder card = find.byKey(const Key('qa_q1'));
    expect(find.descendant(of: card, matching: find.text('Mufti Ahmed')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.byIcon(Icons.verified_rounded)), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('Hanafi scholar · 3h ago')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('Nikah')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('2 refs')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('3')), findsOneWidget);

    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.text('question q1'), findsOneWidget);
  });

  testWidgets('helpful can be marked from the card', (WidgetTester tester) async {
    await open(tester, <QaItem>[_answered('q1')]);
    await tapOn(tester, 'qa_like_q1');
    expect(backend.calls, contains('qaHelpful:q1:true'));
    expect(find.descendant(of: find.byKey(const Key('qa_like_q1')), matching: find.byIcon(Icons.thumb_up_alt_rounded)),
        findsOneWidget);
  });

  testWidgets('a saved answer is kept on this phone and shows under Saved', (WidgetTester tester) async {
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

  testWidgets('Experts lists who answered, and picking one shows only their answers', (WidgetTester tester) async {
    await open(tester, <QaItem>[
      _answered('q1'),
      _answered('q2'),
      _answered('q3', name: 'Yusuf', madhab: 'shafii'),
    ]);
    await tapOn(tester, 'qa_tile_experts');
    expect(find.text('Hanafi scholar · 2 answers'), findsOneWidget);
    expect(find.text("Shafi'i scholar · 1 answers"), findsOneWidget);

    await tapOn(tester, 'qa_expert_Mufti Yusuf');
    expect(find.byKey(const Key('qa_scholar_filter')), findsOneWidget);
    expect(find.byKey(const Key('qa_q3')), findsOneWidget);
    expect(find.byKey(const Key('qa_q1')), findsNothing);
  });

  testWidgets('a trending topic narrows the answers, and tapping it again clears it', (WidgetTester tester) async {
    await open(tester, <QaItem>[_answered('q1'), _answered('q2', category: 'family')]);
    await tapOn(tester, 'qa_topic_family');
    expect(find.byKey(const Key('qa_q2')), findsOneWidget);
    expect(find.byKey(const Key('qa_q1')), findsNothing);
    await tapOn(tester, 'qa_topic_family');
    expect(find.byKey(const Key('qa_q1')), findsOneWidget);

    await tapOn(tester, 'qa_topics_all');
    expect(find.text('Show less'), findsOneWidget);
  });

  testWidgets('search opens from the top, and asking has one button, not two', (WidgetTester tester) async {
    await open(tester, <QaItem>[_answered('q1')]);
    expect(find.byKey(const Key('qa_search')), findsNothing);
    await tapOn(tester, 'qa_search_open');
    expect(find.byKey(const Key('qa_search')), findsOneWidget);

    expect(find.byKey(const Key('qa_write')), findsNothing);
    await tapOn(tester, 'qa_ask');
    expect(find.text('ask page'), findsOneWidget);
  });

  testWidgets('nothing is cut off with large text', (WidgetTester tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, <QaItem>[_answered('q1')]);
    expect(tester.takeException(), isNull);
  });
}
