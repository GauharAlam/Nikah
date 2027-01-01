import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nikah_app/models/marriage_age.dart';
import 'package:nikah_app/models/ward_profile.dart';

void main() {
  test('a bride from 18 and a groom from 21, and the setting only raises it', () {
    expect(minAgeFor(Gender.female), 18);
    expect(minAgeFor(Gender.male), 21);
    expect(minAgeFor(Gender.female, floor: 16), 18);
    expect(minAgeFor(Gender.male, floor: 19), 21);
    expect(minAgeFor(Gender.female, floor: 23), 23);
    expect(minAgeFor(Gender.male, floor: 23), 23);
  });

  test('the server has the same ages', () {
    final String rules = File('functions/src/rules.ts').readAsStringSync();
    expect(rules, contains('BRIDE_MIN_AGE = $brideMinAge;'));
    expect(rules, contains('GROOM_MIN_AGE = $groomMinAge;'));
  });
}
