// The app of a scholar, lawyer or advisor, on the production store with a fake
// server: how they get in, how they answer, and what they never see.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/data/backend.dart';
import 'package:nikah_app/l10n/app_strings.dart';
import 'package:nikah_app/main.dart';
import 'package:nikah_app/models/expert_desk.dart';
import 'package:nikah_app/models/notification_item.dart';
import 'package:nikah_app/models/qa.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_backend.dart';

const QaExpert mufti = QaExpert(id: '', name: 'Salman Qureshi', title: 'Mufti', madhab: 'hanafi', about: 'Teaches fiqh.');
const QaExpert lawyer = QaExpert(id: '', name: 'Sana Mirza', title: 'Advocate', madhab: 'legal', enrolment: 'D/1/2010');
const QaExpert advisor = QaExpert(id: '', name: 'Hina Sheikh', title: 'Counsellor', madhab: 'advisor');

const String longAnswer = 'Mahr is the right of the wife. It is better to give it at the time of nikah.';

ExpertQuestion question(
  String id, {
  bool mine = false,
  String note = '',
  String draft = '',
  QaStatus status = QaStatus.open,
  int helpful = 0,
  bool public = true,
  String madhab = 'hanafi',
}) =>
    ExpertQuestion(
      id: id,
      category: 'nikah',
      madhab: madhab,
      text: 'Question $id about mahr?',
      status: status,
      public: public,
      mine: mine,
      askedAt: DateTime.now().subtract(const Duration(days: 3)),
      dueAt: mine ? DateTime.now().add(const Duration(days: 2)) : null,
      returnNote: note,
      draftBody: draft,
      draftReferences: draft.isEmpty ? const <QaReference>[] : const <QaReference>[QaReference(type: 'hadith', source: 'Bukhari', detail: '5090')],
      answer: status == QaStatus.open ? null : QaAnswer(body: longAnswer, references: const <QaReference>[], at: DateTime.now()),
      helpful: helpful,
    );

/// The server moves a question to them when they take it.
class DeskBackend extends FakeBackend {
  @override
  Future<void> claimQuestion(String id, {bool release = false}) async {
    await super.claimQuestion(id, release: release);
    final ExpertDesk d = desk!;
    desk = ExpertDesk(me: d.me, trusted: d.trusted, open: <ExpertQuestion>[
      for (final ExpertQuestion q in d.open) q.id == id ? question(id, mine: !release, madhab: q.madhab) : q,
    ], answered: d.answered);
  }

  @override
  Future<bool> answerQuestion(String id, String body, List<QaReference> references) async {
    final bool published = await super.answerQuestion(id, body, references);
    final ExpertDesk d = desk!;
    desk = ExpertDesk(
      me: d.me,
      trusted: d.trusted,
      open: d.open.where((ExpertQuestion q) => q.id != id).toList(),
      answered: <ExpertQuestion>[question(id, mine: true, status: QaStatus.answered), ...d.answered],
    );
    return published;
  }
}

void main() {
  late DeskBackend backend;
  late RemoteAppStore store;
  late GoRouter router;

  Future<void> open(
    WidgetTester tester, {
    ExpertDesk? desk,
    bool invited = false,
    bool claim = true,
    bool welcomed = true,
    ReviewStage stage = ReviewStage.draft,
    Map<String, dynamic>? draft,
  }) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{
      AppStore.kWelcomeSeen: true,
      if (welcomed) 'bk_expert_welcome_me': true,
      'bk_pledge_me': true,
    });
    backend = DeskBackend()
      ..desk = desk
      ..invited = invited
      ..draft = draft;
    store = RemoteAppStore(await SharedPreferences.getInstance(), backend);
    addTearDown(store.dispose);
    router = buildRouter(store);
    await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(value: store, child: NikahApp(router: router, intro: false)));
    backend.auth.add(AuthUser(uid: 'me', email: 'me@example.com', emailProved: true, isExpert: claim, isApproved: stage == ReviewStage.approved));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    backend.account.add(AccountState(stage: stage));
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

  testWidgets('someone the owner invited goes straight to their own pages, never to the steps of a member', (WidgetTester tester) async {
    await open(tester, invited: true, claim: false, welcomed: false, desk: ExpertDesk(me: mufti, open: <ExpertQuestion>[question('a')]));
    expect(backend.calls, containsAllInOrder(<String>['takeUpInvites', 'refreshClaims', 'getExpertDesk']));
    expect(backend.calls, isNot(contains('findMyAccount')));
    expect(at(), AppRoutes.expertWelcome);
    expect(find.text('Mufti Salman Qureshi'), findsOneWidget);
    expect(find.text('The MyQalb team has added you as a scholar.'), findsOneWidget);

    await tapOn(tester, 'desk_begin');
    expect(at(), AppRoutes.expertHome);
    expect(find.text('question is waiting for you'), findsOneWidget);
    expect(find.text('Question a about mahr?'), findsOneWidget);
    // Nothing of the matchmaking app opens for them.
    router.go(AppRoutes.homeDiscovery);
    await tester.pumpAndSettle();
    expect(at(), AppRoutes.expertHome);
  });

  testWidgets('anyone else new starts as a member', (WidgetTester tester) async {
    await open(tester, claim: false);
    expect(backend.calls, contains('takeUpInvites'));
    expect(at(), AppRoutes.quickStart);
    router.go(AppRoutes.expertHome);
    await tester.pumpAndSettle();
    expect(at(), AppRoutes.quickStart);
  });

  testWidgets('a scholar takes a question, writes with a reference, looks at it and sends it', (WidgetTester tester) async {
    await open(tester, desk: ExpertDesk(me: mufti, open: <ExpertQuestion>[question('a')]));
    await tapOn(tester, 'desk_answer_a');
    expect(backend.calls, contains('claim:a'));
    expect(at(), AppRoutes.expertQuestion('a'));

    await tapOn(tester, 'desk_look');
    expect(find.text('Write at least 40 characters.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('desk_body')), longAnswer);
    await tapOn(tester, 'desk_look');
    expect(find.text('Add at least one reference.'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('reference_source_0')));
    await tester.enterText(find.byKey(const Key('reference_source_0')), 'An-Nisa');
    await tester.enterText(find.byKey(const Key('reference_detail_0')), '4:4');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Saved on this phone'), findsOneWidget);
    expect(AnswerDraft.read(store.prefs, 'me', 'a')?.body, longAnswer);

    await tapOn(tester, 'desk_look');
    expect(find.byKey(const Key('desk_preview')), findsOneWidget);
    expect(find.text('An-Nisa, 4:4'), findsOneWidget);
    expect(find.text('Our team reads it first, then members see it. We will tell you.'), findsOneWidget);
    // Back returns to the words, not out of the page.
    await tapOn(tester, 'desk_change');
    expect(find.text(longAnswer), findsOneWidget);
    await tapOn(tester, 'desk_look');

    await tapOn(tester, 'desk_send');
    expect(backend.calls, contains('answer:a:$longAnswer'));
    expect(backend.sentReferences.single.detail, '4:4');
    expect(at(), AppRoutes.expertAnswers);
    expect(find.text('Our team is reading it'), findsOneWidget);
    expect(AnswerDraft.read(store.prefs, 'me', 'a'), isNull, reason: 'sent, so the copy on the phone goes');
  });

  testWidgets('an answer that could not be sent stays on the phone', (WidgetTester tester) async {
    await open(tester, desk: ExpertDesk(me: advisor, open: <ExpertQuestion>[question('a', mine: true, madhab: 'advisor')]));
    await tapOn(tester, 'desk_continue_a');
    await tester.enterText(find.byKey(const Key('desk_body')), longAnswer);
    await tester.pump(const Duration(seconds: 1));
    // An advisor needs no reference.
    await tapOn(tester, 'desk_look');
    backend.failOn = 'answer';
    await tapOn(tester, 'desk_send');
    expect(find.text('refused'), findsOneWidget);
    expect(find.byKey(const Key('desk_preview')), findsOneWidget);
    expect(AnswerDraft.read(store.prefs, 'me', 'a')?.body, longAnswer);
  });

  testWidgets('what the team sent back opens with its note and their own words', (WidgetTester tester) async {
    await open(tester, desk: ExpertDesk(me: mufti, open: <ExpertQuestion>[
      question('b', mine: true, note: 'Please add the number.', draft: 'My first words'), question('a'),
    ]));
    expect(find.text('“Please add the number.”'), findsOneWidget);
    await tapOn(tester, 'desk_fix_b');
    expect(find.text('Our team wrote: Please add the number.'), findsOneWidget);
    expect(find.text('My first words'), findsOneWidget);
    expect(find.text('5090'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('desk_leave')), 200, scrollable: find.byType(Scrollable).first);
    await tapOn(tester, 'desk_leave');
    expect(backend.calls, contains('release:b'));
    expect(at(), AppRoutes.expertHome);
  });

  testWidgets('a notification opens a question to read before taking it, and says when it is gone', (WidgetTester tester) async {
    await open(tester, desk: ExpertDesk(me: mufti, open: <ExpertQuestion>[question('a')]));
    AppNav.openLink(router, safeDeepLink('/expert/q/a')!);
    await tester.pumpAndSettle();
    expect(backend.calls, isNot(contains('claim:a')), reason: 'reading it takes nothing');
    await tapOn(tester, 'desk_take');
    expect(find.byKey(const Key('desk_body')), findsOneWidget);

    router.go(AppRoutes.expertQuestion('other'));
    await tester.pumpAndSettle();
    expect(find.textContaining('not open any more'), findsOneWidget);
    await tapOn(tester, 'desk_back');
    expect(at(), AppRoutes.expertHome);
  });

  testWidgets('news about a question loads the desk again', (WidgetTester tester) async {
    await open(tester, desk: const ExpertDesk(me: mufti));
    expect(find.text('No question is waiting'), findsOneWidget);
    NotificationItem news(String id) =>
        NotificationItem(id: id, type: NotificationType.fromServer('expert'), title: 'A new question for you', body: '', createdAt: DateTime.now());
    backend.notifications.add(<NotificationItem>[news('1')]);
    await tester.pumpAndSettle();
    backend.desk = ExpertDesk(me: mufti, open: <ExpertQuestion>[question('a')]);
    backend.notifications.add(<NotificationItem>[news('1'), news('2')]);
    await tester.pumpAndSettle();
    expect(find.text('Question a about mahr?'), findsOneWidget);
  });

  testWidgets('their answers show where each one is, and a lawyer gets no count', (WidgetTester tester) async {
    final List<ExpertQuestion> answered = <ExpertQuestion>[
      question('t', status: QaStatus.answered),
      question('p', status: QaStatus.published, helpful: 18),
      question('s', status: QaStatus.published, public: false),
    ];
    await open(tester, desk: ExpertDesk(me: mufti, answered: answered));
    await tapOn(tester, 'desk_tab_answers');
    expect(find.text('Helped 18 people'), findsOneWidget);
    expect(find.text('Only the person who asked can read it'), findsOneWidget);
    await tapOn(tester, 'answers_team');
    expect(find.byKey(const Key('answer_t')), findsOneWidget);
    expect(find.byKey(const Key('answer_p')), findsNothing);
    await tapOn(tester, 'answer_t');
    expect(find.text(longAnswer), findsOneWidget);

    await open(tester, desk: ExpertDesk(me: lawyer, answered: answered));
    expect(find.textContaining('Bar Council does not allow it'), findsOneWidget);
    await tapOn(tester, 'desk_tab_answers');
    expect(find.textContaining('Helped'), findsNothing);
  });

  testWidgets('on a new phone an expert sees how it works first, once', (WidgetTester tester) async {
    await open(tester, welcomed: false, desk: const ExpertDesk(me: mufti));
    expect(at(), AppRoutes.expertWelcome);
    await tapOn(tester, 'desk_begin');
    expect(at(), AppRoutes.expertHome);
  });

  testWidgets('their page is changed by the team, and only a member finds the way to the matchmaking app', (WidgetTester tester) async {
    await open(tester, desk: const ExpertDesk(me: mufti));
    await tapOn(tester, 'desk_tab_me');
    expect(find.text('Teaches fiqh.'), findsOneWidget);
    expect(find.byKey(const Key('open_member_app')), findsNothing);
    await tapOn(tester, 'desk_notify');
    expect(store.wantsNotification('questions'), isFalse);
    await tapOn(tester, 'desk_how');
    expect(at(), AppRoutes.expertWelcome);
    await tapOn(tester, 'desk_begin');
    await tapOn(tester, 'desk_ask_change');
    expect(at(), AppRoutes.support);
    expect(find.text('Please change this on my page: '), findsOneWidget);
  });

  testWidgets('a member who also answers starts at the desk and can go between the two', (WidgetTester tester) async {
    await open(tester,
        stage: ReviewStage.approved,
        draft: <String, dynamic>{'quickStart': true, 'dateOfBirth': 883612800000, 'gender': 'male', 'fullName': 'Salman'},
        desk: ExpertDesk(me: mufti, open: <ExpertQuestion>[question('a')]));
    expect(backend.calls.where((String c) => c == 'takeUpInvites'), hasLength(1), reason: 'asked once, since they may be on the team too');
    expect(at(), AppRoutes.expertHome);
    await tapOn(tester, 'desk_tab_me');
    await tapOn(tester, 'open_member_app');
    expect(at(), AppRoutes.homeDiscovery);
    router.go(AppRoutes.homeProfile);
    await tester.pumpAndSettle();
    await tapOn(tester, 'open_expert_desk');
    expect(at(), AppRoutes.expertHome);
  });

  testWidgets('switched off, the desk closes at once', (WidgetTester tester) async {
    await open(tester, desk: ExpertDesk(me: mufti, open: <ExpertQuestion>[question('a')]));
    backend.account.add(const AccountState(expert: false));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(store.isExpert, isFalse);
    expect(store.expertDesk, isNull);
    expect(at(), AppRoutes.quickStart);
    expect(backend.calls, contains('refreshClaims'));
  });

  testWidgets('a desk that could not load offers to try again', (WidgetTester tester) async {
    await open(tester);
    expect(find.text('Scholars only.'), findsOneWidget);
    backend.desk = const ExpertDesk(me: mufti);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('No question is waiting'), findsOneWidget);
  });

  test('every reason an answer cannot be sent has a translation, and links lead only where they should', () {
    const QaReference ok = QaReference(type: 'quran', source: 'An-Nisa', detail: '4:4');
    final List<String?> problems = <String?>[
      answerProblem('Yes', const <QaReference>[ok], ExpertKind.scholar),
      answerProblem('a' * 6001, const <QaReference>[ok], ExpertKind.scholar),
      answerProblem(longAnswer, const <QaReference>[], ExpertKind.legal),
      answerProblem(longAnswer, List<QaReference>.filled(11, ok), ExpertKind.scholar),
      answerProblem(longAnswer, const <QaReference>[QaReference(type: 'book', source: '', detail: '4')], ExpertKind.advisor),
      answerProblem(longAnswer, const <QaReference>[QaReference(type: 'book', source: 'A book', detail: '')], ExpertKind.advisor),
    ];
    for (final String? p in problems) {
      expect(AppStrings.table, contains(p));
    }
    expect(answerProblem(longAnswer, const <QaReference>[], ExpertKind.advisor), isNull);
    expect(safeDeepLink('/expert/answers'), '/expert/answers');
    expect(safeDeepLink('/expert/q/a/b'), isNull);
    expect(safeDeepLink('/expert/me'), isNull);
  });

  test('the desk reads what the server sends', () {
    final ExpertDesk d = ExpertDesk.fromJson(<String, dynamic>{
      'me': <String, dynamic>{'name': 'S', 'title': 'Mufti', 'madhab': 'hanafi', 'trusted': true, 'showInstitution': true, 'answered': 2},
      'open': <dynamic>[
        <String, dynamic>{'id': 'a', 'text': 'x', 'status': 'open', 'assignedTo': 'me', 'dueAt': 5, 'returnNote': 'note', 'draft': <String, dynamic>{'body': 'b', 'references': <dynamic>[]}},
        <String, dynamic>{'id': 'b', 'text': 'y', 'status': 'open', 'assignedTo': null, 'public': false},
      ],
      'answered': <dynamic>[],
    });
    expect(d.trusted && d.showsPlaces, isTrue);
    expect(d.returned.single.draftBody, 'b');
    expect(d.fresh.single.public, isFalse);
  });
}
