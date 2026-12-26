// The first tips: each once, only for a new member, and only where there is something to point at.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/l10n/app_strings.dart';
import 'package:nikah_app/models/proposal.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:nikah_app/theme/app_theme.dart';

import '../helpers/test_app.dart';

void main() {
  useFakeImageTransport();
  // The test font is far wider than the app's own, so sizes need the real ones.
  setUpAll(() async {
    final FontLoader body = FontLoader(AppTheme.fontFamily);
    for (final String weight in <String>['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      body.addFont(rootBundle.load('assets/fonts/PlusJakartaSans-$weight.ttf'));
    }
    await body.load();
    await (FontLoader(AppTheme.displayFamily)..addFont(rootBundle.load('assets/fonts/DMSerifDisplay-Regular.ttf'))).load();
  });

  const Map<String, Object> fresh = <String, Object>{
    ...activePrefs,
    AppStore.kTips: <String>['today', 'proposals', 'journey'],
  };
  final Finder next = find.byKey(const Key('tip_next'));
  final Finder skip = find.byKey(const Key('tip_skip'));

  /// Long enough for a page to settle and its tip to come.
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, GoRouter router, String path) async {
    router.go(path);
    await settle(tester);
  }

  testWidgets('three tips on Today, one on Proposals and one on Journey, each once', (WidgetTester tester) async {
    final (AppStore store, GoRouter router) = await pumpApp(tester, prefs: fresh);
    await settle(tester);
    final int sent = store.sentProposals.length;
    final int deck = store.discoveredProfiles.length;
    for (final String title in <String>['View profile', 'Send proposal', 'Not for me']) {
      expect(find.text(title), findsWidgets);
      await tester.tap(next);
      await tester.pumpAndSettle();
    }
    expect(next, findsNothing);
    expect((store.sentProposals.length, store.discoveredProfiles.length), (sent, deck), reason: 'a tip presses nothing');

    await open(tester, router, AppRoutes.homeProposals);
    expect(find.text('Read before you answer'), findsOneWidget);
    // A tap anywhere moves on, and never reaches the page.
    await tester.tapAt(tester.getCenter(find.byKey(const Key('tab_me'))));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.homeProposals);

    await open(tester, router, AppRoutes.homeMatches);
    expect(find.text('Five steps to a nikah'), findsOneWidget);
    await tester.tap(next);
    await tester.pumpAndSettle();

    for (final String tab in <String>[AppRoutes.homeDiscovery, AppRoutes.homeProposals, AppRoutes.homeMatches]) {
      await open(tester, router, tab);
      expect(next, findsNothing, reason: '$tab again');
    }
    await drain(tester);
  });

  testWidgets('Skip turns every tip off, and Me brings them back', (WidgetTester tester) async {
    final (_, GoRouter router) = await pumpApp(tester, prefs: fresh);
    await settle(tester);
    await tester.tap(skip);
    await tester.pumpAndSettle();
    await open(tester, router, AppRoutes.homeProposals);
    expect(next, findsNothing);

    await open(tester, router, AppRoutes.homeProfile);
    await tap(tester, find.byKey(const Key('me_tips')));
    await settle(tester);
    expect(router.state.uri.path, AppRoutes.homeDiscovery);
    expect(next, findsOneWidget);
    // Back closes the tip, not the app, and leaves the other pages theirs.
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(next, findsNothing);
    await open(tester, router, AppRoutes.homeProposals);
    expect(next, findsOneWidget);
    await tester.tap(next);
    await drain(tester);
  });

  testWidgets('a member from before gets none', (WidgetTester tester) async {
    final (_, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    for (final String tab in <String>[AppRoutes.homeDiscovery, AppRoutes.homeProposals, AppRoutes.homeMatches]) {
      await open(tester, router, tab);
      expect(next, findsNothing);
    }
    await drain(tester);
  });

  testWidgets('no tip on an empty list, or under another page', (WidgetTester tester) async {
    final (AppStore store, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    router.push(AppRoutes.settings);
    await tester.pumpAndSettle();
    store.startTips();
    await settle(tester);
    expect(next, findsNothing, reason: 'Settings is over Today');
    router.pop();
    await settle(tester);
    expect(find.text('View profile'), findsWidgets);
    for (int i = 0; i < 3; i++) {
      await tester.tap(next);
      await tester.pumpAndSettle();
    }
    for (final Proposal p in store.pendingIncomingProposals.toList()) {
      store.declineProposal(p.profileId);
    }
    await open(tester, router, AppRoutes.homeProposals);
    expect(next, findsNothing);
    expect(store.tipWaiting(AppTips.proposals), isTrue, reason: 'kept for the first proposal');
    await drain(tester);
  });

  for (final AppLanguage language in <AppLanguage>[AppLanguage.english, AppLanguage.hinglish]) {
    testWidgets('the tips hold on a small phone with large text in ${language.name}', (WidgetTester tester) async {
      final (_, GoRouter router) = await pumpApp(tester, prefs: <String, Object>{
        ...fresh, 'bk_language': language.name,
      });
      addTearDown(() => AppStrings.current = AppLanguage.english);
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      // The first tip is open already, so it has to follow its button too.
      await settle(tester);
      for (int i = 0; i < 3; i++) {
        final Rect button = tester.getRect(next);
        expect(button.top >= 0 && button.bottom <= 740 && button.right <= 360, isTrue, reason: 'tip $i: $button');
        await tester.tap(next);
        await tester.pumpAndSettle();
      }
      for (final String tab in <String>[AppRoutes.homeProposals, AppRoutes.homeMatches]) {
        await open(tester, router, tab);
        expect(next.hitTestable(), findsOneWidget, reason: tab);
        await tester.tap(next);
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      await drain(tester);
    });
  }
}
