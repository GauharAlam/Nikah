import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'package:nikah_app/widgets/picker_sheets.dart';
import 'package:nikah_app/widgets/profile_form.dart';
import 'package:nikah_app/config/app_config.dart';
import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/l10n/app_strings.dart';
import 'package:nikah_app/models/chat_message.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:nikah_app/providers/demo_app_store.dart';
import 'package:nikah_app/models/verification_doc.dart';
import 'package:nikah_app/models/match_profile.dart';
import 'package:nikah_app/data/backend.dart';
import 'package:nikah_app/models/nikah_journey.dart';
import 'package:nikah_app/models/notification_item.dart';
import 'package:nikah_app/models/ward_profile.dart';
import 'package:nikah_app/theme/app_theme.dart';
import 'package:nikah_app/widgets/app_switch.dart';

import 'package:nikah_app/services/live_capture.dart';

import '../helpers/fake_phone.dart';
import '../helpers/test_app.dart';

/// Taps a row in the open bottom sheet, scrolling that sheet to reach it.
Future<void> sheetTap(WidgetTester tester, Finder row) async {
  await tester.scrollUntilVisible(row, 120, scrollable: find.byType(Scrollable).last);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
}

class _FakePicker extends ImagePickerPlatform {
  _FakePicker(this.path);
  final String path;

  @override
  Future<List<XFile>> getMultiImageWithOptions({
    MultiImagePickerOptions options = const MultiImagePickerOptions(),
  }) async =>
      <XFile>[XFile(path)];
}

void main() {
  useFakeImageTransport();

  testWidgets('a wrong code is refused, then a new member completes all steps', (
    WidgetTester tester,
  ) async {
    final Directory dir = await tester.runAsync(
      () => Directory.systemTemp.createTemp('photo'),
    ) as Directory;
    addTearDown(() => dir.deleteSync(recursive: true));
    final String photo = '${dir.path}/p.png';
    await tester.runAsync(() => File(photo).writeAsBytes(<int>[0x89, 0x50]));
    final ImagePickerPlatform realPicker = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = _FakePicker(photo);
    CaptureDevice.instance = FakePhone();
    addTearDown(() => CaptureDevice.instance = const CaptureDevice());
    addTearDown(() => ImagePickerPlatform.instance = realPicker);

    final (AppStore store, _) = await pumpApp(tester);

    await tap(tester, find.byKey(const Key('landing_join')));
    await tap(tester, find.byKey(const Key('signin_phone')));
    await tester.enterText(find.byKey(const Key('phone_input')), '9876543210');
    await tester.pump();
    await tap(tester, find.byKey(const Key('auth_submit')));

    await tester.enterText(find.byKey(const Key('otp_input')), '000000');
    await tester.pump();
    await tap(tester, find.byKey(const Key('auth_submit')));
    expect(find.byKey(const Key('auth_error')), findsOneWidget);
    expect(store.isSignedIn, isFalse);

    await tester.enterText(find.byKey(const Key('otp_input')), DemoAppStore.demoOtp);
    await tester.pump();
    await tap(tester, find.byKey(const Key('auth_submit')));
    expect(store.isSignedIn, isTrue);

    // Quick start: name, email and who they look for, then a look around.
    expect(find.byKey(const Key('quick_continue')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('quick_name')), 'Sara Khan');
    await tester.enterText(find.byKey(const Key('quick_email')), 'not-an-email');
    await tap(tester, find.byKey(const Key('quick_groom')));
    await tap(tester, find.byKey(const Key('quick_continue')));
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('quick_email')), 'sara@example.com');
    await tap(tester, find.byKey(const Key('quick_continue')));
    expect(find.text('Choose the date of birth.'), findsOneWidget);
    expect(store.isExplorer, isFalse);
    await tap(tester, find.byKey(const Key('quick_dob')));
    await tap(tester, find.text('OK'));
    await tap(tester, find.byKey(const Key('quick_continue')));
    expect(store.isExplorer, isTrue);
    expect(store.profile?.email, 'sara@example.com');
    // A congratulations, then a look around before the full profile.
    expect(find.byKey(const Key('registered_title')), findsOneWidget);
    await tap(tester, find.byKey(const Key('registered_later')));
    expect(find.byKey(const Key('explore_progress')), findsOneWidget);
    await tap(tester, find.byKey(const Key('explore_progress')));

    await tap(tester, find.byKey(const Key('start_profile')));
    final Finder next = find.byKey(const Key('onboarding_next'));

    // Part 1, step 1 — the basics: empty fields are refused.
    await tap(tester, next);
    expect(find.text("Let's start with you"), findsOneWidget);
    expect(find.byKey(const Key('onboarding_error')), findsOneWidget);
    expect(find.text('About you · Step 1 of 5'), findsOneWidget);
    // Name and gender come from quick start.
    expect(find.text('Sara Khan'), findsOneWidget);
    expect(tester.widget<ChoicePill>(find.byKey(const Key('gender_Female'))).selected, isTrue);
    // In plain words too, with what it means and that it is fixed once sent.
    expect(find.text('Female · Ladki (bride)'), findsOneWidget);
    expect(find.text('This profile is for a bride (ladki). You will see grooms (ladke).'), findsOneWidget);
    await tap(tester, find.byKey(const Key('who_self')));
    // So does the date of birth. One too recent is refused, and the old one stays.
    final DateTime born = store.profile!.dateOfBirth!;
    expect(find.text(birthDateText(born)), findsOneWidget);
    await tap(tester, find.byKey(const Key('pick_dob')));
    await tap(tester, find.text('${DateTime.now().year - 17}'));
    await tap(tester, find.text('OK'));
    expect(tester.widget<Text>(find.byKey(const Key('onboarding_error'))).data, store.ageRule);
    expect(find.text(birthDateText(born)), findsOneWidget);
    await tap(tester, find.byKey(const Key('pick_dob')));
    await tap(tester, find.text('${born.year + 1}'));
    await tap(tester, find.text('OK'));
    expect(find.byKey(const Key('onboarding_error')), findsNothing);
    await tap(tester, find.byKey(const Key('pick_height')));
    await sheetTap(tester, find.text('5\'4"'));
    await tap(tester, find.byKey(const Key('marital_Never married')));
    expect(find.byKey(const Key('children_No children')), findsNothing, reason: 'only asked after a marriage');
    await tap(tester, find.byKey(const Key('readiness_Ready within 1 year')));
    expect(find.byKey(const Key('phone_verified')), findsOneWidget);
    expect(find.text('Next: Address'), findsOneWidget);
    await tap(tester, next);

    // Step 2 — both addresses.
    expect(find.text('Where is home?'), findsOneWidget);
    await tap(tester, next);
    expect(find.text('Choose your permanent address.'), findsOneWidget);
    await tap(tester, find.byKey(const Key('pick_home')));
    await tap(tester, find.text('Select country'));
    await tap(tester, find.text('India'));
    await tap(tester, find.text('Select state or region'));
    await tap(tester, find.text('Delhi').last);
    await tap(tester, find.text('Select city'));
    await tap(tester, find.text('Rohini'));
    await tap(tester, find.widgetWithText(FilledButton, 'Done'));
    expect(find.text('Rohini, Delhi, India'), findsOneWidget);
    // Living somewhere else now needs that address too.
    await tap(tester, find.byKey(const Key('current_same_as_home')));
    await tap(tester, next);
    expect(find.text('Choose your current address.'), findsOneWidget);
    await tap(tester, find.byKey(const Key('pick_work')));
    await tap(tester, find.text('Select state or region'));
    await tap(tester, find.text('Bihar').last);
    await tap(tester, find.text('Select city'));
    await sheetTap(tester, find.text('Patna'));
    await tap(tester, find.widgetWithText(FilledButton, 'Done'));
    expect(find.text('Patna, Bihar, India'), findsOneWidget);
    await tap(tester, next);

    // Step 3 — deen and family: school of thought, salah and Quran are asked,
    // and none of them is chosen for the member.
    for (final String key in <String>['prayer_always', 'prayer_mostly', 'prayer_growing']) {
      expect(tester.widget<ChoiceTile>(find.byKey(Key(key))).selected, isFalse, reason: key);
    }
    await tap(tester, next);
    expect(find.text('Select your school of thought.'), findsOneWidget);
    await tap(tester, find.byKey(const Key('madhab_Hanafi')));
    await tap(tester, next);
    expect(find.text('Tell us how regularly you pray.'), findsOneWidget);
    await tap(tester, find.byKey(const Key('prayer_mostly')));
    await tap(tester, next);
    expect(find.text('Tell us how comfortable you are reciting the Quran.'), findsOneWidget);
    await tap(tester, find.byKey(const Key('quran_beginner')));
    await tap(tester, find.byKey(const Key('lifestyle_Weekly halaqah')));
    await tap(tester, find.byKey(const Key('brothers_2')));
    expect(find.byKey(const Key('partner_age')), findsNothing, reason: 'the partner comes after all about you');
    await tap(tester, next);

    // Step 4 — studies and work: non-graduates cannot continue.
    await tap(tester, find.byKey(const Key('pick_alma')));
    await tap(tester, find.text('Aligarh Muslim University'));
    await tap(tester, find.byKey(const Key('alma_done')));
    await tap(tester, find.byKey(const Key('pick_qualification')));
    await sheetTap(tester, find.text('Diploma'));
    await tap(tester, next);
    expect(find.byKey(const Key('onboarding_error')), findsOneWidget);
    await tap(tester, find.byKey(const Key('pick_qualification')));
    await sheetTap(tester, find.text('MBA'));
    await tap(tester, find.byKey(const Key('pick_profession')));
    await sheetTap(tester, find.text('HR / Human Resources'));
    await tap(tester, next);

    // Step 5 — about you and photos. Next asks for a photo first.
    await tap(tester, next);
    expect(store.profile!.photos, <String>[photo]);
    // Then for the live photo, which stays out of the profile.
    await tap(tester, next);
    await tap(tester, find.byKey(const Key('live_photo_open')));
    await tap(tester, find.byKey(const Key('live_photo_send')));
    expect(store.profile!.photos, <String>[photo]);
    await tap(tester, next);

    // Part 1 is done: a page of its own says so, and what comes next.
    expect(find.byKey(const Key('part_break')), findsOneWidget);
    expect(find.text('About you: done'), findsOneWidget);
    await tap(tester, next);

    // Part 2, step 6 — your future partner, on its own page. All of it is optional.
    expect(find.text('Who are you hoping to marry?'), findsOneWidget);
    expect(find.byKey(const Key('partner_step_note')), findsOneWidget);
    expect(find.byKey(const Key('pick_height')), findsNothing, reason: 'nothing about yourself here');
    await tap(tester, next);
    expect(find.text('Your future partner: done'), findsOneWidget);
    await tap(tester, next);

    // Part 3, step 7 — verification
    expect(find.byKey(const Key('step_doc_name-proof')), findsOneWidget);
    await tap(tester, next);

    // Step 8 — review, in the three parts.
    expect(find.text('One last look'), findsOneWidget);
    expect(find.text('Needs a look'), findsNothing, reason: 'every step is complete');
    expect(find.text('Profile of'), findsOneWidget, reason: 'checked once more before it is fixed');
    expect(store.profile!.brothers, '2');
    expect(store.profile!.currentState, 'Bihar');
    expect(store.profile!.prayerFrequency, PrayerFrequency.mostly);
    expect(store.profile!.quranComfort, QuranComfort.beginner);
    expect(store.profile!.halalLifestyle, <String>['Weekly halaqah']);
    expect(find.text('Most days, striving better'), findsOneWidget);
    // A step opened from the review leads straight back to it.
    await tap(tester, find.byKey(const Key('edit_step_6')));
    expect(find.byKey(const Key('partner_step_note')), findsOneWidget);
    expect(find.text('Save and back to review'), findsOneWidget);
    await tap(tester, next);
    expect(find.text('One last look'), findsOneWidget);
    await tap(tester, next);
    expect(store.isLoggedIn, isFalse, reason: 'intent and consent are required');
    await tap(tester, find.byKey(const Key('confirm_intent')));
    await tap(tester, find.byKey(const Key('confirm_consent')));
    await tap(tester, next);

    expect(store.isLoggedIn, isTrue);
    expect(find.text('Your profile is live!'), findsOneWidget);
    await tap(tester, find.byKey(const Key('start_bismillah')));
    // The daily numbers, as the server counts them.
    expect(find.text('Free proposals daily'), findsOneWidget);
    expect(find.text('Free profiles to view'), findsOneWidget, reason: 'not daily unless Settings says so');
    expect(find.text('"Not for me" daily'), findsOneWidget);
    expect(find.byIcon(Icons.call_rounded), findsNothing, reason: 'the buttons are explained by the tips');
    await tap(tester, find.byKey(const Key('how_to_got_it')));
    expect(find.byKey(const Key('tab_today')), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tip_next')), findsOneWidget, reason: 'a new member gets the first tips');
    await tester.tap(find.byKey(const Key('tip_skip')));
    await tester.pumpAndSettle();
    await drain(tester);
  });

  testWidgets('a shared profile link opens the profile for an approved member, on top of Today', (
    WidgetTester tester,
  ) async {
    final (AppStore store, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    router.go('/p/zayd-1');
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.matchDetail('zayd-1'));
    expect(store.pendingSharedProfile, isNull);
    expect(store.isBookmarked('zayd-1'), isFalse, reason: 'opened at once, so not saved for later');
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.homeDiscovery);
    await drain(tester);
  });

  testWidgets('a profile shared before approval opens after it, and is saved', (
    WidgetTester tester,
  ) async {
    final String old = jsonEncode(<String, Object>{
      'id': 'zayd-1',
      'at': DateTime.now().subtract(const Duration(days: 2)).millisecondsSinceEpoch,
    });
    final (AppStore store, GoRouter router) =
        await pumpApp(tester, prefs: <String, Object>{...activePrefs, AppStore.kSharedProfile: old});
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.matchDetail('zayd-1'));
    expect(store.isBookmarked('zayd-1'), isTrue);
    await drain(tester);
  });

  testWidgets('a member not yet approved is told the shared profile waits for approval', (
    WidgetTester tester,
  ) async {
    final (AppStore store, GoRouter router) = await pumpApp(
      tester,
      prefs: <String, Object>{
        'bk_stage': 'onboarding',
        'bk_profile': WardProfile.encode(WardProfile(displayName: 'Sara', quickStart: true, dateOfBirth: DateTime(1998))),
      },
    );
    router.go('/p/zayd-1');
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.homeDiscovery);
    expect(find.textContaining('It opens here once your profile is approved'), findsOneWidget);
    expect(store.pendingSharedProfile, 'zayd-1', reason: 'kept until they are approved');
    await drain(tester);
  });

  testWidgets('an interrupted member resumes at their saved step', (
    WidgetTester tester,
  ) async {
    final (AppStore store, GoRouter router) = await pumpApp(
      tester,
      prefs: <String, Object>{
        'bk_stage': 'onboarding',
        'bk_profile': WardProfile.encode(
          WardProfile(onboardingStep: 5, displayName: 'Sara', quickStart: true, dateOfBirth: DateTime(1998)),
        ),
      },
    );
    expect(store.isSignedIn, isTrue);
    router.go(AppRoutes.onboarding);
    await tester.pumpAndSettle();
    expect(find.text('Show who you are'), findsOneWidget);
    await drain(tester);
  });

  testWidgets('home routes are closed to a signed-out visitor', (
    WidgetTester tester,
  ) async {
    final (_, GoRouter router) = await pumpApp(tester);
    router.go(AppRoutes.homeDiscovery);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('landing_join')), findsOneWidget);
    await drain(tester);
  });

  testWidgets('sends a message without fabricating a reply', (
    WidgetTester tester,
  ) async {
    final (AppStore store, GoRouter router) =
        await pumpApp(tester, prefs: activePrefs);

    router.go(AppRoutes.homeChats);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('chat_row_zayd-1')), findsOneWidget);
    await tap(tester, find.byKey(const Key('chat_row_zayd-1')));

    // First, whether their wali comes along.
    expect(find.byKey(const Key('chat_input')), findsNothing);
    await tap(tester, find.byKey(const Key('chat_wali_without')));
    expect(find.byKey(const Key('chat_input')), findsOneWidget);
    final int before = store.messages('zayd-1').length;

    await tap(tester, find.byKey(const Key('chat_input')));
    await tester.enterText(
      find.byKey(const Key('chat_input')),
      'Assalamu alaikum, may Allah bless your family.',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat_send')));
    await tester.pump(const Duration(milliseconds: 200));

    expect(store.messages('zayd-1').length, before + 1);
    expect(store.messages('zayd-1').last.sender, MessageSender.user);

    // No local timer may invent an incoming message or a chaperone note:
    // incoming traffic has to come from a messaging backend.
    await tester.pump(const Duration(seconds: 5));
    expect(store.messages('zayd-1').length, before + 1);
    expect(store.messages('zayd-1').last.sender, MessageSender.user);

    await tester.pumpAndSettle();
    await drain(tester);
  });

  testWidgets('browses the matches deck and shared contacts modes', (
    WidgetTester tester,
  ) async {
    final (_, _) = await pumpApp(tester, prefs: activePrefs);

    await tester.tap(find.byKey(const Key('tab_journey')));
    await tester.pumpAndSettle();

    // Talking list: zayd is seeded as an approved chat match.
    expect(find.textContaining('Every match, step by step toward nikah'), findsOneWidget);
    expect(find.byKey(const Key('match_deck_zayd-1')), findsOneWidget);
    expect(find.text('Message'), findsOneWidget);
    // Unmatch sits in the card's menu, behind a confirmation.
    await tap(tester, find.byKey(const Key('match_more_zayd-1')));
    expect(find.text('Unmatch'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Switch to Shared Contacts — empty for the seeded persona. The mode
    // buttons are at the top, above the Activity card.
    await tester.scrollUntilVisible(find.byKey(const Key('matches_mode_contacts')), -150.0,
        scrollable: find.byType(Scrollable).first);
    await tap(tester, find.byKey(const Key('matches_mode_contacts')));
    expect(find.text('No shared contacts yet'), findsOneWidget);

    await tap(tester, find.byKey(const Key('matches_mode_chats')));
    expect(find.byKey(const Key('match_deck_zayd-1')), findsOneWidget);

    // A dashboard: counts, what needs the member now, and each match's steps.
    expect(find.byKey(const Key('journey_stat_needs_you')), findsOneWidget);
    expect(find.byKey(const Key('journey_needs_you')), findsOneWidget);
    expect(find.text('Zayd sent you a message.'), findsOneWidget);
    expect(find.byKey(const Key('journey_steps_zayd-1')), findsOneWidget);
    expect(find.textContaining('of 5: '), findsOneWidget);
    await tap(tester, find.text('Reply'));
    expect(find.byKey(const Key('journey_needs_you')), findsNothing, reason: 'opened the chat');
    await drain(tester);
  });

  testWidgets('received proposals can be accepted (journey D)', (
    WidgetTester tester,
  ) async {
    final (AppStore store, _) = await pumpApp(tester, prefs: activePrefs);

    await tester.tap(find.byKey(const Key('tab_proposals')));
    await tester.pumpAndSettle();

    // The Received tab used to be permanently empty: the store never
    // populated it, so this UI was unreachable (G-02).
    expect(find.textContaining('Received (2)'), findsOneWidget);
    expect(find.text('5 of 5 left today'), findsOneWidget);
    await tap(tester, find.textContaining('Received (2)'));

    expect(find.byKey(const Key('accept_proposal_farhan-2')), findsOneWidget);
    expect(find.byKey(const Key('decline_proposal_farhan-2')), findsOneWidget);
    expect(store.isApproved('farhan-2'), isFalse);

    await tap(tester, find.byKey(const Key('accept_proposal_farhan-2')));

    expect(store.isApproved('farhan-2'), isTrue);
    expect(store.pendingRequestCount, 1);
    await drain(tester);
  });

  testWidgets('a received proposal opens the full profile, to read before answering', (WidgetTester tester) async {
    final (AppStore store, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    await tester.tap(find.byKey(const Key('tab_proposals')));
    await tester.pumpAndSettle();
    await tap(tester, find.textContaining('Received (2)'));

    await tap(tester, find.byKey(const Key('open_profile_farhan-2')));
    expect(router.state.uri.path, AppRoutes.matchDetail('farhan-2'));
    expect(store.isApproved('farhan-2'), isFalse, reason: 'looking is not answering');
    expect(store.pendingRequestCount, 2);
    expect(find.byKey(const Key('detail_decline'), skipOffstage: false), findsOneWidget);

    // Back to the list, with the proposal still waiting; then in again to accept.
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('accept_proposal_farhan-2')), findsOneWidget);
    await tap(tester, find.byKey(const Key('open_profile_farhan-2')));
    await tap(tester, find.byKey(const Key('detail_accept')));
    expect(store.isApproved('farhan-2'), isTrue);
    await drain(tester);
  });

  testWidgets('received proposals can be declined without matching', (
    WidgetTester tester,
  ) async {
    final (AppStore store, _) = await pumpApp(tester, prefs: activePrefs);

    await tester.tap(find.byKey(const Key('tab_proposals')));
    await tester.pumpAndSettle();
    await tap(tester, find.textContaining('Received (2)'));

    await tap(tester, find.byKey(const Key('decline_proposal_salman-5')));

    expect(store.isApproved('salman-5'), isFalse);
    expect(store.pendingRequestCount, 1);
    await drain(tester);
  });

  testWidgets('Today leads to the whole profile, and the heart asks before sending blind', (
    WidgetTester tester,
  ) async {
    final (AppStore store, GoRouter router) =
        await pumpApp(tester, prefs: activePrefs);
    // The card on screen now.
    String current() {
      final Finder view = find.byWidgetPredicate(
        (Widget w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('card_view_'),
      ).hitTestable();
      return (tester.widget(view.first).key! as ValueKey<String>).value.substring('card_view_'.length);
    }

    // Deck buttons are tapped where they stand: scrolling to them turns the page.
    Future<void> press(String key) async {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    // Moves on to a card with no proposal either way yet.
    Future<String> fresh() async {
      // Let the last "sent" message go first; it sits over the card's buttons.
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      for (int i = 0; i < 8; i++) {
        final String id = current();
        if (!store.hasProposed(id) && store.incomingProposal(id) == null && !store.isApproved(id)) return id;
        await tester.drag(find.byKey(const Key('discovery_deck')), const Offset(0, -600));
        await tester.pumpAndSettle();
      }
      throw StateError('no fresh card in the deck');
    }

    // The big button opens the profile; the proposal waits in a bar at the bottom.
    final String first = await fresh();
    await press('card_view_$first');
    expect(router.state.uri.path, AppRoutes.matchDetail(first));
    final Finder bar = find.byKey(const Key('detail_proposal_bar'));
    expect(bar, findsOneWidget);
    final double screen = tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(tester.getRect(bar).bottom, moreOrLessEquals(screen, epsilon: 1), reason: 'stuck to the bottom');
    expect(find.descendant(of: bar, matching: find.byKey(const Key('detail_intro'))), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1500));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('detail_intro')).hitTestable(), findsOneWidget, reason: 'still there after scrolling');
    await tap(tester, find.byKey(const Key('detail_intro')));
    expect(store.hasProposed(first), isTrue);
    expect(bar, findsNothing, reason: 'sent, so the bar makes way for what comes next');
    await tap(tester, find.byKey(const Key('detail_back')));

    // The heart on a profile not yet opened asks first. "View profile" opens it.
    final String second = await fresh();
    expect(second, isNot(first));
    await press('discovery_intro_$second');
    expect(find.byKey(const Key('look_first_sheet')), findsOneWidget);
    expect(store.hasProposed(second), isFalse);
    await tap(tester, find.byKey(const Key('look_first_view')));
    expect(router.state.uri.path, AppRoutes.matchDetail(second));
    await tap(tester, find.byKey(const Key('detail_back')));

    // Once opened, the heart sends straight away.
    await press('discovery_intro_$second');
    expect(find.byKey(const Key('look_first_sheet')), findsNothing);
    expect(store.hasProposed(second), isTrue);

    // "Send anyway" sends without opening it.
    final String third = await fresh();
    await press('discovery_intro_$third');
    await tap(tester, find.byKey(const Key('look_first_send')));
    expect(store.hasProposed(third), isTrue);
    expect(router.state.uri.path, AppRoutes.homeDiscovery);
    await drain(tester);
  });

  testWidgets('a full profile reads section by section, and the tabs jump between them', (
    WidgetTester tester,
  ) async {
    final (_, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    unawaited(router.push(AppRoutes.matchDetail('imran-3')));
    await tester.pumpAndSettle();

    Finder section(String id) => find.byKey(Key('detail_section_$id'));
    Finder tab(String id) => find.byKey(Key('detail_tab_$id'));
    bool lit(String id) => (tester.widget<Material>(tab(id))).color == AppTheme.brand;
    final List<String> order = <String>['about', 'education', 'religion', 'marriage', 'family', 'interests', 'trust'];
    for (final String id in order) {
      expect(section(id), findsOneWidget, reason: id);
      expect(tab(id), findsOneWidget, reason: id);
    }
    for (int i = 1; i < order.length; i++) {
      expect(tester.getRect(section(order[i - 1])).top, lessThan(tester.getRect(section(order[i])).top), reason: order[i]);
    }
    expect(lit('about'), isTrue);
    // Each detail sits in its own section, once.
    expect(find.descendant(of: section('education'), matching: find.text('MPharm, University of Bath')), findsOneWidget);
    expect(find.descendant(of: section('religion'), matching: find.text('Five times a day')), findsOneWidget);
    expect(find.descendant(of: section('marriage'), matching: find.text('Ready within 1 year')), findsOneWidget);
    // Family details wait for a match.
    expect(find.descendant(of: section('family'), matching: find.byKey(const Key('family_after_match'))), findsOneWidget);
    // Nothing to answer yet, so the next step waits after the reading.
    expect(
      tester.getRect(find.byKey(const Key('detail_incompatible'))).top,
      greaterThan(tester.getRect(section('trust')).top),
    );

    // A tab brings its section up under the tabs, which stay put.
    final double appBarBottom = tester.getRect(find.byType(AppBar)).bottom;
    await tester.tap(tab('religion'));
    await tester.pumpAndSettle();
    final Rect tabs = tester.getRect(find.byKey(const Key('detail_tabs')));
    expect(tabs.top, moreOrLessEquals(appBarBottom, epsilon: 1), reason: 'pinned under the app bar');
    final double tabsBottom = tabs.bottom;
    expect(tester.getRect(section('religion')).top, moreOrLessEquals(tabsBottom, epsilon: 2));
    expect(lit('religion'), isTrue);
    expect(lit('about'), isFalse);

    // Scrolling by hand lights the section being read.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(lit('trust'), isTrue);
    expect(tester.getRect(tab('trust')).right, lessThanOrEqualTo(tester.getRect(find.byKey(const Key('detail_tabs'))).right),
        reason: 'the lit tab is scrolled into view');
    await tester.drag(find.byKey(const Key('detail_tabs')), const Offset(600, 0));
    await tester.pumpAndSettle();
    await tester.tap(tab('about'));
    await tester.pumpAndSettle();
    expect(lit('about'), isTrue);
    expect(tester.getRect(section('about')).top, moreOrLessEquals(tabsBottom, epsilon: 2));
    await drain(tester);
  });

  testWidgets('a matched profile shows the family, and an answer waits above the profile', (
    WidgetTester tester,
  ) async {
    final (_, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    unawaited(router.push(AppRoutes.matchDetail('zayd-1')));
    await tester.pumpAndSettle();
    final Finder family = find.byKey(const Key('detail_section_family'));
    expect(find.descendant(of: family, matching: find.text('1 brother, 1 sister')), findsOneWidget);
    expect(find.byKey(const Key('family_after_match')), findsNothing);

    // Farhan sent a proposal: accepting comes before reading.
    unawaited(router.push(AppRoutes.matchDetail('farhan-2')));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byKey(const Key('detail_accept'))).top,
      lessThan(tester.getRect(find.byKey(const Key('detail_section_about'))).top),
    );
    expect(find.byKey(const Key('detail_proposal_bar')), findsNothing);
    await drain(tester);
  });

  testWidgets('four conversations at most: a fifth needs one ended first, kindly', (
    WidgetTester tester,
  ) async {
    final (AppStore store, GoRouter router) = await pumpApp(tester, prefs: <String, Object>{
      ...activePrefs,
      'bk_approved': 'zayd-1,farhan-2,bilal-4,salman-5',
    });
    expect(store.chatLimit, 4);
    expect(store.chatLimitReached, isTrue);

    // Journey shows the places in use.
    router.go(AppRoutes.homeMatches);
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('chat_room')),
        matching: find.text('All your conversations are in use. End one to start another.')), findsOneWidget);

    // A proposal waits for room.
    router.go(AppRoutes.homeDiscovery);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('discovery_intro_imran-3')));
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const Key('look_first_send')));
    expect(find.byKey(const Key('chat_limit_sheet')), findsOneWidget);
    expect(store.hasProposed('imran-3'), isFalse);
    for (final String id in <String>['zayd-1', 'farhan-2', 'bilal-4', 'salman-5']) {
      expect(find.byKey(Key('room_holder_$id')), findsOneWidget, reason: id);
    }

    // Ending one asks first, then makes room.
    await tap(tester, find.byKey(const Key('end_chat_bilal-4')));
    expect(find.text('End the conversation with Bilal?'), findsOneWidget);
    await tap(tester, find.byKey(const Key('confirm_unmatch')));
    expect(find.byKey(const Key('chat_limit_sheet')), findsNothing);
    expect(store.chatRoomUsed, 3);
    expect(store.chatEnd('bilal-4'), ChatEnd.mine);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('discovery_intro_imran-3')));
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const Key('look_first_send')));
    expect(store.hasProposed('imran-3'), isTrue);

    router.go(AppRoutes.homeMatches);
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('chat_room')), matching: find.text('Talking to 3 of 4')), findsOneWidget);
    await drain(tester);
  });

  testWidgets('blocking from the profile menu removes the profile', (
    WidgetTester tester,
  ) async {
    final (AppStore store, GoRouter router) =
        await pumpApp(tester, prefs: activePrefs);

    unawaited(router.push(AppRoutes.matchDetail('imran-3')));
    await tester.pumpAndSettle();

    await tap(tester, find.byKey(const Key('detail_more')));
    await tap(tester, find.byKey(const Key('detail_block')));
    await tap(tester, find.byKey(const Key('detail_block_confirm')));

    expect(store.isBlocked('imran-3'), isTrue);
    expect(find.byKey(const Key('tab_today')), findsOneWidget);
    await drain(tester);
  });

  testWidgets('tapping a pending document does not approve it', (
    WidgetTester tester,
  ) async {
    final (AppStore store, GoRouter router) =
        await pumpApp(tester, prefs: activePrefs);

    router.go(AppRoutes.verifyProfile);
    await tester.pumpAndSettle();
    await tap(tester, find.text('Education proof'));

    expect(
      store.verificationDocs
          .firstWhere((VerificationDoc d) => d.id == 'education-proof')
          .status,
      VerificationDocStatus.pending,
    );
    await drain(tester);
  });

  testWidgets('the journey: answer, families, istikhara, and a private decision', (WidgetTester tester) async {
    final (AppStore store, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    router.go(AppRoutes.homeMatches);
    await tester.pumpAndSettle();
    unawaited(router.push(AppRoutes.journey('zayd-1')));
    await tester.pumpAndSettle();
    NikahJourney now() => store.journey('zayd-1');

    // Any step opens, and only one is open at a time.
    await tap(tester, find.byKey(const Key('journey_questions')));
    expect(find.byKey(const Key('journey_open_chat')), findsNothing);
    await tap(tester, find.byKey(const Key('journey_answers')));
    Future<void> saveAnswer(String text) async {
      await tester.scrollUntilVisible(find.byKey(const Key('answer_deen1')), -300, scrollable: find.byType(Scrollable).first);
      await tester.enterText(find.byKey(const Key('answer_deen1')), text);
      await tester.pump();
      await tester.scrollUntilVisible(
        find.byKey(const Key('save_answers')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('save_answers')));
      await tester.pumpAndSettle();
    }

    // A number has to go through a contact request, here as in the chat.
    await saveAnswer('Call me on 98765 43210');
    expect(find.textContaining('cannot be written here'), findsOneWidget);
    expect(await store.myAnswers('zayd-1'), isEmpty);
    // The message goes away and leaves the button free again.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await saveAnswer('Five prayers');
    expect((await store.myAnswers('zayd-1'))['deen1'], 'Five prayers');
    expect(router.state.uri.path, AppRoutes.journey('zayd-1'), reason: 'back on the journey');
    expect(find.byKey(const Key('done_questions')), findsOneWidget);

    // The next step opens by itself.
    expect(find.byKey(const Key('journey_meeting')), findsOneWidget);
    await tap(tester, find.byKey(const Key('journey_families_spoke')));
    expect(now().isDone(JourneyStep.families), isTrue);

    await tap(tester, find.byKey(const Key('journey_istikhara_done')));
    expect(now().note.istikhara, isTrue);

    // A yes is asked twice, can be taken back, and is not an end by itself.
    await tap(tester, find.byKey(const Key('journey_yes')));
    expect(now().note.decision, isNull);
    await tester.tap(find.byKey(const Key('confirm_yes')));
    await tester.pumpAndSettle();
    expect(now().note.decision, JourneyDecision.yes);
    expect(find.byKey(const Key('journey_agreed')), findsNothing);
    await tap(tester, find.byKey(const Key('journey_change')));
    expect(now().note.decision, isNull);

    // A no leads kindly to the end of the conversation.
    await tap(tester, find.byKey(const Key('journey_no')));
    await tap(tester, find.byKey(const Key('journey_end')));
    await tester.tap(find.byKey(const Key('confirm_unmatch')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.homeMatches);
    await drain(tester);
  });

  testWidgets('a member who used the free profiles sees the plans prompt', (
    WidgetTester tester,
  ) async {
    final (AppStore store, _) = await pumpApp(tester, prefs: activePrefs);
    expect(find.byKey(const Key('free_profiles_left')), findsOneWidget);
    for (final MatchProfile p in store.discoveredProfiles.toList()) {
      store.markProfileViewed(p.id);
    }
    for (final MatchProfile p in store.discoveredProfiles.toList()) {
      store.markIncompatible(p.id);
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('unlock_more')), findsOneWidget);
    await tap(tester, find.byKey(const Key('see_plans')));
    expect(find.byKey(const Key('paywall_compare')), findsOneWidget);
    await drain(tester);
  });

  testWidgets('the app can be switched to Hindi from the first screen', (
    WidgetTester tester,
  ) async {
    addTearDown(() => AppStrings.current = AppLanguage.english);
    await pumpApp(tester);
    await tap(tester, find.byKey(const Key('landing_language')));
    await tap(tester, find.text('हिन्दी'));
    expect(find.text('खाता बनाएं'), findsOneWidget);
    expect(find.text('Create account'), findsNothing);
    await drain(tester);
  });

  testWidgets('the profile tab links to the new features', (WidgetTester tester) async {
    final (_, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    router.go(AppRoutes.invite);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('invite_code')), findsOneWidget);
    router.go(AppRoutes.familyCircle);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('invite_family')), findsOneWidget);
    await drain(tester);
  });

  testWidgets('refer and earn shows the link, both rewards, and what was earned', (WidgetTester tester) async {
    final (_, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    router.go(AppRoutes.invite);
    await tester.pumpAndSettle();
    expect(find.text('Refer and earn'), findsOneWidget);
    expect(find.byKey(const Key('invite_hero')), findsOneWidget);
    expect(find.textContaining('/ref/DEMO24'), findsOneWidget);
    expect(find.byKey(const Key('reward_you')), findsOneWidget);
    expect(find.byKey(const Key('reward_friend')), findsOneWidget);
    expect(find.text('You can earn up to 10 credits from invites.'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('invite_earned')), 200, scrollable: find.byType(Scrollable).first);
    expect(tester.widget<Text>(find.byKey(const Key('invite_earned'))).data, '2');
    expect(find.byKey(const Key('invite_now')), findsOneWidget);

    await tester.scrollUntilVisible(find.byKey(const Key('invite_copy')), -200, scrollable: find.byType(Scrollable).first);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (MethodCall call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tap(tester, find.byKey(const Key('invite_copy')));
    expect(copied, 'https://nikah-prod.web.app/ref/DEMO24');
    expect(find.text('Link copied.'), findsOneWidget);
    await drain(tester);
  });

  testWidgets('a profile can be shared with the Family Circle', (WidgetTester tester) async {
    final (AppStore store, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    unawaited(router.push(AppRoutes.matchDetail('imran-3')));
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const Key('share_family_circle')));
    expect(store.family.shortlist.single.id, 'imran-3');
    await drain(tester);
  });

  testWidgets('the Safety Centre opens and lists warning signs', (WidgetTester tester) async {
    final (_, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    router.go(AppRoutes.safety);
    await tester.pumpAndSettle();
    expect(find.text('They ask for money'), findsOneWidget);
    await drain(tester);
  });

  testWidgets('a family profile needs the person\'s agreement', (WidgetTester tester) async {
    final (_, GoRouter router) = await pumpApp(
      tester,
      prefs: <String, Object>{
        'bk_stage': 'onboarding',
        'bk_profile': WardProfile.encode(
          WardProfile(
            onboardingStep: 1, displayName: 'Sara', hasGender: true, height: '5\'4"', madhab: 'Hanafi',
            dateOfBirth: DateTime(1998), maritalStatus: 'Never married', marriageReadiness: 'Ready within 1 year',
            quickStart: true,
          ),
        ),
      },
    );
    router.go(AppRoutes.onboarding);
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const Key('who_family')));
    await tap(tester, find.byKey(const Key('onboarding_next')));
    expect(find.byKey(const Key('onboarding_error')), findsOneWidget);
    await tap(tester, find.byKey(const Key('candidate_consent')));
    await tap(tester, find.byKey(const Key('onboarding_next')));
    expect(find.byKey(const Key('onboarding_error')), findsOneWidget, reason: 'their phone is required');
    await tester.enterText(find.byKey(const Key('subject_phone')), '+919876543210');
    await tap(tester, find.byKey(const Key('onboarding_next')));
    expect(find.text('Where is home?'), findsOneWidget, reason: 'on to the address');
    await drain(tester);
  });

  testWidgets('a member can hide when they are online', (WidgetTester tester) async {
    final (AppStore store, GoRouter router) = await pumpApp(tester, prefs: <String, Object>{
      ...activePrefs,
      'bk_profile': WardProfile.encode(WardProfile(displayName: 'Sara', quickStart: true, dateOfBirth: DateTime(1998))),
    });
    router.go(AppRoutes.settings);
    await tester.pumpAndSettle();
    expect(store.profile!.showOnline, isTrue, reason: 'on unless turned off');
    await tap(tester, find.descendant(of: find.byKey(const Key('show_online')), matching: find.byType(Switch)));
    expect(store.profile!.showOnline, isFalse);
    await drain(tester);
  });

  testWidgets('settings and about show the real version', (WidgetTester tester) async {
    final (AppStore _, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    for (final (String route, String text) in <(String, String)>[
      (AppRoutes.settings, 'MyQalb · v${AppConfig.version}'),
      (AppRoutes.about, 'v${AppConfig.version}'),
    ]) {
      router.go(route);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text(text), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text(text), findsOneWidget);
    }
    await drain(tester);
  });

  testWidgets('toggles modesty blur in settings', (WidgetTester tester) async {
    final (AppStore store, GoRouter router) =
        await pumpApp(tester, prefs: activePrefs);

    router.go(AppRoutes.settings);
    await tester.pumpAndSettle();

    expect(store.privacy('blurPhotos'), isTrue);
    await tester.scrollUntilVisible(
      find.text('Modesty blur on photos'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final Finder tile =
        find.widgetWithText(SwitchTile, 'Modesty blur on photos');
    expect(tile, findsOneWidget);

    await tap(
      tester,
      find.descendant(of: tile, matching: find.byType(Switch)),
    );

    expect(store.privacy('blurPhotos'), isFalse);
    await drain(tester);
  });

  testWidgets('opening notifications counts them as seen, and the count drops', (WidgetTester tester) async {
    final (AppStore store, GoRouter router) =
        await pumpApp(tester, prefs: activePrefs);

    final int unread = store.unreadNotificationCount;
    expect(unread, greaterThan(0));

    router.go(AppRoutes.notifications);
    await tester.pumpAndSettle();

    expect(store.unreadNotificationCount, 0);
    expect(store.notifications, isNotEmpty, reason: 'seen ones stay for a day');
    expect(find.text('Mark all read'), findsNothing);
    await drain(tester);
  });

  testWidgets('Activity has no second list of notifications, and leaves them unread', (WidgetTester tester) async {
    final (AppStore store, GoRouter router) =
        await pumpApp(tester, prefs: activePrefs);
    final int unread = store.unreadNotificationCount;
    expect(unread, greaterThan(0));

    router.go(AppRoutes.journeyActivity);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('activity_page')), findsOneWidget);
    for (final String title in store.notifications.map((NotificationItem n) => n.title)) {
      expect(find.text(title), findsNothing, reason: 'the bell on Today is the one place');
    }
    expect(find.textContaining('Timeline'), findsNothing);
    expect(store.unreadNotificationCount, unread, reason: 'still waiting behind the bell');
    await drain(tester);
  });

  testWidgets('a notification opens its page on top, so back returns to the list', (
    WidgetTester tester,
  ) async {
    final (AppStore store, GoRouter router) =
        await pumpApp(tester, prefs: activePrefs);
    // Uploading a document adds "Document under review", which links to Verification.
    (store as DemoAppStore).submitVerificationDoc('name-proof');
    router.go(AppRoutes.notifications);
    await tester.pumpAndSettle();

    await tap(tester, find.text('Document under review').first);
    expect(router.state.uri.path, AppRoutes.verifyProfile);
    expect(find.byType(BackButton), findsOneWidget, reason: 'there is a page to go back to');

    // Android's back gesture returns to the list instead of closing the app.
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.notifications);
    await drain(tester);
  });

  testWidgets('tapping the bell many times opens one page, and one Back returns to Today', (
    WidgetTester tester,
  ) async {
    final (_, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    router.go(AppRoutes.homeDiscovery);
    await tester.pumpAndSettle();
    // Three taps landing before the page has covered the bell, as a quick
    // finger does on a phone.
    final VoidCallback tapBell = tester
        .widget<InkWell>(find.descendant(of: find.byKey(const Key('today_notifications')), matching: find.byType(InkWell)))
        .onTap!;
    tapBell();
    tapBell();
    await tester.pump(const Duration(milliseconds: 50));
    tapBell();
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.notifications);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.homeDiscovery, reason: 'only one copy was opened');
    await drain(tester);
  });

  testWidgets('a notification tapped twice opens its page once', (WidgetTester tester) async {
    final (AppStore store, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    (store as DemoAppStore).submitVerificationDoc('name-proof');
    router.go(AppRoutes.notifications);
    await tester.pumpAndSettle();
    final VoidCallback tapItem = tester
        .widget<InkWell>(find.ancestor(of: find.text('Document under review').first, matching: find.byType(InkWell)).first)
        .onTap!;
    tapItem();
    await tester.pump(const Duration(milliseconds: 50));
    tapItem();
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.verifyProfile);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.notifications, reason: 'one Back, straight to the list');
    await drain(tester);
  });

  testWidgets('a push for the page already open does not open it again', (WidgetTester tester) async {
    final (_, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    router.go(AppRoutes.homeDiscovery);
    await tester.pumpAndSettle();
    AppNav.openLink(router, AppRoutes.notifications);
    await tester.pumpAndSettle();
    AppNav.openLink(router, AppRoutes.notifications);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.notifications);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.homeDiscovery);
    await drain(tester);
  });

  testWidgets('Verification opened on its own goes home on back, never out of the app', (
    WidgetTester tester,
  ) async {
    final (_, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    router.go(AppRoutes.verifyProfile);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('verification_back')), findsOneWidget);

    expect(await tester.binding.handlePopRoute(), isTrue, reason: 'the app must not close');
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.homeDiscovery);

    router.go(AppRoutes.verifyProfile);
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const Key('verification_back')));
    expect(router.state.uri.path, AppRoutes.homeDiscovery);
    await drain(tester);
  });

  testWidgets('back on a tab returns to Today, and Today needs a second back to leave', (
    WidgetTester tester,
  ) async {
    final (_, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    final List<MethodCall> exits = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (MethodCall call) async {
      if (call.method == 'SystemNavigator.pop') exits.add(call);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

    for (final (String tab, String path) in <(String, String)>[
      ('tab_proposals', AppRoutes.homeProposals),
      ('tab_journey', AppRoutes.homeMatches),
      ('tab_community', AppRoutes.qa),
      ('tab_me', AppRoutes.homeProfile),
    ]) {
      await tester.tap(find.byKey(Key(tab)));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, path, reason: tab);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(router.state.uri.path, AppRoutes.homeDiscovery, reason: 'back from $tab goes to Today');
      expect(exits, isEmpty);
    }

    // On Today, the first back only warns; a second one soon after leaves.
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Press back again to exit'), findsOneWidget);
    expect(exits, isEmpty);
    expect(router.state.uri.path, AppRoutes.homeDiscovery);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(exits, hasLength(1));
    await drain(tester);
  });

  testWidgets('a tab opens its main page, not the page left open inside it', (WidgetTester tester) async {
    final (_, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    Future<void> openTab(String tab) async {
      await tester.tap(find.byKey(Key(tab)));
      await tester.pumpAndSettle();
    }

    await openTab('tab_journey');
    await tester.tap(find.byKey(const Key('journey_activity')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.journeyActivity);
    await openTab('tab_me');
    await tester.tap(find.byKey(const Key('tab_journey')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(router.state.uri.path, AppRoutes.homeMatches);
    expect(find.byKey(const Key('activity_page')), findsNothing, reason: 'gone at once, never seen closing');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('journey_activity')).hitTestable(), findsOneWidget);

    // Closing it by hand still plays the usual animation.
    await tester.tap(find.byKey(const Key('journey_activity')));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('activity_page')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('activity_page')), findsNothing);

    // The same in every other tab that opens pages inside it.
    for (final (String tab, String inside, String main) in <(String, String, String)>[
      ('tab_me', AppRoutes.membership, AppRoutes.homeProfile),
      ('tab_me', AppRoutes.wallet, AppRoutes.homeProfile),
      ('tab_community', AppRoutes.qaMine, AppRoutes.qa),
      ('tab_community', '${AppRoutes.qa}/demo-qa-1', AppRoutes.qa),
    ]) {
      router.go(inside);
      await tester.pumpAndSettle();
      expect(router.state.uri.path, inside);
      await openTab('tab_today');
      await openTab(tab);
      expect(router.state.uri.path, main, reason: 'left on $inside');
    }
    await drain(tester);
  });

  testWidgets('a question being written is kept while the member looks at other tabs', (WidgetTester tester) async {
    final (_, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    Future<void> openTab(String tab) async {
      await tester.tap(find.byKey(Key(tab)));
      await tester.pumpAndSettle();
    }

    await openTab('tab_community');
    await tester.tap(find.byKey(const Key('qa_ask')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('qa_ask_text')), 200, scrollable: find.byType(Scrollable).first);
    await tester.enterText(find.byKey(const Key('qa_ask_text')), 'Can the mahr be paid in parts');
    await openTab('tab_journey');
    await openTab('tab_me');
    await openTab('tab_community');
    expect(router.state.uri.path, AppRoutes.qaAsk);
    expect(find.text('Can the mahr be paid in parts'), findsOneWidget);

    // Tapping the open tab, or back, still leaves it; after that the tab opens as usual.
    await openTab('tab_community');
    expect(router.state.uri.path, AppRoutes.qa);
    await openTab('tab_me');
    await openTab('tab_community');
    expect(router.state.uri.path, AppRoutes.qa);
    await drain(tester);
  });

  testWidgets('the pill glides to the tapped tab, see-through on the way', (WidgetTester tester) async {
    await pumpApp(tester, prefs: activePrefs);
    Rect pill() => tester.getRect(find.byKey(const Key('tab_pill')));
    double alpha() => (tester.widget<Container>(find.byKey(const Key('tab_pill'))).decoration! as BoxDecoration).color!.a;
    double centreOf(String tab) => tester.getCenter(find.byKey(Key(tab))).dx;

    expect(pill().center.dx, moreOrLessEquals(centreOf('tab_today'), epsilon: 1));
    await tester.tap(find.byKey(const Key('tab_me')));
    await tester.pumpAndSettle();
    expect(pill().center.dx, moreOrLessEquals(centreOf('tab_me'), epsilon: 1));
    expect(alpha(), moreOrLessEquals(1), reason: 'solid once it lands');

    // Back to the leftmost tab: it travels right to left, not a jump.
    await tester.tap(find.byKey(const Key('tab_today')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    final double midway = pill().center.dx;
    expect(midway, lessThan(centreOf('tab_me') - 20));
    expect(midway, greaterThan(centreOf('tab_today') + 20));
    expect(alpha(), lessThan(0.8), reason: 'see-through while it moves');
    await tester.pumpAndSettle();
    expect(pill().center.dx, moreOrLessEquals(centreOf('tab_today'), epsilon: 1));
    expect(alpha(), moreOrLessEquals(1));
    await drain(tester);
  });

  testWidgets('the tab bar is frosted glass, and no page ends up stuck under it', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, prefs: activePrefs);
    final Finder glass = find.byKey(const Key('tab_bar_glass'));
    // Frosted: a blur behind a light, see-through pane.
    expect(find.descendant(of: glass, matching: find.byType(BackdropFilter)), findsOneWidget);
    final double barTop = tester.getRect(glass).top;
    final double screen = tester.view.physicalSize.height / tester.view.devicePixelRatio;

    // Today: the deck runs under the bar so the next card peeks out, but the
    // current card's buttons stay clear of it.
    expect(tester.getRect(find.byKey(const Key('discovery_deck'))).bottom, greaterThan(barTop));
    final Finder send = find.byWidgetPredicate(
      (Widget w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('discovery_intro_'),
    ).first;
    expect(tester.getRect(send).bottom, lessThanOrEqualTo(barTop));

    // List tabs run behind the bar, but their last item can scroll above it.
    for (final String tab in <String>['tab_proposals', 'tab_journey', 'tab_community', 'tab_me']) {
      await tester.tap(find.byKey(Key(tab)));
      await tester.pumpAndSettle();
      final ListView list = tester.widgetList<ListView>(find.byType(ListView)).firstWhere(
            (ListView l) => l.padding != null && tester.any(find.byWidget(l).hitTestable()),
          );
      final double lastItemBottom = screen - list.padding!.resolve(TextDirection.ltr).bottom;
      expect(lastItemBottom, lessThanOrEqualTo(barTop), reason: tab);
    }
    await drain(tester);
  });

  testWidgets('five tabs, and links to the old Premium and Activity tabs still land', (
    WidgetTester tester,
  ) async {
    final (_, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    for (final String tab in <String>['tab_today', 'tab_proposals', 'tab_journey', 'tab_community', 'tab_me']) {
      expect(find.byKey(Key(tab)), findsOneWidget, reason: tab);
    }
    expect(find.byKey(const Key('tab_activity')), findsNothing);

    // Notifications already sent link to /home/premium.
    router.go(AppRoutes.homePremium);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.membership);
    expect(find.byKey(const Key('membership_hero')), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue, reason: 'back returns to Me, not out of the app');
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.homeProfile);
    expect(find.byKey(const Key('me_membership')), findsOneWidget);

    // Activity lives inside Journey; links to the old tab lead there, and back returns to Journey.
    router.go(AppRoutes.homeActivities);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.journeyActivity);
    expect(find.byKey(const Key('activity_page')), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.homeMatches);
    expect(find.byKey(const Key('journey_activity')), findsOneWidget);
    await drain(tester);
  });

  testWidgets('a free member sees how many visited and when, but not who', (
    WidgetTester tester,
  ) async {
    final (AppStore store, _) = await pumpApp(tester, prefs: activePrefs);
    expect(store.newVisitorCount, greaterThan(0), reason: 'the Journey tab carries a badge');
    await tester.tap(find.byKey(const Key('tab_journey')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('journey_activity_new')), findsOneWidget);
    await tester.tap(find.byKey(const Key('journey_activity')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('visitors_summary')), findsOneWidget);
    expect(find.byKey(const Key('visitor_hidden')), findsWidgets);
    expect(find.byKey(const Key('visitor_farhan-2')), findsNothing);
    expect(find.text('Farhan Siddiqui, 30'), findsNothing);
    expect(find.byKey(const Key('visitors_upgrade')), findsOneWidget);
    expect(store.newVisitorCount, 0, reason: 'opening the list clears the badge');

    // Browsing privately hides your own visitors too.
    await store.setBrowsePrivately(true);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('visitors_private')), findsOneWidget);
    await drain(tester);
  });

  testWidgets('Ask a scholar: read an answer with its references, then ask without a name', (
    WidgetTester tester,
  ) async {
    final (AppStore store, GoRouter router) = await pumpApp(tester, prefs: activePrefs);
    // The last rows of a tab page sit above the floating tab bar only once scrolled to the end.
    Future<void> toEnd() async {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
    }

    // A notification sent before this was a tab opens the same place.
    router.go('/home/matches/qa/demo-qa-1');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('qa_answer')), findsOneWidget);
    router.go(AppRoutes.homeDiscovery);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('tab_community')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('qa_answer')), findsNothing, reason: 'a tab opens on its main page');
    expect(router.state.uri.path, AppRoutes.qa);
    Future<void> show(String key) async {
      await tester.scrollUntilVisible(find.byKey(Key(key)), 250, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    // Who answers, with their own page.
    await tester.tap(find.byKey(const Key('qa_tab_experts')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('qa_expert_demo-mufti')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.expert('demo-mufti'));
    expect(find.byKey(const Key('expert_checked')), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();

    // Narrowing to a madhab shows only its answers.
    for (final String key in <String>['qa_tab_questions', 'qa_filter', 'qa_madhab_shafii', 'qa_filter_apply']) {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const Key('qa_demo-qa-1')), findsNothing);
    expect(find.byKey(const Key('qa_demo-qa-2')), findsOneWidget);
    for (final String key in <String>['qa_filter', 'qa_filter_clear']) {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    // An answer shows its scholar, madhab and references, and can be marked helpful.
    await show('qa_demo-qa-1');
    await tester.tap(find.byKey(const Key('qa_demo-qa-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('qa_answer')), findsOneWidget);
    expect(find.text('References'), findsOneWidget);
    expect(find.text('An-Nisa, 4:4'), findsOneWidget);
    expect(find.textContaining('Hanafi'), findsWidgets);
    await toEnd();
    await tester.tap(find.byKey(const Key('qa_helpful')));
    await tester.pumpAndSettle();
    expect(find.text('Helpful (13)'), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();

    // Asking: a phone number is refused, then it is sent.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('qa_ask')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, AppRoutes.qaAsk);
    for (final String key in <String>['qa_ask_topic_nikah', 'qa_ask_madhab_maliki']) {
      await show(key);
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }
    await show('qa_ask_text');
    await tester.enterText(find.byKey(const Key('qa_ask_text')), 'Call me on 98765 43210 about the mahr please');
    await toEnd();
    await tester.tap(find.byKey(const Key('qa_send')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('qa_ask_problem')), findsOneWidget);
    expect(find.textContaining('phone number'), findsOneWidget);
    await show('qa_ask_text');
    await tester.enterText(find.byKey(const Key('qa_ask_text')), 'Can the mahr be paid in parts after the nikah?');
    await show('qa_ask_private');
    await tester.tap(find.byKey(const Key('qa_ask_private')));
    await toEnd();
    await tester.tap(find.byKey(const Key('qa_send')));
    await tester.pumpAndSettle();

    // It waits in My questions, and the madhab is remembered for next time.
    expect(router.state.uri.path, AppRoutes.qaMine);
    expect(find.byKey(const Key('qa_mine_demo-ask-1')), findsOneWidget);
    expect(find.text('Being checked'), findsOneWidget);
    expect(find.text('Private'), findsOneWidget);
    expect(store.qaMadhab, 'maliki');
    await tester.tap(find.byKey(const Key('qa_mine_demo-ask-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('qa_status')), findsOneWidget);
    expect(find.text('Our team is checking your question'), findsOneWidget);
    await drain(tester);
  });

  testWidgets('applies the wali-verified filter from the filters screen', (
    WidgetTester tester,
  ) async {
    final (AppStore store, GoRouter router) =
        await pumpApp(tester, prefs: activePrefs);

    router.go(AppRoutes.filters);
    await tester.pumpAndSettle();

    expect(store.filters.waliVerifiedOnly, isFalse);

    await tap(
      tester,
      find.descendant(
        of: find.byKey(const Key('wali_verified_switch')),
        matching: find.byType(Switch),
      ),
    );
    await tap(tester, find.byKey(const Key('apply_filters')));

    expect(store.filters.waliVerifiedOnly, isTrue);
    await drain(tester);
  });

}
