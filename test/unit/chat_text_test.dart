// What a chat message may hold. The same cases are checked on the server.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nikah_app/services/chat_text.dart';

void main() {
  final Map<String, dynamic> cases =
      jsonDecode(File('test/fixtures/chat_text_cases.json').readAsStringSync()) as Map<String, dynamic>;

  test('only text: no numbers, links, emails or handles', () {
    for (final dynamic t in cases['fine'] as List<dynamic>) {
      expect(chatTextProblem(t as String), isNull, reason: t);
    }
    for (final dynamic t in cases['number'] as List<dynamic>) {
      expect(chatTextProblem(t as String), contains('numbers'), reason: t);
    }
    for (final dynamic t in cases['link'] as List<dynamic>) {
      expect(chatTextProblem(t as String), contains('Links'), reason: t);
    }
  });

  test('a message of emoji alone is shown large', () {
    for (final String t in <String>['😊', '❤️', '🤲🏽', '😊😊😊']) {
      expect(isOnlyEmoji(t), isTrue, reason: t);
    }
    for (final String t in <String>['', 'Salam 😊', '123', '😊😊😊😊']) {
      expect(isOnlyEmoji(t), isFalse, reason: t);
    }
  });
}
