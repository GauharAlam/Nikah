// The first screens a new phone sees, the congratulations after quick start,
// and the photo grid's empty places.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:nikah_app/screens/registered_screen.dart';
import 'package:nikah_app/widgets/photo_manager.dart';

import '../helpers/test_app.dart';

void main() {
  const Map<String, Object> newPhone = <String, Object>{AppStore.kWelcomeSeen: false};

  testWidgets('a new phone sees two welcome pages, then sign-in, and only once', (WidgetTester tester) async {
    final (AppStore store, _) = await pumpApp(tester, prefs: newPhone);
    expect(find.byKey(const Key('welcome_purpose')), findsOneWidget);
    expect(find.byKey(const Key('continue_phone')), findsNothing);

    await tap(tester, find.byKey(const Key('welcome_next')));
    expect(find.byKey(const Key('welcome_why')), findsOneWidget);
    expect(find.text('Every profile is ID checked by our team before it goes live.'), findsOneWidget);
    expect(find.text('Invite your family to help. They never see your chats.'), findsOneWidget);

    await tap(tester, find.byKey(const Key('welcome_next')));
    expect(find.byKey(const Key('continue_phone')), findsOneWidget);
    expect(store.welcomeSeen, isTrue);
    expect(store.prefs.getBool(AppStore.kWelcomeSeen), isTrue);
  });

  testWidgets('Skip goes straight to sign-in', (WidgetTester tester) async {
    await pumpApp(tester, prefs: newPhone);
    await tap(tester, find.byKey(const Key('welcome_skip')));
    expect(find.byKey(const Key('continue_phone')), findsOneWidget);
  });

  testWidgets('back on the second page returns to the first', (WidgetTester tester) async {
    await pumpApp(tester, prefs: newPhone);
    await tap(tester, find.byKey(const Key('welcome_next')));
    expect(find.byKey(const Key('welcome_why')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('welcome_purpose')), findsOneWidget);
  });

  testWidgets('the sign-in screen says every profile is ID checked', (WidgetTester tester) async {
    await pumpApp(tester);
    expect(
      find.descendant(of: find.byKey(const Key('landing_verified')), matching: find.text('Every profile is ID checked')),
      findsOneWidget,
    );
  });

  group('congratulations', () {
    Future<void> show(WidgetTester tester) async {
      Widget page(String name) => Scaffold(body: Text(name));
      final GoRouter router = GoRouter(
        initialLocation: AppRoutes.registered,
        routes: <RouteBase>[
          GoRoute(path: AppRoutes.registered, builder: (_, _) => const RegisteredScreen()),
          GoRoute(path: AppRoutes.startProfile, builder: (_, _) => page('profile steps')),
          GoRoute(path: AppRoutes.homeDiscovery, builder: (_, _) => page('today')),
        ],
      );
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
    }

    testWidgets('leads on to the full profile', (WidgetTester tester) async {
      await show(tester);
      expect(find.text('Congratulations!'), findsOneWidget);
      await tester.tap(find.byKey(const Key('registered_create')));
      await tester.pumpAndSettle();
      expect(find.text('profile steps'), findsOneWidget);
    });

    testWidgets('or lets them look around first', (WidgetTester tester) async {
      await show(tester);
      await tester.tap(find.byKey(const Key('registered_later')));
      await tester.pumpAndSettle();
      expect(find.text('today'), findsOneWidget);
    });
  });

  testWidgets('an empty photo grid has a main place and five more, each opening the picker', (WidgetTester tester) async {
    int opened = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PhotoManager(
            photos: const <String>[],
            rejected: const <String>[],
            onRemove: (_) {},
            onReorder: (_) {},
            onAdd: () => opened++,
          ),
        ),
      ),
    ));
    expect(find.text('Main photo'), findsOneWidget);
    expect(find.text('Add photo'), findsNWidgets(5));
    await tester.tap(find.byKey(const Key('add_more_photos')));
    await tester.tap(find.text('Add photo').first);
    expect(opened, 2);
  });
}
