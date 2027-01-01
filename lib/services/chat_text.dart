/// What a chat message may hold: only text. No phone numbers, links, emails or
/// social handles, so nobody is pulled off the app before they are ready.
/// A number is shared with a contact request, where both have a say.
///
/// The server checks the same two patterns, in `functions/src/rules.ts`
/// (`chatTextProblem`) and `firebase/firestore.rules` (`onlyText`). All three
/// are tested with `test/fixtures/chat_text_cases.json`.
library;

const String _digitWord =
    '(zero|one|two|three|four|five|six|seven|eight|nine|ek|do|teen|char|paanch|panch|chhe|che|saat|aath|nau)';

/// Nine digits or more in a row, however they are spaced, or eight said in words.
final RegExp _number = RegExp(
  r'(\p{Nd}[\s.()+_*-]{0,3}){8,}\p{Nd}|(\b' + _digitWord + r'\b[\s,.-]+){7,}' + _digitWord + r'\b',
  caseSensitive: false,
  unicode: true,
);

/// Endings people also type after a missing space ("fine.in sha Allah") count
/// only with a path after them.
final RegExp _link = RegExp(
  r'(https?://|www\.|@[a-z0-9_.]{3,}|\b[a-z0-9-]{2,}\.(com|net|org|io|app|link|ly|gg|xyz|info|online|site|shop|co\.in)\b|\b(wa|t|fb|ig)\.me\b|\b[a-z0-9-]{2,}\.(in|me|co|be|us)/\S)',
  caseSensitive: false,
);

/// Why [text] cannot be sent in a chat, in English for `tr()`, or null.
String? chatTextProblem(String text) {
  if (_number.hasMatch(text)) return 'Phone numbers cannot be sent in the chat. Use a contact request instead.';
  if (_link.hasMatch(text)) return 'Links, emails and social handles cannot be sent in the chat.';
  return null;
}

/// The same for meeting notes and the answers of the journey, or a number kept
/// out of the chat would simply go there.
String? noteTextProblem(String text) => chatTextProblem(text) == null
    ? null
    : 'Phone numbers, links and handles cannot be written here. Use a contact request instead.';

/// A Google Meet link and nothing behind it, because that could carry a number.
/// The server checks the same pattern, and both are tested with
/// `test/fixtures/meeting_note_cases.json`.
final RegExp _meetLink = RegExp(
  r'(?<![\w.@/-])(?:https?://)?meet\.google\.com/([a-z]{3}-[a-z]{4}-[a-z]{3})(?:\?authuser=\d)?(?![\w/?#&=%@-]|\.\w)',
  caseSensitive: false,
);

/// Why a meeting cannot have this note, or null. The app hosts no call, so a
/// video call may bring one Google Meet link. It shows no number.
String? meetingNoteProblem(String text, {required bool video}) {
  if (!video) return noteTextProblem(text);
  return noteTextProblem(text.replaceFirst(_meetLink, ' ')) == null
      ? null
      : 'Only one Google Meet link can be written here. No other links, phone numbers or handles.';
}

/// The Google Meet call in [text], if there is one.
Uri? meetLinkIn(String text) {
  final String? code = _meetLink.firstMatch(text)?.group(1);
  return code == null ? null : Uri.https('meet.google.com', '/${code.toLowerCase()}');
}

// The lint does not read unicode patterns; test/unit/chat_text_test.dart does.
final RegExp _onlyEmoji = RegExp(
  // ignore: valid_regexps
  r'^(\p{Extended_Pictographic}[\u{FE0F}\u{1F3FB}-\u{1F3FF}]*(\u{200D}\p{Extended_Pictographic}\u{FE0F}?)*\s*){1,3}$',
  unicode: true,
);

/// One to three emoji and nothing else: shown large, without a bubble.
bool isOnlyEmoji(String text) => _onlyEmoji.hasMatch(text.trim());
