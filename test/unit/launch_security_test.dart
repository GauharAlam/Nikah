// Settings that keep members' data in, checked so nobody turns one off by mistake.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  test('nothing of the app goes into a phone backup or to a new phone', () {
    final String manifest = read('android/app/src/main/AndroidManifest.xml');
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('android:fullBackupContent="false"'));
    expect(manifest, contains('android:dataExtractionRules="@xml/data_extraction_rules"'));
    final String rules = read('android/app/src/main/res/xml/data_extraction_rules.xml');
    for (final String part in <String>['cloud-backup', 'device-transfer']) {
      final String section = rules.split('<$part>')[1].split('</$part>')[0];
      for (final String domain in <String>['root', 'file', 'database', 'sharedpref', 'external']) {
        expect(section, contains('<exclude domain="$domain" path="."/>'), reason: '$part $domain');
      }
      expect(section, isNot(contains('<include')));
    }
  });

  test('the app never talks without encryption, and asks for no exact location', () {
    final String manifest = read('android/app/src/main/AndroidManifest.xml');
    expect(manifest, isNot(contains('usesCleartextTraffic="true"')));
    expect(manifest, isNot(contains('ACCESS_FINE_LOCATION')));
    expect(manifest, isNot(contains('ACCESS_BACKGROUND_LOCATION')));
  });

  test('members, and the team, read a draft or a profile only through the server', () {
    final String rules = read('firebase/firestore.rules');
    final String drafts = rules.split('match /drafts/{uid} {')[1].split('}')[0];
    expect(drafts, contains('allow read: if isUser(uid);'));
    final String profiles = rules.split('match /profiles/{uid} {')[1].split('}')[0];
    expect(profiles, contains('allow read: if false;'));
  });
}
