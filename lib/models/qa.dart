/// Ask a scholar: members ask about deen and marriage, scholars verified by
/// the team answer with references. A question never shows who asked.
library;

/// The four schools of fiqh. Hanafi first: most members in India follow it.
const List<String> qaMadhabs = <String>['hanafi', 'shafii', 'maliki', 'hanbali'];

const Map<String, String> qaMadhabLabels = <String, String>{
  'hanafi': 'Hanafi',
  'shafii': "Shafi'i",
  'maliki': 'Maliki',
  'hanbali': 'Hanbali',
};

/// Where a legal question goes, kept in the same field as the madhab: the
/// legal experts the team added, instead of a scholar.
const String qaLegal = 'legal';

/// What a question to a legal expert can be about.
const List<String> legalCategories = <String>['marriage_law', 'nikahnama', 'maintenance', 'divorce_law'];

/// Where a question for a relationship advisor goes, in the same field.
const String qaAdvisor = 'advisor';

/// What a question to a relationship advisor can be about.
const List<String> advisorCategories = <String>['choosing', 'talking', 'new_marriage', 'conflict'];

/// The three kinds of people who answer, each on a list of their own.
enum ExpertKind {
  scholar(qaCategories),
  legal(legalCategories),
  advisor(advisorCategories);

  const ExpertKind(this.topics);

  /// What a question to them can be about.
  final List<String> topics;

  /// From the `madhab` field, which holds a school of fiqh for a scholar.
  static ExpertKind of(String madhab) => switch (madhab) {
        qaLegal => ExpertKind.legal,
        qaAdvisor => ExpertKind.advisor,
        _ => ExpertKind.scholar,
      };
}

const List<String> qaCategories = <String>[
  'before_nikah',
  'nikah',
  'married_life',
  'family',
  'divorce',
  'basics',
];

const Map<String, String> qaCategoryLabels = <String, String>{
  'before_nikah': 'Before nikah',
  'nikah': 'Nikah',
  'married_life': 'Married life',
  'family': 'Family and in-laws',
  'divorce': 'Talaq, khula and iddat',
  'basics': 'Basics of deen',
  'marriage_law': 'Marriage registration',
  'nikahnama': 'Nikahnama and mahr',
  'maintenance': 'Maintenance',
  'divorce_law': 'Divorce law',
  'choosing': 'Choosing a partner',
  'talking': 'Talking to each other',
  'new_marriage': 'Newly married',
  'conflict': 'Disagreements at home',
};

/// What each topic covers, shown while asking.
const Map<String, String> qaCategoryHints = <String, String>{
  'before_nikah': 'Rishta, istikhara, meeting each other',
  'nikah': 'Mahr, wali, witnesses, nikahnama',
  'married_life': 'Rights of husband and wife',
  'family': 'Parents, in-laws, joint family',
  'divorce': 'General rulings only. For your own case, meet a local mufti.',
  'basics': 'Salah, fasting and other basics',
  'marriage_law': 'Registering a nikah, Special Marriage Act',
  'nikahnama': 'Conditions in the nikahnama, recovering mahr',
  'maintenance': 'Support for a wife or children',
  'divorce_law': 'What the law says about talaq, khula and custody',
  'choosing': 'What to look for, what to ask, saying no kindly',
  'talking': 'Being heard, saying hard things gently',
  'new_marriage': 'The first months together, a new home',
  'conflict': 'Arguments, anger, making peace',
};

const Map<String, String> qaReferenceLabels = <String, String>{
  'quran': 'Quran',
  'hadith': 'Hadith',
  'book': 'Book',
  'fatwa': 'Fatwa',
  'law': 'Law',
};

const int qaTextMin = 20;
const int qaTextMax = 1000;
const int qaPerWeek = 2;

/// Why a question cannot be sent, or null. The server checks the same.
String? qaQuestionProblem(String text) {
  final String t = text.trim();
  if (t.length < qaTextMin) return 'Write at least $qaTextMin characters.';
  if (t.length > qaTextMax) return 'Keep it under $qaTextMax characters.';
  if (RegExp(r'(\+?\d[\d\s-]{8,}\d)').hasMatch(t)) {
    return 'Remove the phone number. Questions are shown without names or numbers.';
  }
  if (RegExp(r'(https?://|www\.|\b[a-z0-9-]+\.(com|in|net|org|me|io|co)\b|[^\s@]+@[^\s@]+\.[a-z]{2,})',
          caseSensitive: false)
      .hasMatch(t)) {
    return 'Remove the link or email. Questions are shown without names or numbers.';
  }
  return null;
}

class QaReference {
  const QaReference({required this.type, required this.source, required this.detail});
  final String type;
  final String source;
  final String detail;

  Map<String, String> toJson() => <String, String>{'type': type, 'source': source, 'detail': detail};

  factory QaReference.fromJson(Map<dynamic, dynamic> j) => QaReference(
        type: j['type'] as String? ?? '',
        source: j['source'] as String? ?? '',
        detail: j['detail'] as String? ?? '',
      );
}

/// A scholar's answer. Members see the scholar's title, name and madhab only.
class QaAnswer {
  const QaAnswer({
    required this.body,
    required this.references,
    this.name = '',
    this.title = '',
    this.madhab = '',
    this.at,
    this.expert = '',
  });
  final String body;
  final List<QaReference> references;
  final String name;
  final String title;
  final String madhab;
  final DateTime? at;

  /// The page of the person who wrote it. Empty from an older server.
  final String expert;

  ExpertKind get kind => ExpertKind.of(madhab);

  String get scholar => <String>[title, name].where((String s) => s.isNotEmpty).join(' ');

  factory QaAnswer.fromJson(Map<dynamic, dynamic> j) => QaAnswer(
        body: j['body'] as String? ?? '',
        references: <QaReference>[
          for (final dynamic r in j['references'] as List? ?? const <dynamic>[])
            QaReference.fromJson(r as Map<dynamic, dynamic>),
        ],
        name: j['name'] as String? ?? '',
        title: j['title'] as String? ?? '',
        madhab: j['madhab'] as String? ?? '',
        at: _time(j['at']),
        expert: j['expert'] as String? ?? '',
      );
}

enum QaStatus { review, open, answered, published, declined, removed }

class QaItem {
  const QaItem({
    required this.id,
    required this.category,
    required this.madhab,
    required this.text,
    required this.status,
    this.public = true,
    this.askedAt,
    this.publishedAt,
    this.answer,
    this.helpful = 0,
    this.helpfulByMe = false,
    this.mine = false,
    this.declineReason,
  });

  final String id;
  final String category;
  final String madhab;
  final String text;
  final QaStatus status;
  final bool public;
  final DateTime? askedAt;
  final DateTime? publishedAt;
  final QaAnswer? answer;
  final int helpful;
  final bool helpfulByMe;

  /// The member asked this one.
  final bool mine;
  final String? declineReason;

  ExpertKind get kind => ExpertKind.of(madhab);

  bool get isAnswered => status == QaStatus.published && answer != null;

  QaItem copyWith({int? helpful, bool? helpfulByMe}) => QaItem(
        id: id,
        category: category,
        madhab: madhab,
        text: text,
        status: status,
        public: public,
        askedAt: askedAt,
        publishedAt: publishedAt,
        answer: answer,
        helpful: helpful ?? this.helpful,
        helpfulByMe: helpfulByMe ?? this.helpfulByMe,
        mine: mine,
        declineReason: declineReason,
      );

  factory QaItem.fromJson(Map<dynamic, dynamic> j) => QaItem(
        id: j['id'] as String? ?? '',
        category: j['category'] as String? ?? '',
        madhab: j['madhab'] as String? ?? '',
        text: j['text'] as String? ?? '',
        status: QaStatus.values.asNameMap()[j['status']] ?? QaStatus.review,
        public: j['public'] != false,
        askedAt: _time(j['askedAt']),
        publishedAt: _time(j['publishedAt']),
        answer: j['answer'] is Map ? QaAnswer.fromJson(j['answer'] as Map<dynamic, dynamic>) : null,
        helpful: (j['helpful'] as num?)?.toInt() ?? 0,
        helpfulByMe: j['helpfulByMe'] == true,
        mine: j['mine'] == true,
        declineReason: j['declineReason'] as String?,
      );
}

/// One thing an expert studied.
class ExpertStudy {
  const ExpertStudy({required this.course, required this.place, this.year});

  /// What they studied, in the words our team wrote: "Ifta (Mufti course)".
  final String course;
  final String place;

  /// The year they finished, if known.
  final int? year;

  factory ExpertStudy.fromJson(Map<dynamic, dynamic> j) => ExpertStudy(
        course: j['course'] as String? ?? '',
        place: j['place'] as String? ?? '',
        year: (j['year'] as num?)?.toInt(),
      );
}

/// One place an expert works or worked.
class ExpertWork {
  const ExpertWork({required this.role, required this.place, this.from, this.to});

  final String role;
  final String place;

  /// The years, if known. No [to] means they are still there.
  final int? from;
  final int? to;

  factory ExpertWork.fromJson(Map<dynamic, dynamic> j) => ExpertWork(
        role: j['role'] as String? ?? '',
        place: j['place'] as String? ?? '',
        from: (j['from'] as num?)?.toInt(),
        to: (j['to'] as num?)?.toInt(),
      );
}

/// A scholar, legal expert or relationship advisor the team verified. A list holds the first fields;
/// their own page also says who they are and what they answered.
class QaExpert {
  const QaExpert({
    required this.id,
    required this.name,
    required this.title,
    required this.madhab,
    this.languages = const <String>[],
    this.answered,
    this.city = '',
    this.about = '',
    this.since,
    this.studies = const <ExpertStudy>[],
    this.work = const <ExpertWork>[],
    this.institution = '',
    this.enrolment = '',
    this.barCouncil = '',
    this.answers = const <QaItem>[],
  });

  final String id;
  final String name;
  final String title;

  /// Their school of fiqh, [qaLegal] or [qaAdvisor].
  final String madhab;
  final List<String> languages;

  /// How many questions they answered. Null for a legal expert: advocates may
  /// not be ranked or promoted.
  final int? answered;
  final String city;
  final String about;
  final DateTime? since;

  /// What and where they studied, the highest first. Empty unless they agreed
  /// to show it.
  final List<ExpertStudy> studies;

  /// Where they work or worked, the newest first. Empty unless they agreed to
  /// show it, and always for an advocate.
  final List<ExpertWork> work;

  /// Only the places, from a server that does not send [studies] yet.
  final String institution;

  /// A legal expert's bar council number, and which council.
  final String enrolment;
  final String barCouncil;

  /// Their latest public answers.
  final List<QaItem> answers;

  ExpertKind get kind => ExpertKind.of(madhab);
  String get fullName => <String>[title, name].where((String s) => s.isNotEmpty).join(' ');

  factory QaExpert.fromJson(Map<dynamic, dynamic> j) => QaExpert(
        id: j['id'] as String? ?? '',
        name: j['name'] as String? ?? '',
        title: j['title'] as String? ?? '',
        madhab: j['madhab'] as String? ?? '',
        languages: (j['languages'] as List?)?.whereType<String>().toList() ?? const <String>[],
        answered: (j['answered'] as num?)?.toInt(),
        city: j['city'] as String? ?? '',
        about: j['about'] as String? ?? '',
        since: _time(j['since']),
        studies: <ExpertStudy>[
          for (final dynamic s in j['studies'] as List? ?? const <dynamic>[]) ExpertStudy.fromJson(s as Map<dynamic, dynamic>),
        ],
        work: <ExpertWork>[
          for (final dynamic w in j['work'] as List? ?? const <dynamic>[]) ExpertWork.fromJson(w as Map<dynamic, dynamic>),
        ],
        institution: j['institution'] as String? ?? '',
        enrolment: j['enrolment'] as String? ?? '',
        barCouncil: j['barCouncil'] as String? ?? '',
        answers: <QaItem>[
          for (final dynamic i in j['answers'] as List? ?? const <dynamic>[]) QaItem.fromJson(i as Map<dynamic, dynamic>),
        ],
      );
}

DateTime? _time(Object? v) => v is num ? DateTime.fromMillisecondsSinceEpoch(v.toInt()) : null;
