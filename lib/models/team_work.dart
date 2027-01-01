/// The work of the MyQalb team: what waits for them, and one member as they
/// check them. See `functions/src/team.ts`.
library;

DateTime? _time(Object? ms) => ms is num ? DateTime.fromMillisecondsSinceEpoch(ms.toInt()) : null;
List<String> _words(Object? list) => <String>[for (final Object? i in list as List? ?? const <Object?>[]) '$i'];
List<T> _rows<T>(Object? list, T Function(Map<dynamic, dynamic>) read) =>
    <T>[for (final Object? i in list as List? ?? const <Object?>[]) read(i! as Map<dynamic, dynamic>)];
int _count(Object? n) => (n as num?)?.toInt() ?? 0;

/// "Imran, 33", or only the name while the age is not known.
String nameAndAge(String name, int? age) => <String>[if (name.isEmpty) '?' else name, if (age != null) '$age'].join(', ');

/// A report about a member. Who made it is never sent.
class TeamReport {
  const TeamReport({
    required this.id,
    required this.uid,
    required this.name,
    required this.reason,
    this.age,
    this.city = '',
    this.details = '',
    this.context = 'profile',
    this.live = false,
    this.held = false,
    this.high = false,
    this.reports = 1,
    this.at,
  });

  final String id;

  /// The member it is about.
  final String uid;
  final String name;
  final String reason;
  final int? age;
  final String city;
  final String details;

  /// `profile` or `conversation`: where the reporter was.
  final String context;
  final bool live;

  /// Hidden from members until the team decides.
  final bool held;

  /// Money, or someone already married: looked at before anything else.
  final bool high;

  /// Open reports about them, each from a different member.
  final int reports;
  final DateTime? at;

  factory TeamReport.fromJson(Map<dynamic, dynamic> j) => TeamReport(
        id: j['id'] as String? ?? '',
        uid: j['uid'] as String? ?? '',
        name: j['name'] as String? ?? '',
        reason: j['reason'] as String? ?? '',
        age: (j['age'] as num?)?.toInt(),
        city: j['city'] as String? ?? '',
        details: j['details'] as String? ?? '',
        context: j['context'] as String? ?? 'profile',
        live: j['live'] == true,
        held: j['held'] == true,
        high: j['high'] == true,
        reports: _count(j['reports']),
        at: _time(j['at']),
      );
}

/// Why a member is in the list of profiles.
enum TeamProfileKind {
  /// Sent for the first time.
  fresh,

  /// Changes to a profile that is live.
  edit,

  /// Only a new ID, live photo or other document.
  files;

  static TeamProfileKind of(Object? wire) => switch (wire) { 'edit' => edit, 'files' => files, _ => fresh };
}

/// A profile, or its files, waiting for a check.
class TeamProfileRow {
  const TeamProfileRow({
    required this.uid,
    required this.name,
    this.age,
    this.city = '',
    this.work = '',
    this.kind = TeamProfileKind.fresh,
    this.live = false,
    this.holdReasons = const <String>[],
    this.files = const <String>[],
    this.at,
  });

  final String uid;
  final String name;
  final int? age;
  final String city;
  final String work;
  final TeamProfileKind kind;

  /// Members see it already, while it waits.
  final bool live;

  /// Why the server did not show it by itself.
  final List<String> holdReasons;

  /// The kinds of documents waiting, such as `live-photo`.
  final List<String> files;
  final DateTime? at;

  factory TeamProfileRow.fromJson(Map<dynamic, dynamic> j) => TeamProfileRow(
        uid: j['uid'] as String? ?? '',
        name: j['name'] as String? ?? '',
        age: (j['age'] as num?)?.toInt(),
        city: j['city'] as String? ?? '',
        work: j['work'] as String? ?? '',
        kind: TeamProfileKind.of(j['kind']),
        live: j['live'] == true,
        holdReasons: _words(j['holdReasons']),
        files: _words(j['files']),
        at: _time(j['at']),
      );
}

/// A member waiting for an answer in their chat with the team. Admins only.
class TeamChatRow {
  const TeamChatRow({required this.uid, required this.name, required this.text, this.age, this.at});

  final String uid;
  final String name;
  final String text;
  final int? age;
  final DateTime? at;

  factory TeamChatRow.fromJson(Map<dynamic, dynamic> j) => TeamChatRow(
        uid: j['uid'] as String? ?? '',
        name: j['name'] as String? ?? '',
        text: j['text'] as String? ?? '',
        age: (j['age'] as num?)?.toInt(),
        at: _time(j['at']),
      );
}

/// A community question no expert has seen yet. Who asked is never sent.
class TeamQuestion {
  const TeamQuestion({
    required this.id,
    required this.text,
    required this.category,
    required this.madhab,
    this.public = true,
    this.at,
  });

  final String id;
  final String text;
  final String category;

  /// A school of fiqh, or the desk of the lawyers or advisors.
  final String madhab;
  final bool public;
  final DateTime? at;

  factory TeamQuestion.fromJson(Map<dynamic, dynamic> j) => TeamQuestion(
        id: j['id'] as String? ?? '',
        text: j['text'] as String? ?? '',
        category: j['category'] as String? ?? '',
        madhab: j['madhab'] as String? ?? '',
        public: j['public'] == true,
        at: _time(j['at']),
      );
}

/// A member the team hid, or whom enough reports hid.
class TeamHeld {
  const TeamHeld({required this.uid, required this.name, this.age, this.city = '', this.reports = 0});

  final String uid;
  final String name;
  final int? age;
  final String city;
  final int reports;

  factory TeamHeld.fromJson(Map<dynamic, dynamic> j) => TeamHeld(
        uid: j['uid'] as String? ?? '',
        name: j['name'] as String? ?? '',
        age: (j['age'] as num?)?.toInt(),
        city: j['city'] as String? ?? '',
        reports: _count(j['reports']),
      );
}

/// Everything that waits for the team, oldest first in each list.
class TeamInbox {
  const TeamInbox({
    this.reports = const <TeamReport>[],
    this.profiles = const <TeamProfileRow>[],
    this.chats = const <TeamChatRow>[],
    this.questions = const <TeamQuestion>[],
    this.held = const <TeamHeld>[],
    this.reportsToHide = 0,
  });

  final List<TeamReport> reports;
  final List<TeamProfileRow> profiles;
  final List<TeamChatRow> chats;
  final List<TeamQuestion> questions;

  /// Hidden now. Not work in itself, so it is not counted.
  final List<TeamHeld> held;

  /// Reports from this many different members hide someone without the team.
  /// 0 when not known.
  final int reportsToHide;

  int get waiting => reports.length + profiles.length + chats.length + questions.length;

  /// When the one that waited longest came.
  DateTime? get oldest {
    DateTime? first;
    for (final DateTime? at in <DateTime?>[
      for (final TeamReport r in reports) r.at,
      for (final TeamProfileRow p in profiles) p.at,
      for (final TeamChatRow c in chats) c.at,
      for (final TeamQuestion q in questions) q.at,
    ]) {
      if (at != null && (first == null || at.isBefore(first))) first = at;
    }
    return first;
  }

  TeamReport? report(String id) => reports.where((TeamReport r) => r.id == id).firstOrNull;
  TeamQuestion? question(String id) => questions.where((TeamQuestion q) => q.id == id).firstOrNull;
  TeamChatRow? chat(String uid) => chats.where((TeamChatRow c) => c.uid == uid).firstOrNull;

  factory TeamInbox.fromJson(Map<dynamic, dynamic> j) => TeamInbox(
        reports: _rows(j['reports'], TeamReport.fromJson),
        profiles: _rows(j['profiles'], TeamProfileRow.fromJson),
        chats: _rows(j['chats'], TeamChatRow.fromJson),
        questions: _rows(j['questions'], TeamQuestion.fromJson),
        held: _rows(j['held'], TeamHeld.fromJson),
        reportsToHide: _count(j['reportsToHide']),
      );
}

/// Where and when a live photo was taken, as the phone said.
class TeamCapture {
  const TeamCapture({this.at, this.place = '', this.accuracy = 0, this.mocked = false});

  final DateTime? at;
  final String place;

  /// How sure the phone was of the place, in metres.
  final int accuracy;

  /// The phone reported a made-up location.
  final bool mocked;
}

/// One document of a member. The files themselves open through links.
class TeamDocument {
  const TeamDocument({
    required this.type,
    this.waiting = false,
    this.approved = false,
    this.count = 1,
    this.upload = '',
    this.earlier = 0,
    this.capture,
  });

  final String type;
  final bool waiting;
  final bool approved;

  /// How many files it holds.
  final int count;

  /// The upload a decision is about, so a newer file is never approved unseen.
  final String upload;

  /// Older uploads, which only the website shows.
  final int earlier;
  final TeamCapture? capture;

  factory TeamDocument.fromJson(Map<dynamic, dynamic> j) {
    final Object? c = j['capture'];
    return TeamDocument(
      type: j['type'] as String? ?? '',
      waiting: j['waiting'] == true,
      approved: j['status'] == 'approved',
      count: _count(j['count']),
      upload: j['upload'] as String? ?? '',
      earlier: _count(j['earlier']),
      capture: c is Map
          ? TeamCapture(
              at: _time(c['at']), place: c['place'] as String? ?? '', accuracy: _count(c['accuracy']), mocked: c['mocked'] == true)
          : null,
    );
  }
}

class TeamPhoto {
  const TeamPhoto({required this.path, required this.url});

  final String path;
  final String url;
}

/// One member as the team checks them. Never their email or phone number.
class TeamProfile {
  const TeamProfile({
    required this.uid,
    required this.name,
    this.age,
    this.born,
    this.version,
    this.isEdit = false,
    this.holdReasons = const <String>[],
    this.live = false,
    this.held = false,
    this.facts = const <String, Object?>{},
    this.checks = const <String>[],
    this.photos = const <TeamPhoto>[],
    this.documents = const <TeamDocument>[],
  });

  final String uid;
  final String name;
  final int? age;
  final DateTime? born;

  /// The version waiting for a decision, or null when nothing waits.
  final int? version;
  final bool isEdit;
  final List<String> holdReasons;
  final bool live;
  final bool held;

  /// What they wrote, by the field names of a draft.
  final Map<String, Object?> facts;

  /// What to look at before approving.
  final List<String> checks;
  final List<TeamPhoto> photos;
  final List<TeamDocument> documents;

  bool get waiting => version != null;
  TeamDocument? document(String type) => documents.where((TeamDocument d) => d.type == type).firstOrNull;
  String fact(String key) => facts[key] is String ? (facts[key]! as String).trim() : '';

  factory TeamProfile.fromJson(Map<dynamic, dynamic> j) {
    final Map<dynamic, dynamic>? w = j['waiting'] as Map<dynamic, dynamic>?;
    return TeamProfile(
      uid: j['uid'] as String? ?? '',
      name: j['name'] as String? ?? '',
      age: (j['age'] as num?)?.toInt(),
      born: j['born'] is num ? DateTime.fromMillisecondsSinceEpoch((j['born'] as num).toInt(), isUtc: true) : null,
      version: (w?['version'] as num?)?.toInt(),
      isEdit: w?['kind'] == 'edit',
      holdReasons: _words(w?['holdReasons']),
      live: j['live'] == true,
      held: j['held'] == true,
      facts: Map<String, Object?>.from(j['facts'] as Map? ?? const <String, Object?>{}),
      checks: _words(j['checks']),
      photos: _rows(j['photos'], (Map<dynamic, dynamic> p) => TeamPhoto(path: p['path'] as String? ?? '', url: p['url'] as String? ?? '')),
      documents: _rows(j['documents'], TeamDocument.fromJson),
    );
  }
}

/// A member's chat with the team, as an admin reads it.
class TeamThread {
  const TeamThread({required this.uid, required this.name, this.waiting = false, this.messages = const <TeamMessage>[]});

  final String uid;
  final String name;

  /// Nobody has answered their last message.
  final bool waiting;
  final List<TeamMessage> messages;

  factory TeamThread.fromJson(Map<dynamic, dynamic> j) => TeamThread(
        uid: j['uid'] as String? ?? '',
        name: j['name'] as String? ?? '',
        waiting: j['waiting'] == true,
        messages: _rows(
          j['messages'],
          (Map<dynamic, dynamic> m) => TeamMessage(
            id: m['id'] as String? ?? '',
            fromTeam: m['from'] == 'team',
            text: m['text'] as String? ?? '',
            at: _time(m['at']) ?? DateTime.now(),
          ),
        ),
      );
}

class TeamMessage {
  const TeamMessage({required this.id, required this.fromTeam, required this.text, required this.at});

  final String id;
  final bool fromTeam;
  final String text;
  final DateTime at;
}
