// Brothers and sisters, interests and lifestyle, the Smoking filter, and the
// Filters count that now comes from the server.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nikah_app/data/backend.dart';
import 'package:nikah_app/data/option_lists.dart';
import 'package:nikah_app/models/filters.dart';
import 'package:nikah_app/models/match_profile.dart';
import 'package:nikah_app/models/ward_profile.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:nikah_app/screens/edit_profile_screen.dart';
import 'package:nikah_app/screens/filters_screen.dart';
import 'package:nikah_app/screens/islamic_practice_screen.dart';
import 'package:nikah_app/screens/match_detail_screen.dart';
import 'package:nikah_app/services/biodata_pdf.dart';
import 'package:nikah_app/widgets/how_to_use_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_backend.dart';
import '../helpers/test_app.dart';

void main() {
  late FakeBackend backend;
  late RemoteAppStore store;

  Future<void> signIn(WidgetTester tester, {Map<String, dynamic>? draft, Map<String, MatchProfile>? profiles}) async {
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{AppStore.kWelcomeSeen: true});
      backend = FakeBackend()..draft = draft;
      if (profiles != null) backend.fullProfiles = profiles;
      store = RemoteAppStore(await SharedPreferences.getInstance(), backend);
      backend.auth.add(const AuthUser(uid: 'me', isApproved: true, phone: '+911'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      backend.account.add(const AccountState(stage: ReviewStage.approved));
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    addTearDown(store.dispose);
  }

  /// With [canGoBack], there is a page under [screen] to return to.
  Future<void> show(WidgetTester tester, Widget screen, {bool canGoBack = false}) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final GoRouter router = GoRouter(
      initialLocation: canGoBack ? '/under/x' : '/x',
      routes: <RouteBase>[
        GoRoute(path: '/x', builder: (_, _) => screen),
        GoRoute(
          path: '/under',
          builder: (_, _) => const Scaffold(body: Text('the page before')),
          routes: <RouteBase>[GoRoute(path: 'x', builder: (_, _) => screen)],
        ),
      ],
    );
    await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(
      value: store,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }

  /// The save button keeps spinning here, as this test page has nowhere to go back to.
  Future<void> saved(WidgetTester tester) async {
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> scrollTo(WidgetTester tester, String key) async {
    await tester.scrollUntilVisible(find.byKey(Key(key)), 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
  }

  group('Edit Biodata', () {
    useFakeImageTransport();

    const Map<String, dynamic> approvedDraft = <String, dynamic>{
      'fullName': 'Ayesha Khan', 'gender': 'female', 'maritalStatus': 'Never married',
      'marriageReadiness': 'Ready within 6 months', 'homeCity': 'Lucknow', 'homeState': 'Uttar Pradesh',
      'homeCountry': 'India', 'height': "5' 4\"", 'almaMaters': <String>['Aligarh Muslim University'],
      'qualification': 'B.Tech / BE', 'profession': 'Software Engineer / Developer', 'madhab': 'Hanafi',
      'photos': <String>['photos/me/1.jpg'], 'stepVersion': 2,
    };

    testWidgets('asks for brothers and sisters separately, and saves both', (WidgetTester tester) async {
      await signIn(tester, draft: approvedDraft);
      await show(tester, const EditProfileScreen());
      expect(find.byKey(const Key('pick_siblings')), findsNothing);

      await scrollTo(tester, 'pick_brothers');
      await tester.tap(find.byKey(const Key('pick_brothers')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2').last);
      await tester.pumpAndSettle();
      await scrollTo(tester, 'pick_sisters');
      await tester.tap(find.byKey(const Key('pick_sisters')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('0').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Save changes'));
      await saved(tester);
      expect(backend.savedDraft!['brothers'], '2');
      expect(backend.savedDraft!['sisters'], '0');
    });

    testWidgets('interests and lifestyle are optional, and at most eight interests', (WidgetTester tester) async {
      await signIn(tester, draft: approvedDraft);
      await show(tester, const EditProfileScreen());
      for (final String interest in OptionLists.interests.take(9)) {
        await scrollTo(tester, 'interest_$interest');
        await tester.tap(find.byKey(Key('interest_$interest')));
        await tester.pump();
      }
      expect(find.text('Choose up to 8 interests.'), findsOneWidget);
      await scrollTo(tester, 'smoking_Never');
      await tester.tap(find.byKey(const Key('smoking_Never')));
      await tester.pump();
      await scrollTo(tester, 'fitness_Gym regularly');
      await tester.tap(find.byKey(const Key('fitness_Gym regularly')));
      await tester.pump();
      // Tapping the chosen answer again clears it.
      await tester.tap(find.byKey(const Key('fitness_Gym regularly')));
      await tester.pump();

      await tester.tap(find.byTooltip('Save changes'));
      await saved(tester);
      expect(backend.savedDraft!['interests'], OptionLists.interests.take(8).toList());
      expect(backend.savedDraft!['smoking'], 'Never');
      expect(backend.savedDraft!['fitness'], '');
      expect(backend.calls, contains('submitEdits'));
    });
  });

  testWidgets('How to use MyQalb shows the live limits, and unlimited for Premium', (WidgetTester tester) async {
    Future<void> open() async {
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    Future<void> push(void Function() change) async {
      await tester.runAsync(() async {
        change();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pumpAndSettle();
    }

    await signIn(tester);
    await show(tester, Scaffold(
      body: Builder(builder: (BuildContext c) =>
          TextButton(onPressed: () => showHowToUseSheet(c, store), child: const Text('open'))),
    ));
    await push(() => backend.limits.add(const AppLimits(proposalsPerDay: 7, decisionsPerDay: 12, freeProfileWindow: 'day')));
    await open();
    for (final String text in <String>['7', 'Free proposals daily', '15', 'Fresh profiles daily', '12', '"Not for me" daily']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    await tester.tap(find.byKey(const Key('how_to_got_it')));
    await tester.pumpAndSettle();

    await push(() => backend.account.add(AccountState(
        stage: ReviewStage.approved, premiumUntil: DateTime.now().add(const Duration(days: 30)))));
    await open();
    expect(find.text('Unlimited'), findsNWidgets(2));
    expect(find.text('Free proposals daily'), findsNothing);
    expect(find.text('"Not for me" daily'), findsOneWidget, reason: 'the same for everyone');
  });

  group('salah and Quran', () {
    Map<String, dynamic> draftWith(String prayer, String quran, int version, [List<String> lifestyle = const <String>[]]) =>
        <String, dynamic>{'prayerFrequency': prayer, 'quranComfort': quran, 'halalLifestyle': lifestyle, 'stepVersion': version};

    test('nothing is sent for a member who was never asked', () {
      final Map<String, dynamic> sent = const WardProfile().toDraft(qualificationGraduate: true);
      expect(<Object?>[sent['prayer'], sent['prayerFrequency'], sent['quranComfort']], everyElement(''));
      expect(WardProfile.fromDraft(sent).prayerFrequency, isNull);
    });

    test('what older builds filled in by themselves is not an answer; a real answer stays', () {
      final WardProfile guessed = WardProfile.fromDraft(draftWith('always', 'intermediate', 4));
      expect(guessed.prayerFrequency, isNull);
      expect(guessed.quranComfort, isNull);
      for (final Map<String, dynamic> real in <Map<String, dynamic>>[
        draftWith('always', 'beginner', 3),
        draftWith('always', 'intermediate', 3, <String>['Weekly halaqah']),
        draftWith('always', 'intermediate', 5),
      ]) {
        expect(WardProfile.fromDraft(real).prayerFrequency, PrayerFrequency.always, reason: '$real');
      }
    });

    testWidgets('the page chooses nothing, and saves only what was answered', (WidgetTester tester) async {
      await signIn(tester, draft: <String, dynamic>{'fullName': 'Ayesha Khan', 'gender': 'female', ...draftWith('always', 'intermediate', 3)});
      await show(tester, const IslamicPracticeStepScreen(), canGoBack: true);
      expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
      await tester.tap(find.byKey(const Key('practice_save')));
      await tester.pumpAndSettle();
      expect(find.text('Tell us how regularly you pray.'), findsOneWidget);
      expect(backend.calls, isNot(contains('submitEdits')));

      // The message goes away by itself before the answer under it is tapped.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Growing commitment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Growing commitment'));
      await tester.pumpAndSettle();
      await scrollTo(tester, 'quran_beginner');
      await tester.tap(find.byKey(const Key('quran_beginner')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('practice_save')));
      await tester.pumpAndSettle();
      expect(find.text('the page before'), findsOneWidget);
      expect(backend.savedDraft!['prayerFrequency'], 'growing');
      expect(backend.savedDraft!['prayer'], 'Growing commitment');
      expect(backend.savedDraft!['quranComfort'], 'beginner');
      expect(backend.calls, contains('submitEdits'));
    });
  });

  test('the new answers survive the draft and reach the biodata PDF', () {
    const WardProfile p = WardProfile(
      brothers: '2', sisters: '1', interests: <String>['Reading books', 'Trekking'], smoking: 'Never', fitness: 'Sometimes',
    );
    final WardProfile back = WardProfile.fromJson(p.toJson());
    expect(back.brothers, '2');
    expect(back.interests, <String>['Reading books', 'Trekking']);
    expect(back.fitness, 'Sometimes');
    final List<(String, String)> rows = BiodataPdf.rows(p, includePhone: false);
    expect(rows, containsAll(<(String, String)>[
      ('Brothers', '2'), ('Sisters', '1'), ('Interests', 'Reading books, Trekking'), ('Smoking', 'Never'),
    ]));
  });

  group('a profile page', () {
    MatchProfile card(Map<String, dynamic> extra) => MatchProfile.fromCard(<String, dynamic>{
          'id': 'p', 'name': 'Sara Khan', 'age': 27, ...extra,
        });

    testWidgets('shows interests and lifestyle', (WidgetTester tester) async {
      await signIn(tester, profiles: <String, MatchProfile>{
        'p': card(<String, dynamic>{'interests': <String>['Trekking', 'Cooking'], 'smoking': 'Never', 'fitness': 'Gym regularly'}),
      });
      await show(tester, const MatchDetailScreen(matchId: 'p'));
      await scrollTo(tester, 'profile_interests');
      expect(find.text('Trekking'), findsOneWidget);
      expect(find.text('Gym regularly'), findsOneWidget);
      expect(find.text('Never'), findsOneWidget);
    });

    testWidgets('after a match, brothers and sisters show; an old one-line answer still shows', (WidgetTester tester) async {
      await signIn(tester, profiles: <String, MatchProfile>{
        'p': card(<String, dynamic>{'family': <String, dynamic>{'brothers': '2', 'sisters': '0', 'siblings': 'old'}}),
        'q': MatchProfile.fromCard(<String, dynamic>{'id': 'q', 'name': 'Zara', 'age': 26, 'family': <String, dynamic>{'siblings': '3'}}),
      });
      await show(tester, const MatchDetailScreen(matchId: 'p'));
      await tester.scrollUntilVisible(find.text('Brothers'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Sisters'), findsOneWidget);
      expect(find.text('None'), findsOneWidget, reason: 'zero sisters reads as None');
      expect(find.text('old'), findsNothing);

      await show(tester, const MatchDetailScreen(matchId: 'q'));
      await tester.scrollUntilVisible(find.text('Siblings'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('3'), findsOneWidget);
    });
  });

  group('Filters', () {
    testWidgets('the count comes from the server, with near-fits apart', (WidgetTester tester) async {
      await signIn(tester);
      backend.introCount = const IntroductionCount(1, nearFit: 2);
      await show(tester, const FiltersScreen());
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(backend.calls.where((String c) => c.startsWith('countIntroductions')), hasLength(1));
      expect(find.text('1 profile matches · 2 nearly fit'), findsOneWidget);
    });

    testWidgets('when counting fails, no number is shown rather than a wrong one', (WidgetTester tester) async {
      await signIn(tester);
      backend.failOn = 'countIntroductions';
      await show(tester, const FiltersScreen());
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.textContaining('profiles match'), findsNothing);
      expect(find.text('Counting…'), findsOneWidget);
    });

    testWidgets('Non-smokers only is a filter, and it is counted again', (WidgetTester tester) async {
      await signIn(tester);
      backend.introCount = const IntroductionCount(5);
      await show(tester, const FiltersScreen());
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('5 profiles match'), findsOneWidget);
      await scrollTo(tester, 'filter_smoking');
      await tester.tap(find.byKey(const Key('filter_smoking')));
      await tester.pumpAndSettle();
      backend.introCount = const IntroductionCount(3);
      await tester.tap(find.text('Non-smokers only').last);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('3 profiles match'), findsOneWidget);
      expect(backend.calls.where((String c) => c.startsWith('countIntroductions')), hasLength(2));
    });
  });

  test('a non-smokers filter keeps only people who said never', () {
    const MatchFilters f = MatchFilters(smoking: MatchFilters.nonSmokers);
    MatchProfile p(String smoking) => MatchProfile.fromCard(<String, dynamic>{'id': 'x', 'name': 'X', 'age': 27, 'smoking': smoking});
    expect(f.acceptsProfile(p('Never')), isTrue);
    expect(f.acceptsProfile(p('Sometimes')), isFalse);
    expect(f.activeCount, 1);
    expect(MatchFilters.fromJson(f.toJson()).smoking, MatchFilters.nonSmokers);
  });
}
