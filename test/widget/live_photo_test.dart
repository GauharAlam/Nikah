import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/models/verification_doc.dart';
import 'package:nikah_app/models/ward_profile.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:nikah_app/services/live_capture.dart';

import '../helpers/fake_phone.dart';
import '../helpers/test_app.dart';

void main() {
  useFakeImageTransport();
  late FakePhone phone;

  setUp(() {
    phone = FakePhone();
    CaptureDevice.instance = phone;
  });
  tearDown(() => CaptureDevice.instance = const CaptureDevice());

  Future<AppStore> open(WidgetTester tester) async {
    final (AppStore store, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    router.go(AppRoutes.verifyProfile);
    await tester.pumpAndSettle();
    return store;
  }

  Finder key(String k) => find.byKey(Key(k));
  bool cameraReady(WidgetTester tester) => tester.widget<FilledButton>(key('live_photo_open')).onPressed != null;
  VerificationDoc live(AppStore s) => s.verificationDocs.firstWhere((VerificationDoc d) => d.id == VerificationDoc.livePhoto);

  testWidgets('says what is recorded, and waits until location and the clock are on', (WidgetTester tester) async {
    phone.missing = <CaptureNeed>{CaptureNeed.location, CaptureNeed.clock};
    await open(tester);
    await tap(tester, find.text('Live photo'));

    expect(find.textContaining('will not be shown on your profile'), findsOneWidget);
    expect(find.textContaining('(KYC)'), findsOneWidget);
    expect(find.text('We record the photo, the date, the time and your location.'), findsOneWidget);
    expect(find.textContaining('gallery'), findsNothing);
    expect(cameraReady(tester), isFalse);

    await tester.tap(find.descendant(of: key('live_need_location'), matching: find.text('Turn on')));
    await tester.tap(find.descendant(of: key('live_need_clock'), matching: find.text('Turn on')));
    await tester.pumpAndSettle();
    expect(phone.opened, <CaptureNeed>[CaptureNeed.location, CaptureNeed.clock]);
    expect(cameraReady(tester), isFalse);

    // One is on when they come back from the settings: still not enough.
    phone.missing = <CaptureNeed>{CaptureNeed.clock};
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(cameraReady(tester), isFalse);
    phone.missing = <CaptureNeed>{};
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(cameraReady(tester), isTrue);
    await drain(tester);
  });

  testWidgets('turned off again just before the camera: it does not open', (WidgetTester tester) async {
    await open(tester);
    await tap(tester, find.text('Live photo'));
    expect(cameraReady(tester), isTrue);
    phone.missing = <CaptureNeed>{CaptureNeed.location};
    await tap(tester, key('live_photo_open'));
    expect(phone.photos, 0);
    expect(cameraReady(tester), isFalse);
    await drain(tester);
  });

  testWidgets('the photo is shown with its date, time and place, can be taken again, and is sent', (WidgetTester tester) async {
    final AppStore store = await open(tester);
    await tap(tester, find.text('Live photo'));
    await tap(tester, key('live_photo_open'));
    expect(find.text('26 Dec 2026, 3:30 PM'), findsOneWidget);
    expect(find.text('Patna, Bihar, India'), findsOneWidget);

    await tap(tester, key('live_photo_retake'));
    expect(key('live_photo_notice'), findsOneWidget);
    await tap(tester, key('live_photo_open'));
    expect(phone.photos, 2);
    expect(live(store).status, VerificationDocStatus.missing, reason: 'nothing is sent before Send');

    await tap(tester, key('live_photo_send'));
    await tester.pumpAndSettle();
    expect(live(store).status, VerificationDocStatus.pending);
    expect(store.profile?.photos ?? <String>[], isNot(contains('/none/2.jpg')));
    await drain(tester);
  });

  testWidgets('when the place cannot be found, it says so and lets them try again', (WidgetTester tester) async {
    phone.noPlace = true;
    await open(tester);
    await tap(tester, find.text('Live photo'));
    await tap(tester, key('live_photo_open'));
    expect(key('live_photo_error'), findsOneWidget);
    expect(cameraReady(tester), isTrue);
    await drain(tester);
  });

  Future<(AppStore, GoRouter)> photosStep(WidgetTester tester, {String managedBy = 'self', int step = 5}) async {
    final (AppStore store, GoRouter router) = await pumpApp(tester, prefs: <String, Object>{
      'bk_stage': 'onboarding',
      'bk_profile': WardProfile.encode(WardProfile(
        onboardingStep: step, displayName: 'Sara Khan', height: '5\'4"', quickStart: true, dateOfBirth: DateTime(1998), managedBy: managedBy,
        photos: const <String>['/none/a.jpg'],
      )),
    });
    router.go(AppRoutes.onboarding);
    await tester.pumpAndSettle();
    return (store, router);
  }

  testWidgets('the profile cannot go on without it: Next takes the photo first', (WidgetTester tester) async {
    final (AppStore store, _) = await photosStep(tester);
    final Finder next = key('onboarding_next');
    expect(find.text('Needed to send your profile.'), findsOneWidget);
    expect(find.descendant(of: next, matching: find.text('Take a live photo')), findsOneWidget);

    await tap(tester, next);
    expect(key('live_photo_notice'), findsOneWidget);
    expect(find.textContaining('not of yourself'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(store.profile!.onboardingStep, 5, reason: 'closing the sheet does not skip it');

    await tap(tester, next);
    await tap(tester, key('live_photo_open'));
    await tap(tester, key('live_photo_send'));
    await tester.pumpAndSettle();
    expect(find.text('Needed to send your profile.'), findsNothing);
    await tap(tester, next);
    expect(store.profile!.onboardingStep, 6);
    expect(live(store).isRequired, isFalse, reason: 'needed to join, but it earns no badge');
    await drain(tester);
  });

  testWidgets('a draft already past the photos cannot be sent without it', (WidgetTester tester) async {
    final (AppStore store, _) = await photosStep(tester, step: 8);
    await tap(tester, key('onboarding_next'));
    expect(key('onboarding_error'), findsOneWidget);
    expect(store.profile!.onboardingStep, 8);
    expect(find.text('Needs a look'), findsWidgets);
    await drain(tester);
  });

  testWidgets('for a profile made by family, it says whose face it must be', (WidgetTester tester) async {
    await photosStep(tester, managedBy: 'family');
    await tap(tester, key('live_photo_take'));
    expect(find.text('Take it of the person this profile is for, not of yourself.'), findsOneWidget);
    await drain(tester);
  });

  testWidgets('a document is sent as before: camera, gallery or PDF, and no location', (WidgetTester tester) async {
    phone.missing = <CaptureNeed>{CaptureNeed.location};
    final AppStore store = await open(tester);
    final VerificationDoc doc = store.verificationDocs.firstWhere((VerificationDoc d) => d.status.needsUpload && d.id != VerificationDoc.livePhoto);
    await tap(tester, find.text(doc.title));
    expect(key('live_photo_sheet'), findsNothing);
    expect(key('doc_gallery'), findsOneWidget);
    expect(key('doc_file'), findsOneWidget);
    await drain(tester);
  });
}
