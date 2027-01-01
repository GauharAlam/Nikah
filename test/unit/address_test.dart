// The permanent and the current address: how they are saved, and how others see them.
import 'package:flutter_test/flutter_test.dart';

import 'package:nikah_app/models/match_profile.dart';
import 'package:nikah_app/models/ward_profile.dart';
import 'package:nikah_app/services/biodata_pdf.dart';

void main() {
  const WardProfile home = WardProfile(city: 'Patna', homeState: 'Bihar', country: 'India');

  test('the current address is the permanent one until it is turned off', () {
    expect(home.permanentAddress, 'Patna, Bihar, India');
    expect(home.currentAddress, 'Patna, Bihar, India');
    final Map<String, dynamic> draft = home.toDraft(qualificationGraduate: null);
    expect(draft['workCity'], 'Patna');
    expect(draft['currentState'], 'Bihar');
    expect(draft['currentCountry'], 'India');
  });

  test('a different current address is saved and read back', () {
    final WardProfile moved = home.copyWith(
      workSameAsHome: false, workCity: 'Rohini', currentState: 'Delhi', currentCountry: 'India');
    expect(moved.currentAddress, 'Rohini, Delhi, India');
    final Map<String, dynamic> draft = moved.toDraft(qualificationGraduate: null);
    expect(draft['currentState'], 'Delhi');
    final WardProfile back = WardProfile.fromDraft(draft);
    expect(back.currentAddress, 'Rohini, Delhi, India');
    expect(back.workSameAsHome, isFalse);
    expect(WardProfile.decode(WardProfile.encode(moved))!.currentState, 'Delhi');
  });

  test('others see where someone lives now only when it is another city', () {
    MatchProfile card(Map<String, dynamic> extra) =>
        MatchProfile.fromCard(<String, dynamic>{'id': 'x', 'name': 'Sara', 'location': 'Patna, Bihar', ...extra});
    expect(card(<String, dynamic>{'workCity': 'Rohini', 'currentState': 'Delhi'}).currentAddress, 'Rohini, Delhi');
    expect(card(<String, dynamic>{'workCity': 'Patna', 'currentState': 'Bihar'}).currentAddress, '');
    // Profiles made before the current state was asked.
    expect(card(<String, dynamic>{'workCity': 'Noida'}).currentAddress, 'Noida');
    expect(card(<String, dynamic>{}).currentAddress, '');
  });

  test('the biodata prints the current address only when it differs', () {
    List<String> labels(WardProfile p) =>
        BiodataPdf.rows(p, includePhone: false).map(((String, String) r) => r.$1).toList();
    expect(labels(home), contains('Permanent address'));
    expect(labels(home), isNot(contains('Current address')));
    expect(labels(home.copyWith(workSameAsHome: false, workCity: 'Rohini', currentState: 'Delhi')),
        contains('Current address'));
  });
}
