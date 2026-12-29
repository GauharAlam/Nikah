import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nikah_app/app_router.dart';
import 'package:nikah_app/data/option_lists.dart';
import 'package:nikah_app/providers/app_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_backend.dart';

void main() {
  group('deep links', () {
    test('known screens pass', () {
      expect(safeDeepLink('/home/discovery'), '/home/discovery');
      expect(safeDeepLink('/chat/abc_123'), '/chat/abc_123');
      expect(safeDeepLink('/match/u1'), '/match/u1');
      expect(safeDeepLink('/journey/u1'), '/journey/u1', reason: 'both said yes');
      expect(safeDeepLink('/home/matches/qa/Q1abc'), '/home/matches/qa/Q1abc', reason: 'an answered question');
      expect(safeDeepLink('/home/matches/qa/mine'), '/home/matches/qa/mine');
      for (final String link in <String>[
        '/team', '/team/profile/u1', '/team/chat/u1', '/team/question/Q1', '/team/report/u1.0123456789abcdef',
      ]) {
        expect(safeDeepLink(link), link, reason: 'work for the team');
      }
    });

    test('everything else is ignored', () {
      for (final Object? link in <Object?>[
        null, 42, '', '/', '/admin/review', '/photo/x?url=https://evil.example', 'https://evil.example',
        '/chat/../admin', '/chat/a/b', '/settings/delete', '//evil.example', '/home/matches/qa/a/b',
        '/home/matches/qa/../../admin', '/team/settings', '/team/files/u1', '/team/profile/a/b',
        // The database id of a report names who made it, and never travels.
        '/team/report/reporter_u1', '/team/report/u1.xyz',
      ]) {
        expect(safeDeepLink(link), isNull, reason: '$link');
      }
    });
  });

  test('production copy makes no false supervision claims', () {
    const List<String> screens = <String>[
      'lib/screens/about_screen.dart',
      'lib/screens/photo_viewer_screen.dart',
      'lib/screens/settings_screen.dart',
    ];
    for (final String path in screens) {
      final String text = File(path).readAsStringSync().toLowerCase();
      for (final String phrase in <String>[
        'visible to both guardians', 'audit log', 'scholar-supervised', 'modesty-checked', 'within 24 hours',
      ]) {
        expect(text, isNot(contains(phrase)), reason: '$path: $phrase');
      }
    }
  });

  test('every report reason matches the server list', () {
    final String rules = File('functions/src/rules.ts').readAsStringSync();
    for (final String reason in OptionLists.reportReasons) {
      expect(rules, contains("'$reason'"));
    }
  });

  group('reports', () {
    late FakeBackend backend;
    late RemoteAppStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      backend = FakeBackend();
      store = RemoteAppStore(await SharedPreferences.getInstance(), backend);
      addTearDown(store.dispose);
    });

    test('carry their context to the server', () async {
      await store.reportProfile('a', 'Fake profile', details: 'x', context: 'conversation');
      expect(backend.calls, contains('report:a:Fake profile:conversation'));
    });
  });
}
