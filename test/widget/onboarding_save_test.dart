import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/models/ward_profile.dart';
import 'package:nikah_app/providers/app_store.dart';

import '../helpers/test_app.dart';

class _FakePicker extends ImagePickerPlatform {
  _FakePicker(this.paths);
  final List<String> paths;

  @override
  Future<List<XFile>> getMultiImageWithOptions({
    MultiImagePickerOptions options = const MultiImagePickerOptions(),
  }) async =>
      <XFile>[for (final String p in paths) XFile(p)];
}

Map<String, Object> _at(int step, {String name = 'Sara Khan'}) => <String, Object>{
      'bk_stage': 'onboarding',
      'bk_profile': WardProfile.encode(
        WardProfile(onboardingStep: step, displayName: name, height: '5\'4"', quickStart: true, dateOfBirth: DateTime(1998)),
      ),
    };

/// The Android back button, as the system sends it.
Future<void> systemBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

void main() {
  useFakeImageTransport();

  testWidgets('photos upload with a line that fills, then the card closes by itself', (WidgetTester tester) async {
    final Directory dir = await tester.runAsync(() => Directory.systemTemp.createTemp('photo')) as Directory;
    addTearDown(() => dir.deleteSync(recursive: true));
    final List<String> photos = <String>['${dir.path}/a.png', '${dir.path}/b.png'];
    for (final String p in photos) {
      await tester.runAsync(() => File(p).writeAsBytes(<int>[0x89, 0x50]));
    }
    final ImagePickerPlatform real = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = _FakePicker(photos);
    addTearDown(() => ImagePickerPlatform.instance = real);

    final (AppStore store, GoRouter router) = await pumpApp(tester, prefs: _at(5));
    router.go(AppRoutes.onboarding);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('onboarding_next')));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('upload_progress')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Uploaded'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.byKey(const Key('upload_progress')), findsNothing, reason: 'the card closes once done');
    expect(store.profile!.photos, photos);
    await drain(tester);
  });

  testWidgets('what is typed is saved without pressing Next', (WidgetTester tester) async {
    final (AppStore store, GoRouter router) = await pumpApp(tester, prefs: _at(1, name: 'Sa'));
    router.go(AppRoutes.onboarding);
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('full_name')), 'Sara Begum');
    await tester.pump(const Duration(seconds: 2));
    expect(store.profile!.displayName, 'Sara Begum');
    expect(store.profile!.onboardingStep, 1);
    await drain(tester);
  });

  testWidgets('Back goes a step back and keeps what was filled in', (WidgetTester tester) async {
    final (AppStore store, GoRouter router) = await pumpApp(tester, prefs: _at(2));
    router.go(AppRoutes.onboarding);
    await tester.pumpAndSettle();
    expect(find.text('Where is home?'), findsOneWidget);
    expect(find.byKey(const Key('onboarding_back')), findsOneWidget);

    await tap(tester, find.byKey(const Key('current_same_as_home')));
    await tap(tester, find.byKey(const Key('onboarding_back')));
    expect(find.text("Let's start with you"), findsOneWidget);
    expect(find.byKey(const Key('onboarding_back')), findsNothing, reason: 'nothing before the first step');
    expect(store.profile!.onboardingStep, 1);
    expect(store.profile!.workSameAsHome, isFalse, reason: 'the choice on step 2 is kept');

    await drain(tester);
  });

  testWidgets('the phone back button on a step goes back, and on the first step saves and leaves', (
    WidgetTester tester,
  ) async {
    final (AppStore store, GoRouter router) = await pumpApp(tester, prefs: _at(4));
    router.go(AppRoutes.onboarding);
    await tester.pumpAndSettle();
    expect(find.text('Your studies and work'), findsOneWidget);

    await systemBack(tester);
    expect(find.text('Your deen and family'), findsOneWidget);
    await systemBack(tester);
    expect(find.text('Where is home?'), findsOneWidget);
    await systemBack(tester);
    expect(find.text("Let's start with you"), findsOneWidget);

    await tester.enterText(find.byKey(const Key('full_name')), 'Sara Begum');
    await systemBack(tester);
    expect(find.text("Let's start with you"), findsNothing, reason: 'it left the form');
    expect(router.routerDelegate.currentConfiguration.uri.path, AppRoutes.homeDiscovery);
    expect(store.profile!.displayName, 'Sara Begum', reason: 'saved on the way out');

    // Coming back opens the same step with the same details.
    router.go(AppRoutes.onboarding);
    await tester.pumpAndSettle();
    expect(find.text("Let's start with you"), findsOneWidget);
    expect(find.text('Sara Begum'), findsOneWidget);
    await drain(tester);
  });

  testWidgets('the close button on the first step saves and leaves', (WidgetTester tester) async {
    final (AppStore store, GoRouter router) = await pumpApp(tester, prefs: _at(1));
    router.go(AppRoutes.onboarding);
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('full_name')), 'Sara Noor');
    await tap(tester, find.byKey(const Key('onboarding_leave')));
    expect(router.routerDelegate.currentConfiguration.uri.path, AppRoutes.homeDiscovery);
    expect(store.profile!.displayName, 'Sara Noor');
    await drain(tester);
  });

  testWidgets('from the documents screen, a button leads back to the profile steps', (WidgetTester tester) async {
    final (_, GoRouter router) = await pumpApp(tester, prefs: _at(7));
    router.go(AppRoutes.onboarding);
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const Key('step_doc_name-proof')));
    expect(router.state.uri.path, AppRoutes.verifyProfile);

    final Finder leave = find.byKey(const Key('verification_continue'));
    expect(leave, findsOneWidget);
    await tap(tester, leave);
    expect(router.state.uri.path, AppRoutes.onboarding);
    expect(find.byKey(const Key('onboarding_next')), findsOneWidget, reason: 'back on step 7, ready to go on');
    await drain(tester);
  });

  testWidgets('back on the start page goes to Today, never out of the app', (WidgetTester tester) async {
    final (_, GoRouter router) = await pumpApp(tester, prefs: _at(1));
    router.go(AppRoutes.startProfile);
    await tester.pumpAndSettle();
    await systemBack(tester);
    expect(router.state.uri.path, AppRoutes.homeDiscovery);

    router.go(AppRoutes.startProfile);
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const Key('start_profile_back')));
    expect(router.state.uri.path, AppRoutes.homeDiscovery);
    await drain(tester);
  });
}
