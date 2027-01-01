// Email and password: joining, proving the email, and the page everyone passes
// once. The real router and production store, so a gate that leaks would show.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/data/backend.dart';
import 'package:nikah_app/main.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_backend.dart';

void main() {
  late FakeBackend backend;
  late RemoteAppStore store;
  late GoRouter router;

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{AppStore.kWelcomeSeen: true});
    backend = FakeBackend();
    store = RemoteAppStore(await SharedPreferences.getInstance(), backend);
    addTearDown(store.dispose);
    router = buildRouter(store);
    await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(value: store, child: NikahApp(router: router, intro: false)));
  }

  String at() => router.state.matchedLocation;

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pump();
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String key, String text) => tester.enterText(find.byKey(Key(key)), text);

  /// Signed in, with [requirePassword] switched on and the profile live.
  Future<void> live(WidgetTester tester, AuthUser user, {bool requirePassword = true}) async {
    backend.draft = <String, dynamic>{'quickStart': true, 'dateOfBirth': 883612800000, 'gender': 'male', 'fullName': 'Ali', 'email': 'typed@x.com'};
    backend.auth.add(user);
    await tester.pumpAndSettle();
    backend.account.add(const AccountState(stage: ReviewStage.approved));
    backend.limits.add(AppLimits(requirePassword: requirePassword));
    await tester.pumpAndSettle();
    store.acceptPledge();
    await tester.pumpAndSettle();
  }

  testWidgets('joining with an email: nothing opens or loads until the link is opened', (WidgetTester tester) async {
    await open(tester);
    backend.auth.add(null);
    await tester.pumpAndSettle();
    await tap(tester, 'landing_join');
    await tap(tester, 'signin_email');
    await type(tester, 'login_email', 'not an email');
    await type(tester, 'login_password', 'short');
    await tap(tester, 'login_submit');
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Use at least 10 characters.'), findsOneWidget);
    expect(backend.calls, isEmpty);

    await type(tester, 'login_email', ' Sara@X.com ');
    await type(tester, 'login_password', 'a-long-password');
    await tap(tester, 'login_submit');
    expect(backend.calls, <String>['joinWithEmail:sara@x.com']);

    const AuthUser unproved = AuthUser(uid: 'me', email: 'sara@x.com', byPassword: true, hasPassword: true);
    backend.auth.add(unproved);
    await tester.pumpAndSettle();
    expect(at(), AppRoutes.loginDetails);
    expect(find.textContaining('sara@x.com'), findsOneWidget);
    expect(backend.calls.last, 'sendEmailProof');
    router.go(AppRoutes.homeDiscovery);
    await tester.pumpAndSettle();
    expect(at(), AppRoutes.loginDetails);
    expect(backend.calls, isNot(contains('findMyAccount')), reason: 'the server would refuse it');

    await tap(tester, 'login_link_opened');
    expect(find.byKey(const Key('login_error')), findsOneWidget);

    // Opened. Coming back to the app is enough.
    backend.linkOpened = true;
    final int checks = backend.calls.where((String c) => c == 'checkEmailProof').length;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(backend.calls.where((String c) => c == 'checkEmailProof').length, checks + 1);
    backend.auth.add(const AuthUser(uid: 'me', email: 'sara@x.com', byPassword: true, hasPassword: true, emailProved: true));
    await tester.pumpAndSettle();
    expect(at(), AppRoutes.quickStart);
    expect(tester.widget<TextFormField>(find.descendant(of: find.byKey(const Key('quick_email')), matching: find.byType(TextFormField))).controller!.text,
        'sara@x.com');
    await tester.pump(const Duration(minutes: 1));
  });

  testWidgets('both pages offer Google, phone, then email, and open the form only for email', (WidgetTester tester) async {
    await open(tester);
    backend.auth.add(null);
    await tester.pumpAndSettle();
    for (final (String button, String title) in <(String, String)>[
      ('landing_join', 'Create your account'),
      ('landing_sign_in', 'Welcome back'),
    ]) {
      await tap(tester, button);
      expect(find.text(title), findsOneWidget);
      double top(String key) => tester.getTopLeft(find.byKey(Key(key))).dy;
      expect(top('signin_google'), lessThan(top('signin_phone')));
      expect(top('signin_phone'), lessThan(top('signin_email')));
      expect(find.byKey(const Key('login_password')), findsNothing);
      expect(find.byKey(const Key('login_submit')), findsNothing);

      await tap(tester, 'signin_email');
      expect(find.byKey(const Key('signin_email')), findsNothing);
      expect(find.byKey(const Key('login_submit')), findsOneWidget);
      expect(find.byKey(const Key('login_forgot')), button == 'landing_join' ? findsNothing : findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
    }

    // The wrong button is no dead end, and what was typed stays.
    await tap(tester, 'landing_join');
    await tap(tester, 'signin_email');
    await type(tester, 'login_email', 'sara@x.com');
    await tap(tester, 'login_switch');
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('sara@x.com'), findsOneWidget);
    expect(find.byKey(const Key('login_forgot')), findsOneWidget);
    await tap(tester, 'signin_phone');
    expect(at(), AppRoutes.signIn);
  });

  testWidgets('Google works from either page, and a failure says so', (WidgetTester tester) async {
    await open(tester);
    backend.auth.add(null);
    await tester.pumpAndSettle();
    await tap(tester, 'landing_join');
    backend.failNext = const BackendException('Too many attempts. Please wait and try again.');
    await tap(tester, 'signin_google');
    expect(backend.calls, <String>['google']);
    expect(find.text('Too many attempts. Please wait and try again.'), findsOneWidget);
    await tap(tester, 'login_switch');
    expect(find.byKey(const Key('login_error')), findsNothing);
    await tap(tester, 'signin_google');
    expect(backend.calls, <String>['google', 'google']);
  });

  testWidgets('a wrong password says so, and Forgot password sends a link', (WidgetTester tester) async {
    await open(tester);
    backend.auth.add(null);
    await tester.pumpAndSettle();
    await tap(tester, 'landing_sign_in');
    await tap(tester, 'signin_email');
    await tap(tester, 'login_forgot');
    expect(find.text('Type your email first, then tap Forgot password.'), findsOneWidget);

    await type(tester, 'login_email', 'sara@x.com');
    await type(tester, 'login_password', 'old');
    backend.failNext = const BackendException('That email and password do not match.');
    await tap(tester, 'login_submit');
    expect(backend.calls, <String>['signInWithEmail:sara@x.com'], reason: 'an old short password may still be tried');
    expect(find.text('That email and password do not match.'), findsOneWidget);

    await tap(tester, 'login_forgot');
    expect(backend.calls.last, 'sendPasswordLink:sara@x.com');
    expect(find.byKey(const Key('login_good')), findsOneWidget);
    expect(find.byKey(const Key('login_error')), findsNothing);
  });

  testWidgets('a member who joined by phone sets both once, after opening the link', (WidgetTester tester) async {
    await open(tester);
    const AuthUser phone = AuthUser(uid: 'me', phone: '+911', isApproved: true);
    await live(tester, phone);
    expect(at(), AppRoutes.loginDetails);
    for (final String path in <String>[AppRoutes.homeDiscovery, AppRoutes.settings, AppRoutes.matchDetail('a')]) {
      expect(guardRoute(store, path), AppRoutes.loginDetails, reason: path);
    }
    expect(guardRoute(store, AppRoutes.support), isNull, reason: 'help stays open');

    expect(find.text('typed@x.com'), findsOneWidget, reason: 'the email they gave before');
    await type(tester, 'login_email', 'ali@x.com');
    await type(tester, 'login_password', 'a-long-password');
    await tap(tester, 'login_submit');
    expect(backend.calls, contains('sendLoginEmailLink:ali@x.com'));
    expect(backend.calls, isNot(contains('setLoginPassword')));
    await tap(tester, 'login_link_opened');
    expect(find.byKey(const Key('login_error')), findsOneWidget);
    expect(at(), AppRoutes.loginDetails);

    backend.linkOpened = true;
    await tap(tester, 'login_link_opened');
    backend.auth.add(const AuthUser(uid: 'me', phone: '+911', email: 'ali@x.com', emailProved: true, byPassword: true, hasPassword: true, isApproved: true));
    await tester.pumpAndSettle();
    expect(at(), AppRoutes.homeDiscovery);
    await tester.pump(const Duration(minutes: 1));
  });

  testWidgets('a Google member only chooses a password', (WidgetTester tester) async {
    await open(tester);
    await live(tester, const AuthUser(uid: 'me', email: 'g@x.com', emailProved: true, isApproved: true));
    expect(at(), AppRoutes.loginDetails);
    backend.emailProved = true;
    await type(tester, 'login_password', 'a-long-password');
    await tap(tester, 'login_submit');
    expect(backend.calls, contains('setLoginPassword'));
    expect(backend.calls.where((String c) => c.startsWith('sendLoginEmailLink')), isEmpty);
    expect(find.text('Check your email'), findsNothing);
  });

  testWidgets('with the setting off nobody is held up, and Settings still offers it', (WidgetTester tester) async {
    await open(tester);
    await live(tester, const AuthUser(uid: 'me', phone: '+911', isApproved: true), requirePassword: false);
    expect(at(), AppRoutes.homeDiscovery);
    expect(guardRoute(store, AppRoutes.loginDetails), AppRoutes.homeDiscovery);
    expect(guardRoute(store, AppRoutes.settingsLogin), isNull);
  });

  testWidgets('a second account made by mistake is not asked for a password first', (WidgetTester tester) async {
    await open(tester);
    backend.existing = const ExistingAccount(method: 'phone', hint: '+91•••••••233');
    backend.auth.add(const AuthUser(uid: 'new', email: 'sara@x.com', emailProved: true));
    await tester.pump();
    backend.limits.add(const AppLimits(requirePassword: true));
    await tester.pumpAndSettle();
    expect(at(), AppRoutes.quickStart);
    expect(find.byKey(const Key('existing_account')), findsOneWidget);
  });
}
