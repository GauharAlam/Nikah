// The welcome animation over the real app: it plays, waits for the session,
// can be skipped, and always hands over to the screen underneath.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/main.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:nikah_app/widgets/app_intro.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_backend.dart';

void main() {
  late FakeBackend backend;

  Future<void> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{AppStore.kWelcomeSeen: true});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    backend = FakeBackend();
    final RemoteAppStore store = RemoteAppStore(prefs, backend);
    addTearDown(store.dispose);
    final GoRouter router = buildRouter(store);
    await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(value: store, child: NikahApp(router: router)));
    await tester.pump();
  }

  final Finder intro = find.byKey(const Key('app_intro'));

  testWidgets('plays a welcome, then shows the app', (WidgetTester tester) async {
    await start(tester);
    expect(intro, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2400));
    expect(find.text('WELCOME TO'), findsOneWidget);
    expect(find.text('educated'), findsOneWidget);
    expect(find.text('Every profile is reviewed by a person'), findsOneWidget);

    backend.auth.add(null);
    await tester.pump(AppIntro.playTime);
    await tester.pump();
    await tester.pump(AppIntro.exitTime);
    await tester.pumpAndSettle();
    expect(intro, findsNothing);
    expect(find.byKey(const Key('continue_phone')), findsOneWidget);
  });

  testWidgets('stays until the session is known, so no loading screen flashes', (WidgetTester tester) async {
    await start(tester);
    await tester.pump(AppIntro.playTime);
    await tester.pump(const Duration(seconds: 3));
    expect(intro, findsOneWidget);

    backend.auth.add(null);
    await tester.pump();
    await tester.pump();
    await tester.pump(AppIntro.exitTime);
    await tester.pumpAndSettle();
    expect(intro, findsNothing);
    expect(find.byKey(const Key('continue_phone')), findsOneWidget);
  });

  testWidgets('a tap skips it', (WidgetTester tester) async {
    await start(tester);
    backend.auth.add(null);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(intro);
    await tester.pump();
    await tester.pump();
    await tester.pump(AppIntro.exitTime);
    await tester.pumpAndSettle();
    expect(intro, findsNothing);
    expect(find.byKey(const Key('continue_phone')), findsOneWidget);
  });
}
