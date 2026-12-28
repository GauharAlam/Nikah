// Draws the real app screens for the landing website, so the site never shows
// an app that does not exist. One example pair runs through all of them: this
// is Sara's phone, and Yusuf is the person she meets. Neither is a real member.
//
//   python3 tool/landing/make_screens.py
//
// runs this file and writes landing/img/app/*.webp. It is not a test, so it is
// not in test/ and `flutter test` does not run it by itself.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/data/backend.dart';
import 'package:nikah_app/models/chat_message.dart';
import 'package:nikah_app/models/match_profile.dart';
import 'package:nikah_app/models/nikah_journey.dart';
import 'package:nikah_app/models/proposal.dart';
import 'package:nikah_app/models/qa.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:nikah_app/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/helpers/fake_backend.dart';

final String _out = Platform.environment['LANDING_OUT']!;
const double _w = 390;
const double _h = 844;

/// Serves the blurred example photos from the folder of the script.
class _Photos extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client();
}

class _Client extends Fake implements HttpClient {
  @override
  bool autoUncompress = true;
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _Request(File('$_out/${url.pathSegments.last}').readAsBytesSync());
}

class _Request extends Fake implements HttpClientRequest {
  _Request(this.bytes);
  final Uint8List bytes;
  @override
  final HttpHeaders headers = _Headers();
  @override
  Future<HttpClientResponse> close() async => _Response(bytes);
}

class _Headers extends Fake implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}
}

class _Response extends Fake implements HttpClientResponse {
  _Response(this.bytes);
  final Uint8List bytes;
  @override
  int get statusCode => 200;
  @override
  int get contentLength => bytes.length;
  @override
  HttpClientResponseCompressionState get compressionState => HttpClientResponseCompressionState.notCompressed;
  @override
  StreamSubscription<List<int>> listen(void Function(List<int>)? onData,
          {Function? onError, void Function()? onDone, bool? cancelOnError}) =>
      Stream<List<int>>.value(bytes).listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);
}

MatchProfile _man(String id, String name, int age, String work, String university, String city, int fit,
        {bool family = false, Map<String, dynamic> more = const <String, dynamic>{}}) =>
    MatchProfile.fromCard(<String, dynamic>{
      'id': id,
      'name': name,
      'age': age,
      'gender': 'male',
      'profession': work,
      'university': university,
      'education': 'Bachelors',
      'location': city,
      'country': 'India',
      'matchPercent': fit,
      'verified': true,
      'verifiedDocs': <String>['name-proof', 'education-proof'],
      'activeDaysAgo': 0,
      'photos': <String>['https://photos/$id.png'],
      'photosMasked': true,
      'sect': 'Sunni',
      'madhab': 'Hanafi',
      'height': '5\'10"',
      'maritalStatus': 'Never married',
      'marriageReadiness': 'Ready within 1 year',
      'languages': 'Urdu, Hindi, English',
      'prayer': 'Alhamdulillah, always',
      'practices': <String>['Halal food', 'No alcohol'],
      'interests': <String>['Reading books', 'Travel', 'Cooking'],
      'aboutMe': 'I work in Bengaluru and go home to Aligarh for every Eid. Looking for someone kind, who laughs easily.',
      if (family) 'family': <String, dynamic>{'type': 'Nuclear family', 'location': city},
      ...more,
    });

Future<void> main() async {
  testWidgets('landing screens', (WidgetTester tester) async {
    HttpOverrides.global = _Photos();
    await tester.runAsync(() async {
      Future<void> font(String family, List<String> files) async {
        final FontLoader l = FontLoader(family);
        for (final String f in files) {
          l.addFont(Future<ByteData>.value(ByteData.sublistView(File(f).readAsBytesSync())));
        }
        await l.load();
      }

      await font(AppTheme.fontFamily, <String>[
        for (final String w in <String>['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) 'assets/fonts/PlusJakartaSans-$w.ttf',
      ]);
      await font(AppTheme.displayFamily, <String>['assets/fonts/DMSerifDisplay-Regular.ttf']);
      await font('MaterialIcons',
          <String>['${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
    });

    tester.view
      ..physicalSize = const Size(_w * 2, _h * 2)
      ..devicePixelRatio = 2
      ..padding = const FakeViewPadding(top: 88, bottom: 24)
      ..viewPadding = const FakeViewPadding(top: 88, bottom: 24);

    final MatchProfile yusuf = _man('yusuf', 'Yusuf', 29, 'Software Engineer', 'Aligarh Muslim University', 'Aligarh', 87,
        more: <String, dynamic>{'workCity': 'Bengaluru', 'currentState': 'Karnataka'});
    final MatchProfile zayd =
        _man('zayd', 'Zayd', 31, 'Doctor', 'Jamia Hamdard', 'Lucknow', 82, more: <String, dynamic>{'aboutMe': 'Paediatrician. Family first, then chai.'});
    final MatchProfile omar =
        _man('omar', 'Omar', 28, 'Lawyer', 'Jamia Millia Islamia', 'Delhi', 78, more: <String, dynamic>{'verified': false, 'verifiedDocs': <String>[], 'isNew': true});

    final FakeBackend backend = FakeBackend()
      ..pages = <IntroductionPage>[
        IntroductionPage(<MatchProfile>[yusuf, zayd, omar], null, freeLeft: 12),
      ]
      ..fullProfiles = <String, MatchProfile>{
        'yusuf': yusuf,
        'zayd': zayd,
        'omar': omar,
        'imran': _man('imran', 'Imran', 33, 'Consultant', 'Delhi University', 'Delhi', 61),
      }
      ..draft = <String, dynamic>{'quickStart': true, 'gender': 'female', 'fullName': 'Sara', 'phone': '9800000000'};
    final DateTime now = DateTime.now();
    final QaItem question = QaItem(
      id: 'q1',
      category: 'nikah',
      madhab: 'hanafi',
      text: 'Does the mahr have to be given on the day of the nikah, or can part of it wait?',
      status: QaStatus.published,
      publishedAt: now.subtract(const Duration(days: 2)),
      helpful: 0,
      answer: QaAnswer(
        name: 'Example Scholar',
        title: 'Mufti',
        madhab: 'hanafi',
        expert: 'e1',
        at: now.subtract(const Duration(days: 2)),
        body: 'The mahr is her right. It is better to give it at the time of the nikah. If both agree, all or part of it may be '
            'given later, but it stays a debt on the husband until it is paid.',
        references: const <QaReference>[QaReference(type: 'quran', source: 'An-Nisa', detail: '4:4')],
      ),
    );
    backend
      ..qaPublished = <QaItem>[question]
      ..answers['me'] = <String, String>{
        'deen1': 'I pray five times and read a little Quran after Fajr. I am working on being more patient.',
        'char1': 'I go quiet first, then I want to talk it through the same day.',
      }
      ..answers['yk'] = <String, String>{
        'deen1': 'Fajr on time is still my struggle on work days. The rest, alhamdulillah.',
        'char1': 'A walk, then an apology if I was wrong. I do not like sleeping on a fight.',
      };

    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues(<String, Object>{
      AppStore.kWelcomeSeen: true,
      'bk_pledge_me': true,
      'bk_wali_choice_me': <String>['yk', 'imran'],
    });
    final RemoteAppStore store = RemoteAppStore(await SharedPreferences.getInstance(), backend);
    final GoRouter router = buildRouter(store);
    final GlobalKey key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: ChangeNotifierProvider<AppStore>.value(
        value: store,
        child: MaterialApp.router(debugShowCheckedModeBanner: false, theme: AppTheme.lightTheme, routerConfig: router),
      ),
    ));

    Future<void> settle() async {
      for (int i = 0; i < 4; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await tester.pump(const Duration(milliseconds: 400));
      }
      // Some screens have an animation that never ends.
      try {
        await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 4));
      } on Object catch (_) {}
    }

    Future<void> shot(String name) async {
      await settle();
      await tester.runAsync(() async {
        final ui.Image image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final ByteData data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        File('$_out/$name.png').writeAsBytesSync(data.buffer.asUint8List());
      });
    }

    // The strip that offers the personality quiz; the first thing a member closes.
    Future<void> closeQuiz() async {
      await settle();
      final Finder close = find.descendant(of: find.byKey(const Key('chat_personality_prompt')), matching: find.byType(IconButton));
      if (close.evaluate().isNotEmpty) await tester.tap(close.first);
    }

    ChatMessage say(String id, String text, MessageSender from, int minutesAgo, {String? name, String? relationship, bool mine = false, String? note}) {
      final DateTime at = DateTime(now.year, now.month, now.day, 20, 40).subtract(Duration(minutes: minutesAgo));
      return ChatMessage(
        id: id,
        text: text,
        time: '${at.hour - 12}:${at.minute.toString().padLeft(2, '0')} PM',
        createdAt: at,
        sender: from,
        senderName: name,
        relationship: relationship,
        ownFamily: mine,
        note: note,
      );
    }

    backend.auth.add(const AuthUser(uid: 'me', email: 'sara@example.com', emailProved: true, isApproved: true, phone: '+919800000000'));
    await settle();
    backend.account.add(const AccountState(stage: ReviewStage.approved, proposalsSentToday: 1));
    await settle();

    router.go(AppRoutes.homeDiscovery);
    await settle();
    await tester.drag(find.byType(PageView).first, const Offset(0, -600));
    await shot('today-2');
    await tester.drag(find.byType(PageView).first, const Offset(0, -600));
    await shot('today-3');
    // The first card last: the "Swipe up" hint is gone once a member has swiped.
    for (int i = 0; i < 2; i++) {
      await tester.drag(find.byType(PageView).first, const Offset(0, 600));
      await settle();
    }
    await shot('today-1');

    backend.proposals.add(<Proposal>[
      Proposal(id: 'p1', profileId: 'yusuf', direction: ProposalDirection.incoming, status: ProposalStatus.pending, createdAt: now),
      Proposal(id: 'p2', profileId: 'zayd', direction: ProposalDirection.incoming, status: ProposalStatus.pending, createdAt: now),
    ]);
    router.go(AppRoutes.homeProposals);
    await shot('proposals');
    backend.proposals.add(const <Proposal>[]);

    router.go(AppRoutes.homeDiscovery);
    unawaited(router.push(AppRoutes.matchDetail('yusuf')));
    await shot('profile');
    router.pop();

    // After a match the photo is not blurred and the full name shows. There is no
    // clear photo of a man who does not exist, so this one has none.
    MatchThread pair({bool agreed = false, bool answered = true}) => MatchThread(
        pairId: 'me_yk', otherId: 'yk', isOpen: true, talked: true, answered: answered, theyAnswered: true, meetingAt: now.subtract(const Duration(days: 3)), agreed: agreed);
    backend.fullProfiles['yk'] = _man('yk', 'Yusuf Khan', 29, 'Software Engineer', 'Aligarh Muslim University', 'Aligarh', 87,
        family: true, more: <String, dynamic>{'activeNow': true, 'photosMasked': false, 'photos': <String>[]});
    backend
      ..readers = const ChatReaders(mine: <ChatReader>[ChatReader(name: 'Abu', relationship: 'father')])
      ..matches.add(<MatchThread>[pair()]);
    backend.familyAdmin.add(const FamilyAdmin(members: <FamilyMember>[
      FamilyMember(uid: 'abu', name: 'Abu', relationship: 'father', permissions: <String>['view_shortlist', 'read_chats']),
      FamilyMember(uid: 'apa', name: 'Apa', relationship: 'sister', permissions: <String>['view_shortlist']),
    ]));
    await settle();

    unawaited(router.push(AppRoutes.chat('yk')));
    await settle();
    backend.messages.add(<ChatMessage>[
      say('1', 'Assalamu alaikum Sara. How was your week?', MessageSender.match, 34),
      say('2', 'Walaikum assalam! Busy, alhamdulillah. Exams are finally over.', MessageSender.user, 31),
      say('3', 'Mashallah! That calls for chai.', MessageSender.match, 29),
      say('4', 'My mother asked if our families could speak this Sunday.', MessageSender.match, 12),
      say('5', 'I would like that. Abu is here with us, let me ask him.', MessageSender.user, 9),
      say('6', 'Walaikum assalam beta. Sunday after Asr is good for us.', MessageSender.chaperone, 4, name: 'Abu', relationship: 'father', mine: true),
    ]);
    await closeQuiz();
    await shot('chat-family');
    router.pop();
    await settle();

    unawaited(router.push(AppRoutes.journey('yk')));
    await shot('journey');
    router.pop();
    await settle();
    unawaited(router.push(AppRoutes.journeyQuestions('yk')));
    await shot('questions');
    router.pop();
    await settle();

    backend.journeyNotes.add(const <String, JourneyNote>{'yk': JourneyNote(istikhara: true)});
    await settle();
    unawaited(router.push(AppRoutes.journey('yk')));
    await shot('decision');
    backend.matches.add(<MatchThread>[pair(agreed: true)]);
    await shot('agreed');
    router.pop();
    await settle();

    backend.readers = const ChatReaders();
    backend.matches.add(<MatchThread>[MatchThread(pairId: 'me_imran', otherId: 'imran', isOpen: true, talked: true)]);
    await settle();
    unawaited(router.push(AppRoutes.chat('imran')));
    await settle();
    backend.messages.add(<ChatMessage>[
      say('1', 'Assalamu alaikum, nice to meet you.', MessageSender.match, 40),
      say('2', 'Walaikum assalam. Same here.', MessageSender.user, 38),
      say('3', 'What do you do for work?', MessageSender.user, 30),
      say('4', 'Business. It is going very well.', MessageSender.match, 26),
      say('5', 'I made good money in crypto. Send 20,000 today and I will double it for you.', MessageSender.match, 2),
    ]);
    await closeQuiz();
    await shot('chat-warning');
    router.pop();
    await settle();

    unawaited(router.push(AppRoutes.familyCircle));
    await shot('family');
    router.pop();
    await settle();

    router.go(AppRoutes.qa);
    await shot('community');
    router.go(AppRoutes.qaItem('q1'));
    await shot('answer');
    unawaited(router.push(AppRoutes.partnerPreferences));
    await shot('preferences');

    await tester.pumpWidget(const SizedBox());
    store.dispose();
    await tester.pump(const Duration(seconds: 10));
  });
}
