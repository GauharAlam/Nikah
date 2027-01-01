/// The page of an agent: someone who arranges marriages and brings people to
/// MyQalb. Never a member's id, full number, chats, or whom they proposed to.
library;

import 'dart:convert';

/// How far someone is. The server never says that they were refused or reported.
enum AgentStep {
  /// They have not said yes yet.
  waiting,
  filling,
  checking,
  live,
  notLive,

  /// They chose not to show their agent anything more.
  private;

  static AgentStep fromWire(Object? v) => values.asNameMap()[v] ?? notLive;
}

/// How much an agent sees of someone they brought. The person decides.
enum AgentShare {
  counts,
  status,
  none;

  static AgentShare fromWire(Object? v) => values.asNameMap()[v] ?? status;
}

DateTime? _time(Object? ms) => ms is num ? DateTime.fromMillisecondsSinceEpoch(ms.toInt()) : null;
int _int(Object? v) => (v as num?)?.toInt() ?? 0;

/// Someone an agent added.
class AgentPerson {
  const AgentPerson({
    required this.id,
    required this.name,
    required this.step,
    this.city = '',
    this.age,
    this.hint = '',
    this.addedAt,
    this.expiresAt,
    this.joinedAt,
    this.points = 0,
    this.showsCounts = false,
  });

  final String id;
  final String name;
  final String city;
  final AgentStep step;

  /// Only while they have not said yes, as the agent wrote it.
  final int? age;

  /// The last digits of the number the agent wrote, to tell two people apart.
  final String hint;
  final DateTime? addedAt;
  final DateTime? expiresAt;
  final DateTime? joinedAt;
  final int points;

  /// They allow how many proposals and matches they have to be seen.
  final bool showsCounts;

  String get firstName => name.split(' ').first;

  /// Whole days left to say yes, at least 1 while it is open.
  int daysLeft(DateTime now) {
    final DateTime? end = expiresAt;
    if (end == null) return 0;
    final int hours = end.difference(now).inHours;
    return hours <= 24 ? 1 : (hours / 24).ceil();
  }

  factory AgentPerson.fromJson(Map<dynamic, dynamic> j) => AgentPerson(
        id: j['id'] as String? ?? '',
        name: j['name'] as String? ?? '',
        city: j['city'] as String? ?? '',
        step: AgentStep.fromWire(j['step']),
        age: (j['age'] as num?)?.toInt(),
        hint: j['hint'] as String? ?? '',
        addedAt: _time(j['addedAt']),
        expiresAt: _time(j['expiresAt']),
        joinedAt: _time(j['joinedAt']),
        points: _int(j['points']),
        showsCounts: j['counts'] == true,
      );
}

/// How many proposals and matches someone has. Numbers only.
class AgentCounts {
  const AgentCounts({required this.sent, required this.received, required this.matches});

  final int sent;
  final int received;
  final int matches;

  static AgentCounts? fromJson(Object? j) =>
      j is Map ? AgentCounts(sent: _int(j['sent']), received: _int(j['received']), matches: _int(j['matches'])) : null;
}

class AgentDesk {
  const AgentDesk({
    required this.name,
    this.city = '',
    this.phone = '',
    this.points = 0,
    this.pointsEach = 50,
    this.liveDays = 7,
    this.waitDays = 14,
    this.waitingMax = 20,
    this.graduatesOnly = true,
    this.refused = 0,
    this.people = const <AgentPerson>[],
  });

  final String name;
  final String city;
  final String phone;
  final int points;

  /// For one profile, once it was live for [liveDays] days and the team checked it.
  final int pointsEach;
  final int liveDays;

  /// What an agent wrote is deleted after this many days without a yes.
  final int waitDays;
  final int waitingMax;
  final bool graduatesOnly;

  /// How many said no. Never who.
  final int refused;

  /// The newest first.
  final List<AgentPerson> people;

  int count(Set<AgentStep> steps) => people.where((AgentPerson p) => steps.contains(p.step)).length;
  int get waiting => count(const <AgentStep>{AgentStep.waiting});
  bool get full => waiting >= waitingMax;

  factory AgentDesk.fromJson(Map<String, dynamic> j) {
    final Map<dynamic, dynamic> me = j['me'] as Map<dynamic, dynamic>? ?? const <dynamic, dynamic>{};
    return AgentDesk(
      name: me['name'] as String? ?? '',
      city: me['city'] as String? ?? '',
      phone: me['phone'] as String? ?? '',
      points: _int(me['points']),
      pointsEach: _int(j['pointsEach']),
      liveDays: _int(j['liveDays']),
      waitDays: _int(j['waitDays']),
      waitingMax: _int(j['waitingMax']),
      graduatesOnly: j['graduatesOnly'] != false,
      refused: _int(j['refused']),
      people: <AgentPerson>[
        for (final dynamic p in j['people'] as List<dynamic>? ?? const <dynamic>[]) AgentPerson.fromJson(p as Map<dynamic, dynamic>),
      ],
    );
  }
}

/// The few details an agent writes about someone. The person fills in the rest.
class NewAgentPerson {
  const NewAgentPerson({
    required this.name,
    required this.groom,
    required this.age,
    required this.city,
    required this.state,
    required this.phone,
    required this.graduate,
    required this.agreed,
  });

  final String name;
  final bool groom;
  final int age;
  final String city;
  final String state;
  final String phone;
  final bool graduate;

  /// The person said the agent may add them.
  final bool agreed;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'gender': groom ? 'male' : 'female',
        'age': age,
        'city': city,
        'state': state,
        'phone': phone,
        'graduate': graduate,
        'agreed': agreed,
      };

  @override
  String toString() => jsonEncode(toJson());
}

/// Shown to someone new whose number an agent wrote: who added them, and what
/// was written. Nothing happens until they answer.
class AgentOffer {
  const AgentOffer({required this.agent, required this.name, this.groom = false, this.city = '', this.state = ''});

  final String agent;
  final String name;
  final bool groom;
  final String city;
  final String state;

  static AgentOffer? fromJson(Object? j) => j is Map
      ? AgentOffer(
          agent: j['agent'] as String? ?? '',
          name: j['name'] as String? ?? '',
          groom: j['gender'] == 'male',
          city: j['city'] as String? ?? '',
          state: j['state'] as String? ?? '',
        )
      : null;
}

/// The agent a member is connected to, and how much they let them see.
class AgentLink {
  const AgentLink({required this.name, required this.share});

  final String name;
  final AgentShare share;

  static AgentLink? fromMap(Object? m) =>
      m is Map ? AgentLink(name: m['name'] as String? ?? '', share: AgentShare.fromWire(m['share'])) : null;
}

/// What came back when the app asked about invitations at a first sign-in.
typedef TakenInvites = ({bool expert, String team, bool agent, AgentOffer? offer});
