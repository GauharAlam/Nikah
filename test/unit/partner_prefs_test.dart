import 'package:flutter_test/flutter_test.dart';

import 'package:nikah_app/models/partner_prefs.dart';
import 'package:nikah_app/models/ward_profile.dart';
import 'package:nikah_app/widgets/partner_prefs_fields.dart';

void main() {
  test('the ends of the age slider mean any age', () {
    const PartnerPrefs none = PartnerPrefs();
    expect(none.withAges(18, 70), none);
    expect(none.withAges(18, 30).maxAge, 30);
    expect(none.withAges(18, 30).minAge, isNull);
    expect(none.withAges(25, 70).minAge, 25);
    expect(none.withAges(25, 30).withAges(18, 70).isEmpty, isTrue);
  });

  test('strict needs a real caste', () {
    const PartnerPrefs p = PartnerPrefs(caste: 'Syed', casteStrict: true);
    expect(p.copyWith(caste: '').casteStrict, isFalse);
    expect(p.copyWith(caste: 'Beyond Caste').casteStrict, isFalse);
    expect(const PartnerPrefs(caste: 'Beyond Caste').copyWith(casteStrict: true).casteStrict, isFalse);
    expect(const PartnerPrefs(caste: 'Beyond Caste').hasCaste, isFalse);
    expect(const PartnerPrefs(caste: 'Beyond Caste').isEmpty, isTrue);
  });

  test('saving writes every field, so a removed preference is cleared', () {
    final Map<String, dynamic> wire = const PartnerPrefs(caste: 'Syed').toWire();
    expect(wire.keys, containsAll(<String>[
      'partnerMinAge', 'partnerMaxAge', 'partnerMaritalStatuses', 'partnerSects', 'partnerCaste', 'partnerCasteStrict',
      'partnerStates', 'partnerStatesStrict',
    ]));
    expect(wire['partnerMinAge'], isNull);
    expect(wire['partnerSects'], isNull);
  });

  test('preferences survive the draft and local storage', () {
    const PartnerPrefs prefs = PartnerPrefs(
      minAge: 24, maxAge: 31, maritalStatuses: <String>['Never married'], sects: <String>['Sunni', 'Shia'],
      caste: 'Ansari', casteStrict: true, states: <String>['Delhi', 'Bihar'], statesStrict: true,
    );
    const WardProfile p = WardProfile(partnerPrefs: prefs);
    expect(WardProfile.fromDraft(p.toDraft(qualificationGraduate: null)).partnerPrefs, prefs);
    expect(WardProfile.decode(WardProfile.encode(p))!.partnerPrefs, prefs);
    expect(p.partnerCaste, 'Ansari');
    // Profiles stored before preferences existed kept only a caste.
    expect(WardProfile.fromJson(<String, dynamic>{'partnerCaste': 'Syed'}).partnerPrefs.caste, 'Syed');
  });

  test('values outside the allowed range are ignored when read', () {
    final PartnerPrefs p = PartnerPrefs.fromWire(<String, dynamic>{
      'partnerMinAge': 5, 'partnerMaxAge': 99, 'partnerSects': <Object>['Sunni', 3], 'partnerCasteStrict': 'yes',
    });
    expect(p.minAge, isNull);
    expect(p.maxAge, isNull);
    expect(p.sects, <String>['Sunni']);
    expect(p.casteStrict, isFalse);
  });

  test('states: several at once, and "only these" needs at least one', () {
    const PartnerPrefs p = PartnerPrefs(states: <String>['Delhi', 'Bihar'], statesStrict: true);
    expect(p.isEmpty, isFalse);
    expect(p.copyWith(states: <String>[]).statesStrict, isFalse);
    expect(const PartnerPrefs().copyWith(statesStrict: true).statesStrict, isFalse);
    expect(PartnerPrefs.fromWire(<String, dynamic>{'partnerStatesStrict': true}).statesStrict, isFalse);
    expect(p.toWire()['partnerStates'], <String>['Delhi', 'Bihar']);
    expect(const PartnerPrefs().toWire()['partnerStates'], isNull);
    expect(partnerPrefsSummary(const PartnerPrefs(states: <String>['Delhi', 'Bihar'])), 'Delhi, Bihar');
    expect(partnerPrefsSummary(p), 'Delhi, Bihar only');
    expect(partnerPrefsSummary(const PartnerPrefs(states: <String>['Delhi', 'Bihar', 'Goa', 'Kerala'])), 'Delhi, Bihar +2');
  });

  test('the settings row sums the preferences up', () {
    expect(partnerPrefsSummary(const PartnerPrefs()), 'No preferences set');
    expect(
      partnerPrefsSummary(const PartnerPrefs(minAge: 25, sects: <String>['Sunni'], caste: 'Syed', casteStrict: true)),
      '25-70 years · Sunni · Syed only',
    );
  });
}
