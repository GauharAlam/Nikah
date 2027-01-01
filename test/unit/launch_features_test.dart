import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nikah_app/l10n/app_strings.dart';
import 'package:nikah_app/models/verification_doc.dart';
import 'package:nikah_app/models/ward_profile.dart';
import 'package:nikah_app/providers/demo_app_store.dart';
import 'package:nikah_app/services/biodata_pdf.dart';
import 'package:nikah_app/services/profile_strength.dart';

const WardProfile member = WardProfile(
  displayName: 'Sara Khan',
  phoneCode: '+91',
  phone: '9876543210',
  city: 'Delhi',
  height: '5\'4"',
  maritalStatus: 'Never married',
  qualification: 'MBA',
  profession: 'Doctor',
  caste: 'Syed',
  sect: 'Sunni',
  almaMaters: <String>['Aligarh Muslim University'],
  aboutMe: 'A short introduction.',
);

/// Every answer the biodata prints is given.
final WardProfile full = member.copyWith(
  dateOfBirth: DateTime(1999, 3, 2),
  children: 'Yes, not living with me',
  marriageReadiness: 'Ready within 6 months',
  homeState: 'Delhi',
  country: 'India',
  workSameAsHome: false,
  workCity: 'Lucknow',
  currentState: 'Uttar Pradesh',
  currentCountry: 'India',
  company: 'City Children\'s Hospital',
  madhab: 'Hanafi',
  brothers: '1',
  sisters: '2',
  interests: <String>[
    'Reading books', 'Trekking', 'Travel', 'Cooking', 'Photography', 'Volunteering', 'Quran study', 'Islamic history',
  ],
  smoking: 'Never',
  fitness: 'Sometimes',
  aboutMe: 'I am a doctor and I work with children. I grew up in a close family, and I try to keep my prayers on '
      'time. At home I like to cook, read and look after my plants. I am looking for a kind, practising person who '
      'respects both families and wants to build a calm home together.',
);

void main() {
  tearDown(() => AppStrings.current = AppLanguage.english);

  group('biodata', () {
    test('leaves out the phone number unless asked', () {
      final List<String> labels =
          BiodataPdf.rows(member, includePhone: false).map(((String, String) r) => r.$1).toList();
      expect(labels, isNot(contains('Contact')));
      expect(
        BiodataPdf.rows(member, includePhone: true).last,
        ('Contact', '+919876543210'),
      );
    });

    test('respects hidden caste and skips empty rows', () {
      final List<String> labels = BiodataPdf.rows(
        member.copyWith(showCaste: false),
        includePhone: false,
      ).map(((String, String) r) => r.$1).toList();
      expect(labels, isNot(contains('Caste')));
      expect(labels, isNot(contains('Children')));
    });

    test('produces a real PDF, even with text the font cannot show', () async {
      final List<int> bytes = await BiodataPdf.build(
        member.copyWith(aboutMe: 'नमस्ते and hello'),
        appName: 'App',
        link: 'https://example.com',
      );
      expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
    });

    test('is set in the bundled font, so accented names print', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final List<int> bytes = await BiodataPdf.build(
        member.copyWith(displayName: 'Zoë Çelik'),
        appName: 'App',
        link: 'https://example.com',
      );
      expect(latin1.decode(bytes), contains('PlusJakartaSans'));
    });

    test('labels and picked options follow the language the font can print', () {
      for (final (String label, _) in BiodataPdf.rows(member.copyWith(children: 'No children'), includePhone: true)) {
        expect(AppStrings.table.containsKey(label), isTrue, reason: label);
      }
      AppStrings.current = AppLanguage.hinglish;
      expect(BiodataPdf.localized('Name'), 'Naam');
      expect(BiodataPdf.localized('No children'), 'Koi bachcha nahi');
      // Devanagari cannot be printed, so Hindi keeps the English label.
      AppStrings.current = AppLanguage.hindi;
      expect(BiodataPdf.localized('Name'), 'Name');
      // A typed value has no translation and is left as typed.
      expect(BiodataPdf.localized('Aligarh Muslim University'), 'Aligarh Muslim University');
    });

    test('every row has a place on the page, and every group a translation', () {
      final Set<String> placed = <String>{
        'Name', 'Interests', 'Contact',
        for (final Map<String, List<String>> column in BiodataPdf.groups) ...column.values.expand((List<String> l) => l),
      };
      for (final (String label, _) in BiodataPdf.rows(full, includePhone: true)) {
        expect(placed, contains(label));
      }
      expect(BiodataPdf.rows(full, includePhone: true), hasLength(placed.length));
      for (final String group in BiodataPdf.groups.expand((Map<String, List<String>> c) => c.keys)) {
        expect(AppStrings.table.containsKey(group), isTrue, reason: group);
      }
    });

    test('a full profile stays on one page, and a very long one goes on to a second', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      Future<int> pages(WardProfile p) async => RegExp(r'/Type\s*/Page\b')
          .allMatches(latin1.decode(
              await BiodataPdf.build(p, appName: 'App', link: 'https://example.com', includePhone: true)))
          .length;
      expect(await pages(const WardProfile(displayName: 'Sara')), 1);
      expect(await pages(full), 1);
      // The longest text the server takes, in one piece and in many lines.
      expect(await pages(full.copyWith(aboutMe: 'I like to read. ' * 93)), 2);
      expect(await pages(full.copyWith(aboutMe: 'I read.\n' * 60)), greaterThan(1));
    });

    test('a name with no letter the font can print still makes a biodata', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      for (final String name in <String>['सारा ख़ान', 'Ġorġ Ĝamil', 'A' * 80]) {
        final List<int> bytes = await BiodataPdf.build(
          member.copyWith(displayName: name),
          appName: 'App',
          link: 'https://example.com',
        );
        expect(ascii.decode(bytes.sublist(0, 4)), '%PDF', reason: name);
      }
    });
  });

  group('profile strength', () {
    test('an empty profile starts at zero with a next step', () {
      final ProfileStrength s = profileStrength(const WardProfile(), VerificationDoc.blank);
      expect(s.percent, 0);
      expect(s.nextTip, 'Add your basic details');
    });

    test('rises as the profile fills, and pending documents count', () {
      final ProfileStrength s = profileStrength(
        member.copyWith(photos: <String>['a']),
        <VerificationDoc>[
          VerificationDoc.blank.first.copyWith(status: VerificationDocStatus.pending),
        ],
      );
      expect(s.percent, 55);
      expect(s.nextTip, 'Upload your education proof');
    });

    test('a complete profile reaches 100', () {
      final ProfileStrength s = profileStrength(
        member.copyWith(
          photos: <String>['a', 'b', 'c'],
          aboutMe: 'x' * 40,
          extraPractices: <String>['Fajr'],
        ),
        VerificationDoc.blank
            .map((VerificationDoc d) => d.copyWith(status: VerificationDocStatus.approved))
            .toList(),
      );
      expect(s.percent, 100);
      expect(s.nextTip, isNull);
    });
  });

  group('language', () {
    test('translates known text and keeps unknown text', () {
      expect(tr('Next'), 'Next');
      AppStrings.current = AppLanguage.hindi;
      expect(tr('Next'), 'आगे');
      expect(tr('No such text'), 'No such text');
      AppStrings.current = AppLanguage.hinglish;
      expect(tr('Next'), 'Aage');
    });

    test('every row has both translations', () {
      for (final MapEntry<String, List<String>> e in AppStrings.table.entries) {
        expect(e.value.length, 2, reason: e.key);
        expect(e.value.every((String t) => t.trim().isNotEmpty), isTrue, reason: e.key);
      }
    });

    test('the choice survives a restart', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final DemoAppStore store = DemoAppStore(prefs);
      addTearDown(store.dispose);
      store.setLanguage(AppLanguage.hindi);
      AppStrings.current = AppLanguage.english;

      final DemoAppStore reopened = DemoAppStore(prefs);
      addTearDown(reopened.dispose);
      expect(reopened.language, AppLanguage.hindi);
    });

    test('translating never changes stored values', () {
      AppStrings.current = AppLanguage.hindi;
      final Map<String, dynamic> draft = member.toDraft(qualificationGraduate: true);
      expect(draft['maritalStatus'], 'Never married');
    });
  });
}
