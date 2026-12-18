// The Discover deck on the production store: a vertical, reel-style feed.
// Refreshing and paging must never take cards away or leave a member stuck on
// the last one.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nikah_app/data/backend.dart';
import 'package:nikah_app/models/match_profile.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:nikah_app/screens/discovery_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_backend.dart';

void main() {
  late FakeBackend backend;
  late RemoteAppStore store;

  Finder deckCard(String id) => find.byKey(Key('discovery_card_$id'));

  IntroductionPage page(List<String> ids, {String? cursor}) =>
      IntroductionPage(ids.map(card).toList(), cursor);

  Future<void> open(WidgetTester tester, List<IntroductionPage> pages) async {
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      backend = FakeBackend();
      backend.pages = pages.isEmpty ? <IntroductionPage>[] : pages;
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
    await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(
      value: store,
      child: const MaterialApp(home: DiscoveryScreen()),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> pull(WidgetTester tester) async {
    await tester.fling(find.byType(PageView), const Offset(0, 500), 1200);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  /// Up, to the next profile.
  Future<void> swipe(WidgetTester tester) async {
    await tester.drag(find.byType(PageView), const Offset(0, -600));
    await tester.pumpAndSettle();
  }

  testWidgets('pulling down replaces the deck with the new page', (WidgetTester tester) async {
    await open(tester, <IntroductionPage>[page(<String>['a', 'b'])]);
    expect(deckCard('a'), findsOneWidget);

    backend.pages = <IntroductionPage>[page(<String>['c'])];
    await pull(tester);

    expect(deckCard('c'), findsOneWidget);
    expect(deckCard('a'), findsNothing);
    expect(store.discoveredProfiles.map((MatchProfile p) => p.id), <String>['c']);
  });

  testWidgets('a failed pull keeps the cards and says why', (WidgetTester tester) async {
    await open(tester, <IntroductionPage>[page(<String>['a', 'b'])]);

    backend.failOn = 'fetchIntroductions';
    await pull(tester);

    expect(deckCard('a'), findsOneWidget);
    expect(store.discoveredProfiles, hasLength(2));
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('a failed next page offers a retry on the last swipe', (WidgetTester tester) async {
    await open(tester, <IntroductionPage>[page(<String>['a', 'b'], cursor: '2')]);

    backend.failOn = 'fetchIntroductions';
    await swipe(tester);
    await swipe(tester);
    expect(find.text('Try again'), findsOneWidget);

    backend.pages = <IntroductionPage>[page(<String>['c'])];
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(deckCard('c'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('a card holds the place of a page still loading', (WidgetTester tester) async {
    await open(tester, <IntroductionPage>[page(<String>['a', 'b'], cursor: '2')]);

    final Completer<void> gate = Completer<void>();
    backend.gate = gate;
    await tester.drag(find.byType(PageView), const Offset(0, -600));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await tester.drag(find.byType(PageView), const Offset(0, -600));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('deck_skeleton')), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('deck_skeleton')), findsNothing);
  });

  testWidgets('the feed moves up and down, never sideways', (WidgetTester tester) async {
    await open(tester, <IntroductionPage>[page(<String>['a', 'b', 'c'])]);
    expect(tester.widget<PageView>(find.byType(PageView)).scrollDirection, Axis.vertical);
    expect(find.byKey(const Key('discovery_swipe_hint')), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(deckCard('a'), findsOneWidget, reason: 'a sideways drag does nothing');

    await swipe(tester);
    expect(deckCard('b'), findsOneWidget);
    expect(find.byKey(const Key('discovery_swipe_hint')), findsNothing, reason: 'the hint goes after the first move');

    await tester.drag(find.byType(PageView), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(deckCard('a'), findsOneWidget, reason: 'down goes back');
  });

  testWidgets('a single card can still be pulled to refresh', (WidgetTester tester) async {
    await open(tester, <IntroductionPage>[page(<String>['a'])]);
    expect(find.byKey(const Key('discovery_swipe_hint')), findsNothing);
    backend.pages = <IntroductionPage>[page(<String>['d'])];
    await pull(tester);
    expect(deckCard('d'), findsOneWidget);
  });

  testWidgets('the profile of the day leads the deck with its own tag', (WidgetTester tester) async {
    await open(tester, <IntroductionPage>[
      IntroductionPage(<MatchProfile>[
        MatchProfile.fromCard(<String, dynamic>{'id': 'potd', 'name': 'Sara', 'age': 27, 'profileOfDay': true}),
        card('b'),
      ], null),
    ]);
    expect(deckCard('potd'), findsOneWidget);
    expect(find.byKey(const Key('profile_of_day_tag')), findsOneWidget);
    expect(find.text('Profile of the day'), findsOneWidget);
  });

  testWidgets('a near fit says it is a little outside the preferences', (WidgetTester tester) async {
    await open(tester, <IntroductionPage>[
      IntroductionPage(<MatchProfile>[
        MatchProfile.fromCard(<String, dynamic>{'id': 'near', 'name': 'Hiba', 'age': 31, 'nearFit': true}),
        card('b'),
      ], null),
    ]);
    expect(find.byKey(const Key('near_fit_near')), findsOneWidget);
    expect(find.text('A little outside your preferences'), findsOneWidget);
    await swipe(tester);
    expect(find.byKey(const Key('near_fit_b')), findsNothing, reason: 'a strict fit has no label');
  });

  testWidgets('one profile fills the page, with the photo on top and the choices below', (WidgetTester tester) async {
    await open(tester, <IntroductionPage>[
      IntroductionPage(<MatchProfile>[
        MatchProfile.fromCard(<String, dynamic>{
          'id': 'a', 'name': 'Ayesha Khan', 'age': 26, 'university': 'Jamia Millia Islamia',
          'photos': <String>['https://example.com/a.jpg'],
        }),
        MatchProfile.fromCard(<String, dynamic>{'id': 'b', 'name': 'Zainab', 'age': 25, 'photos': <String>['https://example.com/b.jpg']}),
      ], null),
    ]);
    final Rect screen = Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(tester.getRect(deckCard('a')).height, greaterThan(screen.height * 0.75), reason: 'the card fills the page');
    expect(find.text('Zainab, 25').hitTestable(), findsNothing, reason: 'the next profile waits off the page');
    // First name and age, the university seal on the photo, and the choices.
    expect(find.text('Ayesha'), findsOneWidget);
    expect(find.descendant(of: deckCard('a'), matching: find.byKey(const Key('university_badge'))), findsOneWidget);
    final Rect photo = tester.getRect(find.descendant(of: deckCard('a'), matching: find.byType(Image)).first);
    final Rect view = tester.getRect(find.byKey(const Key('card_view_a')));
    final Rect heart = tester.getRect(find.byKey(const Key('discovery_intro_a')));
    expect(photo.top, lessThan(view.top));
    expect(view.bottom, lessThanOrEqualTo(screen.bottom));
    expect(heart.width, lessThan(view.width), reason: 'View profile is the big button; the heart is small');
    expect(heart.center.dy, moreOrLessEquals(view.center.dy, epsilon: 1), reason: 'on one row');
  });

  testWidgets('a live, ID-checked member shows Live and Verified at the top right', (WidgetTester tester) async {
    await open(tester, <IntroductionPage>[
      IntroductionPage(<MatchProfile>[
        MatchProfile.fromCard(<String, dynamic>{
          'id': 'a', 'name': 'Ayesha', 'age': 26, 'activeNow': true, 'verifiedDocs': <String>['name-proof'],
          'photos': <String>['https://example.com/a.jpg'],
        }),
        MatchProfile.fromCard(<String, dynamic>{'id': 'b', 'name': 'Zainab', 'age': 25, 'activeDaysAgo': 2}),
      ], null),
    ]);
    final Finder live = find.descendant(of: deckCard('a'), matching: find.byKey(const Key('discovery_live')));
    final Finder verified = find.descendant(of: deckCard('a'), matching: find.byKey(const Key('discovery_verified')));
    expect(live, findsOneWidget);
    expect(verified, findsOneWidget);
    expect(find.text('Active now'), findsOneWidget);
    final Rect card = tester.getRect(deckCard('a'));
    expect(tester.getRect(verified).center.dx, greaterThan(card.center.dx), reason: 'on the right');
    expect(tester.getRect(live).top, lessThan(card.top + 80), reason: 'at the top');

    await swipe(tester);
    expect(find.descendant(of: deckCard('b'), matching: find.byKey(const Key('discovery_live'))), findsNothing);
    expect(find.descendant(of: deckCard('b'), matching: find.byKey(const Key('discovery_verified'))), findsNothing);
    expect(find.text('Active 2d ago'), findsOneWidget);
  });

  testWidgets('the save button bookmarks the profile', (WidgetTester tester) async {
    await open(tester, <IntroductionPage>[page(<String>['a', 'b'])]);
    expect(store.isBookmarked('a'), isFalse);
    await tester.tap(find.byKey(const Key('discovery_save_a')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('bookmark:a:true'));
  });

  testWidgets('the heart asks first when the profile was not opened, and can still send', (WidgetTester tester) async {
    await open(tester, <IntroductionPage>[page(<String>['a', 'b'])]);
    await tester.tap(find.byKey(const Key('discovery_intro_a')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('look_first_sheet')), findsOneWidget);
    expect(find.text('You have not seen the whole profile'), findsOneWidget);
    expect(backend.calls.where((String c) => c.startsWith('propose:')), isEmpty);

    await tester.tap(find.byKey(const Key('look_first_send')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('propose:a'));
  });

  testWidgets('closing the question sends nothing', (WidgetTester tester) async {
    await open(tester, <IntroductionPage>[page(<String>['a', 'b'])]);
    await tester.tap(find.byKey(const Key('discovery_intro_a')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 40));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('look_first_sheet')), findsNothing);
    expect(backend.calls.where((String c) => c.startsWith('propose:')), isEmpty);
  });

  group('filters', () {
    int fetches() => backend.calls.where((String c) => c.startsWith('fetchIntroductions')).length;

    testWidgets('applying the same filters again does not reload the deck', (WidgetTester tester) async {
      await open(tester, <IntroductionPage>[page(<String>['a', 'b'])]);
      final int before = fetches();
      store.setFilters(store.filters.copyWith());
      await tester.pumpAndSettle();
      expect(fetches(), before);
      expect(deckCard('a'), findsOneWidget, reason: 'the cards stay');
    });

    testWidgets('new filters reload the deck once', (WidgetTester tester) async {
      await open(tester, <IntroductionPage>[page(<String>['a', 'b'])]);
      final int before = fetches();
      backend.pages = <IntroductionPage>[page(<String>['w'])];
      store.setFilters(store.filters.copyWith(waliVerifiedOnly: true));
      await tester.pumpAndSettle();
      expect(fetches(), before + 1);
      expect(store.discoveredProfiles.map((MatchProfile p) => p.id), <String>['w']);
    });

    testWidgets('filters applied while the deck is still loading never show the old results',
        (WidgetTester tester) async {
      await open(tester, <IntroductionPage>[page(<String>['a'])]);
      // A slow load for the old filters is still on its way…
      final Completer<void> slow = Completer<void>();
      backend.gate = slow;
      unawaited(store.refreshIntroductions());
      await tester.pump();
      // …when new filters are applied. Their page comes back first.
      backend.pages = <IntroductionPage>[page(<String>['new']), page(<String>['old'])];
      store.setFilters(store.filters.copyWith(waliVerifiedOnly: true));
      await tester.pumpAndSettle();
      slow.complete();
      await tester.pumpAndSettle();
      expect(backend.fetchedWith.last.waliVerifiedOnly, isTrue, reason: 'the new filters were asked for');
      expect(store.discoveredProfiles.map((MatchProfile p) => p.id), <String>['new']);
      expect(deckCard('old'), findsNothing, reason: 'the late page for the old filters is dropped');
      expect(store.isLoadingIntroductions, isFalse);
    });
  });

  testWidgets('a profile the server does not return is not asked for on every redraw', (WidgetTester tester) async {
    await open(tester, <IntroductionPage>[page(<String>['a'])]);
    backend.hiddenProfiles.add('gone');
    await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(
      value: store,
      child: Builder(
        builder: (BuildContext context) => Text(
          context.watch<AppStore>().profileById('gone').name,
          textDirection: TextDirection.ltr,
        ),
      ),
    ));
    for (int i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(backend.calls.where((String c) => c == 'getProfiles').length, 1);
  });
}
