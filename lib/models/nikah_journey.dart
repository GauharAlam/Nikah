/// The five steps after a match.
enum JourneyStep { talking, questions, families, istikhara, decision }

extension JourneyStepX on JourneyStep {
  String get title => switch (this) {
        JourneyStep.talking => 'Getting to know each other',
        JourneyStep.questions => 'Important Questions',
        JourneyStep.families => 'Families talk',
        JourneyStep.istikhara => 'Istikhara',
        JourneyStep.decision => 'Decision',
      };

  /// What to do in this step, in one line.
  String get next => switch (this) {
        JourneyStep.talking => 'Say salam, and get to know each other in the chat.',
        JourneyStep.questions => 'Answer the questions that matter before a nikah.',
        JourneyStep.families => 'Let your families meet or talk.',
        JourneyStep.istikhara => 'Take the time you need. Ask a scholar you trust if unsure.',
        JourneyStep.decision => 'Decide with your family. Your answer stays private.',
      };
}

enum JourneyDecision { yes, no }

/// What a member keeps to themselves about one match. The other person never sees it.
class JourneyNote {
  const JourneyNote({this.istikhara = false, this.decision});

  final bool istikhara;
  final JourneyDecision? decision;
}

/// How far one match has come, as this member may see it.
class NikahJourney {
  const NikahJourney({
    this.talked = false,
    this.answered = false,
    this.theyAnswered = false,
    this.meetingAt,
    this.familiesSpoke = false,
    this.note = const JourneyNote(),
    this.agreed = false,
  });

  /// Both have written to each other.
  final bool talked;

  /// This member, and the other one, answered the Important Questions.
  final bool answered;
  final bool theyAnswered;

  /// The first meeting time both agreed to, if any.
  final DateTime? meetingAt;

  /// This member says the families have already spoken.
  final bool familiesSpoke;
  final JourneyNote note;

  /// Both said yes.
  final bool agreed;

  /// An agreed meeting that is still ahead.
  bool get meetingAhead => meetingAt?.isAfter(DateTime.now()) ?? false;

  bool isDone(JourneyStep step) =>
      agreed ||
      switch (step) {
        JourneyStep.talking => talked,
        JourneyStep.questions => answered,
        JourneyStep.families => familiesSpoke || (meetingAt != null && !meetingAhead),
        JourneyStep.istikhara => note.istikhara,
        // A yes or a no is only an answer until both have said yes.
        JourneyStep.decision => false,
      };

  /// The first step not done yet.
  JourneyStep get current =>
      JourneyStep.values.firstWhere((JourneyStep s) => !isDone(s), orElse: () => JourneyStep.decision);
}

class JourneyQuestion {
  const JourneyQuestion(this.id, this.topic, this.text);
  final String id;
  final String topic;
  final String text;
}

/// Prompts for discussion, not rulings. Have a scholar review the wording.
const List<JourneyQuestion> journeyQuestions = <JourneyQuestion>[
  JourneyQuestion('deen1', 'Deen', 'How do you practise day to day, and what are you working on?'),
  JourneyQuestion('deen2', 'Deen', 'What do you hope our home will look like in terms of faith?'),
  JourneyQuestion('char1', 'Character', 'How do you usually handle anger or disagreement?'),
  JourneyQuestion('money1', 'Money', 'Do you have any debts or regular financial commitments?'),
  JourneyQuestion('money2', 'Money', 'How should we decide on spending and saving?'),
  JourneyQuestion('mahr1', 'Mahr and nikah', 'What are your expectations for the mahr?'),
  JourneyQuestion('mahr2', 'Mahr and nikah', 'What kind of nikah and walimah do you want, and at what cost?'),
  JourneyQuestion('kids1', 'Children', 'Do you want children, and when? Do you have any now?'),
  JourneyQuestion('fam1', 'Family', 'Where do you expect to live, and with whom?'),
  JourneyQuestion('fam2', 'Family', 'What will your responsibilities to your parents be?'),
  JourneyQuestion('work1', 'Work', 'What are your plans for work or study after marriage?'),
  JourneyQuestion('health1', 'Health', 'Is there anything about your health your spouse should know?'),
];
