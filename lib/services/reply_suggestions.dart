import '../l10n/app_strings.dart';
import '../models/chat_message.dart';
import '../models/match_profile.dart';
import 'scam_detector.dart';

/// Reply ideas for the chat, picked by fixed rules from the other person's
/// last message and their profile. Nothing leaves the phone and nothing is
/// sent on its own: a tap only fills the message box.
///
/// Every suggestion is written by us, so the tone always suits a nikah chat,
/// and each one has a Hindi and Hinglish version in [AppStrings].
class ReplySuggestions {
  ReplySuggestions._();

  /// Short phrases that fit after anything already typed.
  static const List<String> phrases = <String>[
    'MashaAllah',
    'In sha Allah',
    'Jazak Allah khayr',
    'Assalamu alaikum',
    'Barakallahu fikum',
  ];

  /// At most this many ideas show at once.
  static const int limit = 4;

  /// After this many messages a chat is ready to talk about families.
  static const int familyAfter = 10;

  static final RegExp _salaam = RegExp(
    r'\b(assalam\w*|asalam\w*|salaam|salam|aoa|slm)\b|सलाम',
    caseSensitive: false,
  );
  static final RegExp _howAreYou = RegExp(
    r'\bhow (are|r) (you|u)\b|\bhow is (your|ur) day\b|\bkaise ho\b|\bkaisi ho\b|\bkaise hain\b|\bkaisi hain\b|\bkya haal\b'
    r'|कैसे हैं|कैसी हैं|कैसे हो|कैसी हो|क्या हाल',
    caseSensitive: false,
  );
  static final RegExp _thanks = RegExp(
    r'\b(jazak\w*|thank\w*|thanx|thx|shukriya)\b|शुक्रिया|धन्यवाद|जज़ाक',
    caseSensitive: false,
  );
  static final RegExp _goodbye = RegExp(
    r'\b(allah hafiz|khuda hafiz|good night|gn|bye|talk (to you )?later|ttyl)\b|अल्लाह हाफ़िज़|ख़ुदा हाफ़िज़|शुभ रात्रि',
    caseSensitive: false,
  );
  static final RegExp _family = RegExp(
    r'\b(family|families|parents?|mother|father|ammi|abbu|wali|rishta|ghar ?wale|gharwalon)\b|परिवार|घरवाले|अम्मी|अब्बू',
    caseSensitive: false,
  );
  static final RegExp _offApp = RegExp(
    r'\b(whats ?app|number|phone|telegram|insta(gram)?|snap(chat)?|personal chat)\b|नंबर|व्हाट्सऐप',
    caseSensitive: false,
  );
  static final RegExp _question = RegExp(
    r'\?\s*$|^\s*(what|how|when|where|why|who|which|do you|are you|can you|would you|will you|have you|kya|kaise|kab|kahan|kyun|kaun)\b'
    r'|^\s*(क्या|कैसे|कब|कहाँ|क्यों|कौन)',
    caseSensitive: false,
  );

  /// Ideas for answering [messages] in a chat with [match], best first.
  static List<String> forThread(List<ChatMessage> messages, MatchProfile match) {
    final List<ChatMessage> talk = messages
        .where((ChatMessage m) => m.sender == MessageSender.user || m.sender == MessageSender.match)
        .toList();
    final List<String> ideas = talk.isEmpty ? _openers(match) : _answers(talk);
    return ideas.toSet().take(limit).toList();
  }

  /// A first message, from what their profile says.
  static List<String> _openers(MatchProfile match) {
    final List<String> ideas = <String>[tr('Assalamu alaikum, how are you?')];
    final String city = match.location.split(',').first.trim();
    final String university = match.university.split(',').first.trim();
    final String hobby = match.hobbies.isEmpty ? '' : match.hobbies.first.trim();
    if (city.isNotEmpty) {
      ideas.add(trArgs('How is life in {city}?', <String, Object>{'city': city}));
    }
    if (match.profession.trim().isNotEmpty) ideas.add(tr('What do you enjoy most about your work?'));
    if (hobby.isNotEmpty) {
      ideas.add(trArgs('I saw you enjoy {hobby}. How did you get into it?', <String, Object>{'hobby': _lower(hobby)}));
    }
    if (university.isNotEmpty && !university.contains('Other')) {
      ideas.add(trArgs('What was it like studying at {university}?', <String, Object>{'university': university}));
    }
    ideas.add(tr('What matters most to you in a life partner?'));
    ideas.add(tr('How important is deen in your daily life?'));
    return ideas;
  }

  /// Replies to the chat so far, led by the other person's last message.
  static List<String> _answers(List<ChatMessage> talk) {
    final ChatMessage last = talk.last;
    if (last.sender == MessageSender.user) {
      // Waiting for their answer: nothing to reply to yet.
      return talk.length >= familyAfter ? <String>[tr('Shall we involve our families?')] : const <String>[];
    }
    final String text = last.text;
    final List<String> ideas = <String>[];
    if (ScamDetector.isRisky(text) || _offApp.hasMatch(text)) {
      ideas.add(tr('I would rather keep talking here in the app for now.'));
    }
    if (_salaam.hasMatch(text)) ideas.add(tr('Wa alaikum assalam'));
    if (_howAreYou.hasMatch(text)) ideas.add(tr('Alhamdulillah, all good. And you?'));
    if (_thanks.hasMatch(text)) ideas..add(tr('Wa iyyakum'))..add(tr('BarakAllahu feek'));
    if (_goodbye.hasMatch(text)) ideas..add(tr('Allah Hafiz'))..add(tr('Good night, take care.'));
    if (_family.hasMatch(text)) {
      ideas..add(tr('My family would like to speak with yours.'))..add(tr('Tell me about your family.'));
    }
    if (_question.hasMatch(text) && !_howAreYou.hasMatch(text)) {
      ideas..add(tr('Yes, In sha Allah.'))..add(tr('Good question, let me think.'))..add(tr('Could you tell me a little more?'));
    }
    if (ideas.isEmpty) {
      ideas..add(tr('That is lovely to hear, MashaAllah.'))..add(tr('Tell me more.'))..add(tr('How is your day going?'));
    }
    if (talk.length >= familyAfter) ideas.add(tr('Shall we involve our families?'));
    return ideas;
  }

  /// "Cricket" reads better mid-sentence as "cricket"; "UPSC" stays as it is.
  static String _lower(String word) =>
      word.length > 1 && word[1] == word[1].toLowerCase() ? word[0].toLowerCase() + word.substring(1) : word;
}
