// The credit wallet and the personality quiz, on the production store with a
// fake server.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/data/backend.dart';
import 'package:nikah_app/models/match_profile.dart';
import 'package:nikah_app/models/personality.dart';
import 'package:nikah_app/models/wallet.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:nikah_app/screens/chat_screen.dart';
import 'package:nikah_app/screens/match_detail_screen.dart';
import 'package:nikah_app/screens/personality_quiz_screen.dart';
import 'package:nikah_app/screens/premium_screen.dart';
import 'package:nikah_app/screens/profile_screen.dart';
import 'package:nikah_app/screens/wallet_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_backend.dart';

const Personality _planner = Personality(type: PersonalityType.planner, e: -4, p: 6);
const Personality _spirit = Personality(type: PersonalityType.spirited, e: 6, p: -6);

void main() {
  late FakeBackend backend;
  late RemoteAppStore store;

  Future<void> signIn(WidgetTester tester, {AccountState? account, Map<String, MatchProfile>? profiles}) async {
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{AppStore.kWelcomeSeen: true});
      backend = FakeBackend();
      if (profiles != null) backend.fullProfiles = profiles;
      store = RemoteAppStore(await SharedPreferences.getInstance(), backend);
      backend.auth.add(const AuthUser(uid: 'me', isApproved: true, phone: '+911'));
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
    final GoRouter router = GoRouter(
      initialLocation: '/x',
      routes: <RouteBase>[
        GoRoute(path: '/x', builder: (_, _) => screen),
        GoRoute(path: AppRoutes.plans, builder: (_, _) => const Scaffold(body: Text('plans page'))),
        GoRoute(path: AppRoutes.wallet, builder: (_, _) => const WalletScreen()),
        GoRoute(path: AppRoutes.personality, builder: (_, _) => const PersonalityQuizScreen()),
      ],
    );
    await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(
      value: store,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }

  group('allowance', () {
    test('Premium members get the larger monthly allowance, never a smaller one', () {
      const AppLimits limits = AppLimits(monthlyContactCredits: 30, premiumMonthlyContactCredits: 60);
      expect(limits.monthlyAllowance(premium: false), 30);
      expect(limits.monthlyAllowance(premium: true), 60);
      const AppLimits odd = AppLimits(monthlyContactCredits: 30, premiumMonthlyContactCredits: 10);
      expect(odd.monthlyAllowance(premium: true), 30);
    });

    testWidgets('a Premium member can spend the Premium allowance', (WidgetTester tester) async {
      await signIn(tester, account: AccountState(
        stage: ReviewStage.approved,
        monthlyCreditsUsed: 30,
        premiumUntil: DateTime.now().add(const Duration(days: 10)),
      ));
      expect(store.monthlyCredits, 60);
      expect(store.contactCredits, 30, reason: '60 a month, 30 used');
    });

    testWidgets('a free member has the free allowance', (WidgetTester tester) async {
      await signIn(tester, account: const AccountState(stage: ReviewStage.approved, monthlyCreditsUsed: 30));
      expect(store.monthlyCredits, 30);
      expect(store.contactCredits, 0);
    });
  });

  group('wallet', () {
    final DateTime at = DateTime(2026, 12, 10);

    testWidgets('shows both balances and every credit, newest first', (WidgetTester tester) async {
      await signIn(tester);
      backend.wallet = WalletSummary.fromMap(<String, dynamic>{
        'premium': false,
        'allowance': 30,
        'freeAllowance': 30,
        'premiumAllowance': 60,
        'monthlyUsed': 2,
        'wallet': 5,
        'entries': <Map<String, dynamic>>[
          <String, dynamic>{'at': at.millisecondsSinceEpoch, 'delta': 1, 'kind': 'contact_refund', 'bucket': 'monthly', 'otherId': 'a'},
          <String, dynamic>{'at': at.millisecondsSinceEpoch, 'delta': -1, 'kind': 'contact_request', 'bucket': 'monthly', 'otherId': 'a'},
          <String, dynamic>{'at': at.millisecondsSinceEpoch, 'delta': 5, 'kind': 'bought', 'bucket': 'wallet'},
        ],
      });
      await show(tester, const WalletScreen());

      expect(backend.calls, contains('walletHistory'));
      expect(find.text('33'), findsOneWidget, reason: '28 left this month and 5 bought');
      expect(find.text('28 / 30'), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('wallet_bought')), matching: find.text('5')), findsOneWidget);
      expect(find.text('Credit back: Member a did not share'), findsOneWidget);
      expect(find.text('Asked Member a for their number'), findsOneWidget);
      expect(find.text('Credits bought'), findsOneWidget);
      expect(find.text('+5'), findsOneWidget);
      expect(find.text('-1'), findsOneWidget);
      expect(find.byKey(const Key('wallet_upsell')), findsOneWidget, reason: 'free members see what Premium adds');
      expect(find.text('Premium members get 60 credits every month instead of 30.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('wallet_buy')));
      await tester.pumpAndSettle();
      expect(find.text('plans page'), findsOneWidget);
    });

    testWidgets('a Premium member sees the bonus, and an empty history says so', (WidgetTester tester) async {
      await signIn(tester);
      backend.wallet = const WalletSummary(premium: true, allowance: 60, monthlyUsed: 0);
      await show(tester, const WalletScreen());
      expect(find.byKey(const Key('wallet_premium_bonus')), findsOneWidget);
      expect(find.text('Premium bonus: 60 credits every month instead of 30.'), findsOneWidget);
      expect(find.byKey(const Key('wallet_empty')), findsOneWidget);
    });

    testWidgets('a failed load offers a retry', (WidgetTester tester) async {
      await signIn(tester);
      backend.failOn = 'walletHistory';
      await show(tester, const WalletScreen());
      expect(find.text('Your wallet could not load.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('wallet_retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('wallet_hero')), findsOneWidget);
    });

    testWidgets('membership opens the wallet', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const PremiumScreen());
      await tester.ensureVisible(find.byKey(const Key('membership_wallet')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('membership_wallet')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('wallet_hero')), findsOneWidget);
    });
  });

  group('personality quiz', () {
    test('scores the way the server does, and fit stays in range', () {
      expect(Personality.score(List<int>.filled(8, 0)).type, PersonalityType.organiser);
      expect(Personality.score(List<int>.filled(8, 3)).type, PersonalityType.dreamer);
      // Energy answers are the even questions, planning the odd ones.
      expect(Personality.score(<int>[3, 0, 3, 0, 3, 0, 3, 0]), const Personality(type: PersonalityType.planner, e: -8, p: 8));
      expect(Personality.score(<int>[0, 3, 0, 3, 0, 3, 0, 3]).type, PersonalityType.spirited);
      expect(_planner.fitWith(_planner), 99);
      expect(_planner.fitWith(_spirit), inInclusiveRange(50, 75));
      expect(_planner.fitWith(_spirit), _spirit.fitWith(_planner));
      expect(personalityQuestions, hasLength(8));
      for (final PersonalityQuestion q in personalityQuestions) {
        expect(q.answers, hasLength(4));
      }
    });

    testWidgets('eight answers are sent to the server and the result is shown', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const PersonalityQuizScreen());
      await tester.tap(find.byKey(const Key('quiz_start')));
      await tester.pumpAndSettle();
      for (int i = 0; i < 8; i++) {
        expect(find.text('Question ${i + 1} of 8'), findsOneWidget);
        // Reflective and a planner: last answer on energy, first on planning.
        await tester.tap(find.byKey(Key(i.isEven ? 'quiz_answer_3' : 'quiz_answer_0')));
        await tester.pumpAndSettle();
      }
      expect(backend.personalityAnswers, <int>[3, 0, 3, 0, 3, 0, 3, 0]);
      expect(find.byKey(const Key('quiz_result')), findsOneWidget);
      expect(find.text('Calm Planner'), findsOneWidget);
    });

    testWidgets('back goes to the question before, keeping the answer', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const PersonalityQuizScreen());
      await tester.tap(find.byKey(const Key('quiz_start')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('quiz_answer_1')));
      await tester.pumpAndSettle();
      expect(find.text('Question 2 of 8'), findsOneWidget);
      await tester.tap(find.byKey(const Key('quiz_back')));
      await tester.pumpAndSettle();
      expect(find.text('Question 1 of 8'), findsOneWidget);
      final Icon tick = tester.widget<Icon>(
        find.descendant(of: find.byKey(const Key('quiz_answer_1')), matching: find.byType(Icon)),
      );
      expect(tick.icon, Icons.check_circle_rounded);
      expect(backend.calls, isNot(contains('savePersonality')));
    });

    testWidgets('a refused save keeps the member on the last question', (WidgetTester tester) async {
      await signIn(tester);
      await show(tester, const PersonalityQuizScreen());
      await tester.tap(find.byKey(const Key('quiz_start')));
      await tester.pumpAndSettle();
      for (int i = 0; i < 7; i++) {
        await tester.tap(find.byKey(const Key('quiz_answer_0')));
        await tester.pumpAndSettle();
      }
      backend.failOn = 'savePersonality';
      await tester.tap(find.byKey(const Key('quiz_answer_0')));
      await tester.pumpAndSettle();
      expect(find.text('Your result could not be saved. Please try again.'), findsOneWidget);
      expect(find.text('Question 8 of 8'), findsOneWidget);
      expect(find.byKey(const Key('quiz_result')), findsNothing);
    });

    testWidgets('a member who took it opens on their result and can retake it', (WidgetTester tester) async {
      await signIn(tester, account: const AccountState(stage: ReviewStage.approved, personality: _spirit));
      await show(tester, const PersonalityQuizScreen());
      expect(find.text('Lively Spirit'), findsOneWidget);
      await tester.tap(find.byKey(const Key('quiz_retake')));
      await tester.pumpAndSettle();
      expect(find.text('Question 1 of 8'), findsOneWidget);
    });
  });

  testWidgets('the Me tab leads to the wallet, and the quiz lives in chat, not on Me', (WidgetTester tester) async {
    await signIn(tester, account: const AccountState(stage: ReviewStage.approved, personality: _planner));
    await show(tester, const ProfileScreen());
    expect(find.byKey(const Key('open_wallet')), findsOneWidget);
    expect(find.text('30 credits · history and top-ups'), findsOneWidget);
    expect(find.byKey(const Key('open_personality')), findsNothing);
  });

  group('personality on profiles and in chat', () {
    MatchProfile withType(String id, Personality? p) => MatchProfile.fromCard(<String, dynamic>{
          'id': id,
          'name': 'Member $id',
          'age': 27,
          'personality': ?p?.toMap(),
        });

    test('a card carries the result, and it survives the cache', () {
      final MatchProfile m = withType('a', _planner);
      expect(m.personality, _planner);
      expect(MatchProfile.fromJson(m.toJson()).personality, _planner);
      expect(withType('b', null).personality, isNull);
    });

    Future<void> matchWith(WidgetTester tester, String id) => tester.runAsync(() async {
          backend.matches.add(<MatchThread>[MatchThread(pairId: 'x_$id', otherId: id, isOpen: true)]);
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });

    testWidgets('before a match the profile does not show the quiz', (WidgetTester tester) async {
      await signIn(
        tester,
        account: const AccountState(stage: ReviewStage.approved, personality: _planner),
        profiles: <String, MatchProfile>{'p': withType('p', _planner)},
      );
      await show(tester, const MatchDetailScreen(matchId: 'p'));
      expect(find.byKey(const Key('detail_personality')), findsNothing);
      expect(find.byKey(const Key('detail_take_quiz')), findsNothing);
    });

    testWidgets('once matched, the profile shows their type and how well it fits', (WidgetTester tester) async {
      await signIn(
        tester,
        account: const AccountState(stage: ReviewStage.approved, personality: _planner),
        profiles: <String, MatchProfile>{'p': withType('p', _planner)},
      );
      await matchWith(tester, 'p');
      await show(tester, const MatchDetailScreen(matchId: 'p'));
      expect(find.byKey(const Key('detail_personality')), findsOneWidget);
      expect(find.text('Calm Planner'), findsOneWidget);
      expect(find.byKey(const Key('detail_personality_fit')), findsOneWidget);
      expect(find.text('You plan life in a similar way.'), findsOneWidget);
    });

    testWidgets('a matched viewer without a result is asked to take the quiz', (WidgetTester tester) async {
      await signIn(tester, profiles: <String, MatchProfile>{'p': withType('p', _planner)});
      await matchWith(tester, 'p');
      await show(tester, const MatchDetailScreen(matchId: 'p'));
      expect(find.byKey(const Key('detail_personality_fit')), findsNothing);
      await Scrollable.ensureVisible(tester.element(find.byKey(const Key('detail_take_quiz'))), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('detail_take_quiz')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('quiz_start')), findsOneWidget);
    });

    Future<void> openChat(WidgetTester tester, {Personality? mine, Personality? theirs}) async {
      await signIn(
        tester,
        account: AccountState(stage: ReviewStage.approved, personality: mine),
        profiles: <String, MatchProfile>{'a': withType('a', theirs)},
      );
      await tester.runAsync(() async {
        backend.matches.add(const <MatchThread>[MatchThread(pairId: 'p', otherId: 'a', isOpen: true)]);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await show(tester, const ChatScreen(matchId: 'a'));
    }

    testWidgets('the chat shows the fit when both took the quiz', (WidgetTester tester) async {
      await openChat(tester, mine: _planner, theirs: _spirit);
      expect(find.byKey(const Key('chat_personality_fit')), findsOneWidget);
      expect(find.textContaining('personality fit · Member is a Lively Spirit'), findsOneWidget);
      expect(find.textContaining('Lively Spirit', findRichText: true), findsWidgets);
      await tester.tap(find.byKey(const Key('chat_personality_fit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat_personality_sheet')), findsOneWidget);
    });

    testWidgets('the chat invites a member without a result, and the invitation can be closed', (WidgetTester tester) async {
      await openChat(tester, theirs: _spirit);
      expect(find.byKey(const Key('chat_personality_prompt')), findsOneWidget);
      await tester.tap(find.byKey(const Key('chat_personality_close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat_personality_prompt')), findsNothing);
    });

    testWidgets('nothing shows when only the other person has not taken it', (WidgetTester tester) async {
      await openChat(tester, mine: _planner);
      expect(find.byKey(const Key('chat_personality_prompt')), findsNothing);
      expect(find.byKey(const Key('chat_personality_fit')), findsNothing);
    });
  });
}
