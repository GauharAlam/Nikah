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

  test('meeting notes and journey answers follow the same rule, in their own words', () {
    for (final dynamic t in cases['fine'] as List<dynamic>) {
      expect(noteTextProblem(t as String), isNull, reason: t);
    }
    for (final dynamic t in <dynamic>[...cases['number'] as List<dynamic>, ...cases['link'] as List<dynamic>]) {
      expect(noteTextProblem(t as String), contains('cannot be written here'), reason: t);
    }
  });

  test('a video call may bring one Google Meet link, and nothing else', () {
    final Map<String, dynamic> notes =
        jsonDecode(File('test/fixtures/meeting_note_cases.json').readAsStringSync()) as Map<String, dynamic>;
    for (final dynamic t in notes['fine'] as List<dynamic>) {
      expect(meetingNoteProblem(t as String, video: true), isNull, reason: t);
      if (t.contains('google')) {
        expect(meetLinkIn(t), Uri.parse('https://meet.google.com/abc-defg-hij'), reason: t);
        expect(meetingNoteProblem(t, video: false), contains('cannot be written here'), reason: t);
      } else {
        expect(meetLinkIn(t), isNull, reason: t);
      }
    }
    for (final dynamic t in notes['refused'] as List<dynamic>) {
      expect(meetingNoteProblem(t as String, video: true), contains('Only one Google Meet link'), reason: t);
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
