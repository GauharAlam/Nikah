import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';

/// The four results of the personality quiz. The server scores the answers
/// (`scorePersonality` in `functions/src/rules.ts`); the app only shows them.
enum PersonalityType {
  organiser('Warm Organiser', 'Sociable and steady. You bring people together and like a plan that holds.', Icons.groups_2_outlined),
  spirited('Lively Spirit', 'Sociable and spontaneous. You bring energy, warmth and a sense of adventure.', Icons.wb_sunny_outlined),
  planner('Calm Planner', 'Thoughtful and steady. You think things through and keep life calm and in order.', Icons.event_note_outlined),
  dreamer('Gentle Dreamer', 'Thoughtful and free-spirited. You are reflective, kind and open to new paths.', Icons.nights_stay_outlined);

  const PersonalityType(this.title, this.description, this.icon);

  final String title;
  final String description;
  final IconData icon;

  String get label => tr(title);
  String get blurb => tr(description);

  static PersonalityType? fromWire(Object? v) => PersonalityType.values.asNameMap()[v];
}

/// A quiz result: the type and the two scale scores it came from, each from
/// -8 to 8. `e` is outgoing (+) or reflective (-); `p` is planner (+) or
/// free-spirited (-).
class Personality {
  const Personality({required this.type, required this.e, required this.p});

  final PersonalityType type;
  final int e;
  final int p;

  static Personality? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final PersonalityType? type = PersonalityType.fromWire(raw['type']);
    if (type == null) return null;
    return Personality(type: type, e: (raw['e'] as num?)?.toInt() ?? 0, p: (raw['p'] as num?)?.toInt() ?? 0);
  }

  /// Scores answers the way the server does. Used only without a server.
  static Personality score(List<int> answers) {
    const List<int> points = <int>[2, 1, -1, -2];
    int e = 0;
    int p = 0;
    for (int i = 0; i < answers.length && i < personalityQuestions.length; i++) {
      final int value = points[answers[i].clamp(0, 3)];
      if (i.isEven) {
        e += value;
      } else {
        p += value;
      }
    }
    final PersonalityType type = e >= 0
        ? (p >= 0 ? PersonalityType.organiser : PersonalityType.spirited)
        : (p >= 0 ? PersonalityType.planner : PersonalityType.dreamer);
    return Personality(type: type, e: e, p: p);
  }

  Map<String, dynamic> toMap() => <String, dynamic>{'type': type.name, 'e': e, 'p': p};

  /// How well two temperaments sit together, from 50 to 99. A shared way of
  /// planning life counts for more than a shared energy, since a quieter and a
  /// livelier person often balance each other.
  int fitWith(Personality other) {
    final double apart = 0.6 * (p - other.p).abs() / 16 + 0.4 * (e - other.e).abs() / 16;
    return (50 + 49 * (1 - apart)).round().clamp(50, 99);
  }

  @override
  bool operator ==(Object other) => other is Personality && other.type == type && other.e == e && other.p == p;

  @override
  int get hashCode => Object.hash(type, e, p);
}

/// One quiz question. Its four answers score +2, +1, -1 and -2, in this order,
/// on the scale given for it in `PERSONALITY_SCALES` on the server.
class PersonalityQuestion {
  const PersonalityQuestion(this.text, this.answers, this.icon);

  final String text;
  final List<String> answers;
  final IconData icon;
}

/// The eight questions, in the server's order: energy, planning, energy, …
const List<PersonalityQuestion> personalityQuestions = <PersonalityQuestion>[
  PersonalityQuestion(
    'A free Friday after Jumu\'ah. You would rather…',
    <String>[
      'Host family and friends for lunch',
      'Visit one close friend',
      'Rest or read at home',
      'Take a quiet walk on your own',
    ],
    Icons.wb_twilight_outlined,
  ),
  PersonalityQuestion(
    'Planning a trip, you…',
    <String>[
      'Plan every day ahead',
      'Make a rough plan',
      'Book the tickets and decide the rest there',
      'Just go',
    ],
    Icons.luggage_outlined,
  ),
  PersonalityQuestion(
    'At a family wedding, you are usually…',
    <String>[
      'Meeting everyone',
      'With your own group',
      'Helping quietly behind the scenes',
      'Glad to head home early',
    ],
    Icons.celebration_outlined,
  ),
  PersonalityQuestion(
    'With money, you…',
    <String>[
      'Keep a strict budget and save first',
      'Save most and spend some',
      'Spend when it feels right',
      'Rarely think about it',
    ],
    Icons.account_balance_wallet_outlined,
  ),
  PersonalityQuestion(
    'After a long day, you recharge by…',
    <String>[
      'Being with people',
      'Calling family',
      'Some quiet time',
      'Being alone with a book or dhikr',
    ],
    Icons.battery_charging_full_rounded,
  ),
  PersonalityQuestion(
    'A big decision. You…',
    <String>[
      'List the options, pray istikhara and go step by step',
      'Think it over for a few days',
      'Pray istikhara and follow your heart',
      'Decide quickly and adjust later',
    ],
    Icons.alt_route_rounded,
  ),
  PersonalityQuestion(
    'In a group discussion, you…',
    <String>[
      'Lead the talk',
      'Share your view often',
      'Mostly listen',
      'Speak only when asked',
    ],
    Icons.forum_outlined,
  ),
  PersonalityQuestion(
    'Your ideal weekends…',
    <String>[
      'The same good routine every week',
      'Mostly a routine',
      'Something new each week',
      'No routine at all',
    ],
    Icons.weekend_outlined,
  ),
];
