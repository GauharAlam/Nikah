/// The desk of a scholar, legal expert or relationship advisor: the questions
/// waiting for them and the answers they gave. Never who asked.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'qa.dart';

/// A question as the person answering it sees it.
class ExpertQuestion {
  const ExpertQuestion({
    required this.id,
    required this.category,
    required this.madhab,
    required this.text,
    required this.status,
    this.public = true,
    this.mine = false,
    this.askedAt,
    this.dueAt,
    this.returnNote = '',
    this.draftBody = '',
    this.draftReferences = const <QaReference>[],
    this.answer,
    this.helpful = 0,
  });

  final String id;
  final String category;
  final String madhab;
  final String text;
  final QaStatus status;

  /// False when only the person who asked may read the answer.
  final bool public;

  /// They took this one, so nobody else can answer it for now.
  final bool mine;
  final DateTime? askedAt;

  /// When it goes back to the others if they have not answered.
  final DateTime? dueAt;

  /// Why the team sent their answer back, and the words they had written.
  final String returnNote;
  final String draftBody;
  final List<QaReference> draftReferences;
  final QaAnswer? answer;
  final int helpful;

  bool get isOpen => status == QaStatus.open;
  bool get isReturned => isOpen && mine && returnNote.isNotEmpty;

  factory ExpertQuestion.fromJson(Map<dynamic, dynamic> j) {
    final Map<dynamic, dynamic> draft = j['draft'] as Map<dynamic, dynamic>? ?? const <dynamic, dynamic>{};
    return ExpertQuestion(
      id: j['id'] as String? ?? '',
      category: j['category'] as String? ?? '',
      madhab: j['madhab'] as String? ?? '',
      text: j['text'] as String? ?? '',
      status: QaStatus.values.asNameMap()[j['status']] ?? QaStatus.open,
      public: j['public'] != false,
      mine: j['assignedTo'] != null,
      askedAt: _time(j['askedAt']),
      dueAt: _time(j['dueAt']),
      returnNote: j['returnNote'] as String? ?? '',
      draftBody: draft['body'] as String? ?? '',
      draftReferences: _references(draft['references']),
      answer: j['answer'] is Map ? QaAnswer.fromJson(j['answer'] as Map<dynamic, dynamic>) : null,
      helpful: (j['helpful'] as num?)?.toInt() ?? 0,
    );
  }
}

class ExpertDesk {
  const ExpertDesk({
    required this.me,
    this.trusted = false,
    this.showsPlaces = false,
    this.open = const <ExpertQuestion>[],
    this.answered = const <ExpertQuestion>[],
  });

  /// Their own page.
  final QaExpert me;

  /// Their answers go out without the team reading them first.
  final bool trusted;

  /// They agreed that members see where they studied and work.
  final bool showsPlaces;

  /// The longest wait first.
  final List<ExpertQuestion> open;

  /// The newest answer first.
  final List<ExpertQuestion> answered;

  List<ExpertQuestion> get returned => open.where((ExpertQuestion q) => q.isReturned).toList();
  List<ExpertQuestion> get writing => open.where((ExpertQuestion q) => q.mine && !q.isReturned).toList();
  List<ExpertQuestion> get fresh => open.where((ExpertQuestion q) => !q.mine).toList();

  ExpertQuestion? question(String id) =>
      <ExpertQuestion>[...open, ...answered].where((ExpertQuestion q) => q.id == id).firstOrNull;

  factory ExpertDesk.fromJson(Map<dynamic, dynamic> j) {
    final Map<dynamic, dynamic> me = j['me'] as Map<dynamic, dynamic>? ?? const <dynamic, dynamic>{};
    List<ExpertQuestion> list(Object? v) => <ExpertQuestion>[
          for (final dynamic q in v as List? ?? const <dynamic>[]) ExpertQuestion.fromJson(q as Map<dynamic, dynamic>),
        ];
    return ExpertDesk(
      me: QaExpert.fromJson(me),
      trusted: me['trusted'] == true,
      showsPlaces: me['showInstitution'] == true,
      open: list(j['open']),
      answered: list(j['answered']),
    );
  }
}

/// The kinds of reference each kind of expert may give, the usual one first.
List<String> referenceTypesOf(ExpertKind kind) => switch (kind) {
      ExpertKind.legal => const <String>['law', 'quran', 'hadith', 'book'],
      ExpertKind.advisor => const <String>['book', 'quran', 'hadith'],
      ExpertKind.scholar => const <String>['quran', 'hadith', 'book', 'fatwa'],
    };

const int answerMin = 40;
const int answerMax = 6000;
const int answerReferencesMax = 10;

/// The references worth sending: empty rows go, the rest are trimmed.
List<QaReference> cleanReferences(List<QaReference> rows) => <QaReference>[
      for (final QaReference r in rows)
        if (r.source.trim().isNotEmpty || r.detail.trim().isNotEmpty)
          QaReference(type: r.type, source: r.source.trim(), detail: r.detail.trim()),
    ];

/// Why an answer cannot be sent yet, or null. The server checks the same. An
/// advisor may leave the references out.
String? answerProblem(String body, List<QaReference> references, ExpertKind kind) {
  final String text = body.trim();
  if (text.length < answerMin) return 'Write at least $answerMin characters.';
  if (text.length > answerMax) return 'Keep the answer under $answerMax characters.';
  final List<QaReference> filled = cleanReferences(references);
  if (filled.isEmpty && kind != ExpertKind.advisor) return 'Add at least one reference.';
  if (filled.length > answerReferencesMax) return 'Use at most $answerReferencesMax references.';
  if (filled.any((QaReference r) => r.source.length < 2)) {
    return 'Each reference needs its source, such as the surah or the book.';
  }
  if (filled.any((QaReference r) => r.detail.isEmpty)) {
    return 'Each reference needs its place, such as the ayah, number or page.';
  }
  return null;
}

/// An answer being written, kept on this phone until it is sent.
class AnswerDraft {
  const AnswerDraft(this.body, this.references);

  final String body;
  final List<QaReference> references;

  static String _key(String uid, String question) => 'bk_expert_draft_${uid}_$question';

  static AnswerDraft? read(SharedPreferences prefs, String uid, String question) {
    final String? raw = prefs.getString(_key(uid, question));
    if (raw == null) return null;
    try {
      final Map<String, dynamic> j = jsonDecode(raw) as Map<String, dynamic>;
      return AnswerDraft(j['body'] as String, _references(j['references']));
    } on Object {
      return null;
    }
  }

  Future<void> save(SharedPreferences prefs, String uid, String question) => prefs.setString(
        _key(uid, question),
        jsonEncode(<String, Object>{
          'body': body,
          'references': <Map<String, String>>[for (final QaReference r in references) r.toJson()],
        }),
      );

  static Future<void> forget(SharedPreferences prefs, String uid, String question) => prefs.remove(_key(uid, question));
}

List<QaReference> _references(Object? v) => <QaReference>[
      for (final dynamic r in v as List? ?? const <dynamic>[]) QaReference.fromJson(r as Map<dynamic, dynamic>),
    ];

DateTime? _time(Object? v) => v is num ? DateTime.fromMillisecondsSinceEpoch(v.toInt()) : null;
