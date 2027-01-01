// A guardian in the member's chats: only with the member's permission, and
// both people in the chat always see it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/data/backend.dart';
import 'package:nikah_app/models/chat_message.dart';
import 'package:nikah_app/models/match_profile.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:nikah_app/screens/chat_screen.dart';
import 'package:nikah_app/screens/family_chat_screen.dart';
import 'package:nikah_app/screens/family_circle_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_backend.dart';

void main() {
  late FakeBackend backend;
  late RemoteAppStore store;

  Future<void> signIn(WidgetTester tester, {AccountState? account}) async {
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{AppStore.kWelcomeSeen: true});
      backend = FakeBackend();
      backend.fullProfiles = <String, MatchProfile>{
        'a': MatchProfile.fromCard(<String, dynamic>{'id': 'a', 'name': 'Sara Khan', 'age': 27}),
      };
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
        GoRoute(path: AppRoutes.familyCircle, builder: (_, _) => const Scaffold(body: Text('circle page'))),
        GoRoute(
          path: '/family/view/chat/:other',
          builder: (_, GoRouterState s) =>
              FamilyChatScreen(other: s.pathParameters['other']!, name: s.uri.queryParameters['name'] ?? ''),
        ),
      ],
    );
    await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(
      value: store,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }

  ChatMessage msg(String id, MessageSender sender, String text,
          {String? name, String? relationship, bool own = false, String? note}) =>
      ChatMessage(
        id: id,
        text: text,
        time: '10:00 AM',
        createdAt: DateTime(2026, 12, 18, 10, int.parse(id.substring(1))),
        sender: sender,
        senderName: name,
        relationship: relationship,
        ownFamily: own,
        note: note,
      );

  group('in the member\'s own chat', () {
    Future<void> openChat(WidgetTester tester, List<ChatMessage> messages, {ChatReaders? readers}) async {
      await signIn(tester);
      if (readers != null) backend.readers = readers;
      await tester.runAsync(() async {
        backend.matches.add(const <MatchThread>[MatchThread(pairId: 'a_me', otherId: 'a', isOpen: true)]);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await show(tester, const ChatScreen(matchId: 'a'));
      await tester.runAsync(() async {
        backend.messages.add(messages);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pumpAndSettle();
    }

    testWidgets('a guardian\'s message shows their name and whose family they are', (WidgetTester tester) async {
      await openChat(tester, <ChatMessage>[
        msg('m1', MessageSender.match, 'Assalamu alaikum'),
        msg('m2', MessageSender.chaperone, 'Wa alaikum assalam', name: 'Abu', relationship: 'father', own: true),
        msg('m3', MessageSender.chaperone, 'Salam from us', name: 'Amina', relationship: 'mother'),
      ]);
      expect(find.byKey(const Key('chat_wali_m2')), findsOneWidget);
      expect(find.text('Abu · your father'), findsOneWidget);
      expect(find.text("Amina · Sara's mother"), findsOneWidget);
      // The member's own family sits on the member's side.
      final double width = tester.getSize(find.byType(ChatScreen)).width;
      expect(tester.getCenter(find.byKey(const Key('chat_wali_m2'))).dx, greaterThan(width / 2));
      expect(tester.getCenter(find.byKey(const Key('chat_wali_m3'))).dx, lessThan(width / 2));
    });

    testWidgets('a line says when access starts and ends, for either side', (WidgetTester tester) async {
      await openChat(tester, <ChatMessage>[
        msg('m1', MessageSender.system, 'x', relationship: 'father', own: true, note: 'wali_on'),
        msg('m2', MessageSender.system, 'x', relationship: 'mother', note: 'wali_off'),
      ]);
      expect(find.text('Your father can now read and write in this chat.'), findsOneWidget);
      expect(find.text("Sara's mother can no longer read this chat."), findsOneWidget);
    });

    testWidgets('the top of the chat says who can read it, with a way out', (WidgetTester tester) async {
      await openChat(
        tester,
        <ChatMessage>[msg('m1', MessageSender.system, 'x', relationship: 'father', own: true, note: 'wali_on')],
        readers: const ChatReaders(
          mine: <ChatReader>[ChatReader(name: 'Abu', relationship: 'father')],
          theirs: <ChatReader>[ChatReader(name: 'Amina', relationship: 'mother')],
        ),
      );
      expect(backend.calls, contains('chatFamily:a'));
      expect(find.byKey(const Key('chat_wali_notice')), findsOneWidget);
      expect(find.textContaining('From your family: Abu (father) can read and write here.'), findsOneWidget);
      expect(find.textContaining("From Sara's family: Amina (mother) can read and write here."), findsOneWidget);
      await tester.tap(find.byKey(const Key('chat_wali_notice')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat_wali_sheet')), findsOneWidget);
      expect(find.byKey(const Key('chat_wali_end')), findsOneWidget);
      await tester.tap(find.byKey(const Key('chat_wali_manage')));
      await tester.pumpAndSettle();
      expect(find.text('circle page'), findsOneWidget);
    });

    testWidgets('no notice when no family member can read the chat', (WidgetTester tester) async {
      await openChat(tester, <ChatMessage>[msg('m1', MessageSender.match, 'Salam')]);
      expect(find.byKey(const Key('chat_wali_notice')), findsNothing);
    });
  });

  group('the guardian\'s side', () {
    testWidgets('chats appear only with chat access, and open the chat', (WidgetTester tester) async {
      await signIn(tester, account: const AccountState(stage: ReviewStage.draft, familyOf: 'owner'));
      backend.overview = const FamilyOverview(permissions: <String>['read_chats']);
      backend.guardianChats = const <FamilyChat>[FamilyChat(other: 'a', firstName: 'Sara', lastMessage: 'Salam')];
      backend.guardianMessages = <FamilyChatMessage>[
        FamilyChatMessage(id: 'x1', text: 'Assalamu alaikum', at: DateTime(2026, 12, 18, 10), from: FamilyChatFrom.other),
        FamilyChatMessage(id: 'x2', text: 'Wa alaikum assalam', at: DateTime(2026, 12, 18, 10, 1), from: FamilyChatFrom.member),
      ];
      await tester.runAsync(() async {
        backend.familyStream.add(const FamilyState());
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await show(tester, const FamilyViewScreen());
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(backend.calls, contains('familyChats:owner'));
      await tester.tap(find.byKey(const Key('family_chat_a')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(backend.calls, contains('familyMessages:owner:a'));
      expect(find.byKey(const Key('family_chat_notice')), findsOneWidget);
      expect(find.text('Assalamu alaikum'), findsOneWidget);
      expect(find.text('Sara'), findsOneWidget);
    });

    testWidgets('without chat access the guardian sees no chats', (WidgetTester tester) async {
      await signIn(tester, account: const AccountState(stage: ReviewStage.draft, familyOf: 'owner'));
      backend.overview = const FamilyOverview(permissions: <String>['view_shortlist']);
      await tester.runAsync(() async {
        backend.familyStream.add(const FamilyState());
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await show(tester, const FamilyViewScreen());
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(backend.calls, isNot(contains('familyChats:owner')));
      expect(find.text('Their chats'), findsNothing);
    });

    testWidgets('a guardian writes, and their own words are marked as theirs', (WidgetTester tester) async {
      await signIn(tester, account: const AccountState(stage: ReviewStage.draft, familyOf: 'owner'));
      backend.guardianMessages = <FamilyChatMessage>[
        FamilyChatMessage(id: 'x1', text: 'I am her father', at: DateTime(2026, 12, 18, 10), from: FamilyChatFrom.me),
        FamilyChatMessage(
          id: 'x2', text: 'x', at: DateTime(2026, 12, 18, 10, 1), from: FamilyChatFrom.system,
          note: 'wali_on', relationship: 'father',
        ),
      ];
      await show(tester, const FamilyChatScreen(other: 'a', name: 'Sara'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat_wali_x1')), findsOneWidget);
      expect(find.text('You'), findsOneWidget);
      expect(find.text('A father on your side can now read and write in this chat.'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('family_chat_input')), 'Salam, beta');
      await tester.pump();
      await tester.tap(find.byKey(const Key('family_chat_send')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(backend.calls, contains('familySend:owner:a:Salam, beta'));
    });

    testWidgets('when access is taken back the chat says so and stops', (WidgetTester tester) async {
      await signIn(tester, account: const AccountState(stage: ReviewStage.draft, familyOf: 'owner'));
      backend.failOn = 'familyMessages';
      await show(tester, const FamilyChatScreen(other: 'a', name: 'Sara'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(find.text('You cannot open this chat'), findsOneWidget);
      expect(find.byKey(const Key('family_chat_input')), findsNothing);
    });
  });

  testWidgets('Family Circle offers chat access with a clear warning', (WidgetTester tester) async {
    await signIn(tester);
    await show(tester, const FamilyCircleScreen());
    expect(find.textContaining('They see your chats only if you allow it'), findsOneWidget);
    await tester.tap(find.byKey(const Key('invite_family')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('perm_read_chats')), findsOneWidget);
    expect(find.textContaining('Both people in each chat are told'), findsOneWidget);
  });
}
