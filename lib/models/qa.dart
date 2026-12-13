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
};

/// What each topic covers, shown while asking.
const Map<String, String> qaCategoryHints = <String, String>{
  'before_nikah': 'Rishta, istikhara, meeting each other',
  'nikah': 'Mahr, wali, witnesses, nikahnama',
  'married_life': 'Rights of husband and wife',
  'family': 'Parents, in-laws, joint family',
  'divorce': 'General rulings only. For your own case, meet a local mufti.',
  'basics': 'Salah, fasting and other basics',
};

const Map<String, String> qaReferenceLabels = <String, String>{
  'quran': 'Quran',
  'hadith': 'Hadith',
  'book': 'Fiqh book',
  'fatwa': 'Fatwa',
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
  });
  final String body;
  final List<QaReference> references;
  final String name;
  final String title;
  final String madhab;
  final DateTime? at;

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

DateTime? _time(Object? v) => v is num ? DateTime.fromMillisecondsSinceEpoch(v.toInt()) : null;
