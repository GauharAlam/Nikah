/// Words for a family member's place in a chat, shared by both sides.
library;

import '../data/backend.dart';
import '../l10n/app_strings.dart';

/// "father", "mother"… in the app's language, for the middle of a sentence.
String relationWord(String? relationship) {
  final String? label = familyRelationships[relationship];
  if (label == null || relationship == 'other') return tr('family member');
  return tr(label).toLowerCase();
}

/// The line a chat shows when a family member's access starts or ends.
///
/// [ownFamily] is true when the family member belongs to the reader;
/// otherwise the sentence names [otherName].
String familyNoteText({
  required String? note,
  required String? relationship,
  required bool ownFamily,
  required String otherName,
}) {
  final Map<String, Object> values = <String, Object>{'relation': relationWord(relationship), 'name': otherName};
  final bool on = note == 'wali_on';
  if (ownFamily) {
    return on
        ? trArgs('Your {relation} can now read and write in this chat.', values)
        : trArgs('Your {relation} can no longer read this chat.', values);
  }
  return on
      ? trArgs("{name}'s {relation} can now read and write in this chat.", values)
      : trArgs("{name}'s {relation} can no longer read this chat.", values);
}

/// "Abu (father), Amina (mother)".
String readerList(List<ChatReader> readers) =>
    readers.map((ChatReader r) => '${r.name} (${relationWord(r.relationship)})').join(', ');
