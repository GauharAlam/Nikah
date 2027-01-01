import 'package:flutter_test/flutter_test.dart';
import 'package:nikah_app/l10n/app_strings.dart';
import 'package:nikah_app/models/chat_message.dart';
import 'package:nikah_app/models/match_profile.dart';
import 'package:nikah_app/services/reply_suggestions.dart';

MatchProfile profile({
  String location = 'Lucknow, Uttar Pradesh',
  String profession = 'Software Engineer',
  List<String> hobbies = const <String>['Cricket'],
  String university = 'Jamia Millia Islamia, AMU',
}) =>
    MatchProfile(
      id: 'a', name: 'Sara Khan', age: 26, profession: profession, location: location, imageUrl: '',
      isWaliVerified: false, faithTags: const <String>[], marriageQuote: '', sect: '', height: '', education: '',
      relocation: '', religiousPractices: const <String>[], waliName: '', waliRelation: '',
      hobbies: hobbies, university: university,
    );

int _n = 0;
ChatMessage from(MessageSender sender, String text) => ChatMessage(
      id: 'm${_n++}', text: text, time: '', createdAt: DateTime(2026), sender: sender,
    );
ChatMessage them(String text) => from(MessageSender.match, text);
ChatMessage me(String text) => from(MessageSender.user, text);

List<String> ideas(List<ChatMessage> messages, [MatchProfile? match]) =>
    ReplySuggestions.forThread(messages, match ?? profile());

void main() {
  tearDown(() => AppStrings.current = AppLanguage.english);

  group('a new chat', () {
    test('opens with salaam, then questions from their profile', () {
      expect(ideas(const <ChatMessage>[]), <String>[
        'Assalamu alaikum, how are you?',
        'How is life in Lucknow?',
        'What do you enjoy most about your work?',
        'I saw you enjoy cricket. How did you get into it?',
      ]);
    });

    test('skips what the profile leaves out', () {
      final List<String> got = ideas(
        const <ChatMessage>[],
        profile(location: '', profession: '', hobbies: const <String>[], university: 'Not in the list (Other)'),
      );
      expect(got, <String>[
        'Assalamu alaikum, how are you?',
        'What matters most to you in a life partner?',
        'How important is deen in your daily life?',
      ]);
    });

    test('the first university is named and an acronym hobby keeps its case', () {
      final List<String> got = ideas(
        const <ChatMessage>[],
        profile(location: '', profession: '', hobbies: const <String>['UPSC prep']),
      );
      expect(got, contains('I saw you enjoy UPSC prep. How did you get into it?'));
      expect(got, contains('What was it like studying at Jamia Millia Islamia?'));
    });

    test('system and chaperone notes do not count as talk', () {
      expect(ideas(<ChatMessage>[from(MessageSender.system, 'You matched!')]).first, 'Assalamu alaikum, how are you?');
    });
  });

  group('answering their last message', () {
    test('salaam and how-are-you', () {
      expect(ideas(<ChatMessage>[them('Assalamu alaikum! How are you?')]),
          <String>['Wa alaikum assalam', 'Alhamdulillah, all good. And you?']);
      expect(ideas(<ChatMessage>[them('Salam, kaise ho aap')]),
          <String>['Wa alaikum assalam', 'Alhamdulillah, all good. And you?']);
      expect(ideas(<ChatMessage>[them('अस्सलामु अलैकुम, आप कैसे हैं')]).first, 'Wa alaikum assalam');
    });

    test('thanks and goodbyes', () {
      expect(ideas(<ChatMessage>[them('JazakAllah for the kind words')]), <String>['Wa iyyakum', 'BarakAllahu feek']);
      expect(ideas(<ChatMessage>[them('Ok, Allah Hafiz!')]), <String>['Allah Hafiz', 'Good night, take care.']);
    });

    test('a question', () {
      expect(ideas(<ChatMessage>[them('Would you be open to living abroad?')]), <String>[
        'Yes, In sha Allah.', 'Good question, let me think.', 'Could you tell me a little more?',
      ]);
      expect(ideas(<ChatMessage>[them('kya aap Delhi mein rehte ho')]).first, 'Yes, In sha Allah.');
    });

    test('family talk', () {
      expect(ideas(<ChatMessage>[them('My parents would like to know more about you')]).take(2),
          <String>['My family would like to speak with yours.', 'Tell me about your family.']);
    });

    test('a push to leave the app or send money is answered by staying here first', () {
      expect(ideas(<ChatMessage>[them('Give me your WhatsApp number')]).first,
          'I would rather keep talking here in the app for now.');
      expect(ideas(<ChatMessage>[them('Can you send money on UPI, it is urgent')]).first,
          'I would rather keep talking here in the app for now.');
    });

    test('anything else gets a warm reply', () {
      expect(ideas(<ChatMessage>[them('I just got back from Umrah with my family.')]),
          contains('Tell me about your family.'));
      expect(ideas(<ChatMessage>[them('I started a new job this week.')]), <String>[
        'That is lovely to hear, MashaAllah.', 'Tell me more.', 'How is your day going?',
      ]);
    });

    test('no more than four ideas', () {
      final List<String> got = ideas(<ChatMessage>[them('Salam! How are you? JazakAllah. What does your family think?')]);
      expect(got, hasLength(ReplySuggestions.limit));
    });
  });

  test('nothing to answer while they have not replied', () {
    expect(ideas(<ChatMessage>[them('Salam'), me('Wa alaikum assalam, how are you?')]), isEmpty);
  });

  test('a longer chat is offered the families step', () {
    final List<ChatMessage> chat = <ChatMessage>[
      for (int i = 0; i < 5; i++) ...<ChatMessage>[them('Nice to hear'), me('Thank you')],
    ];
    expect(ideas(chat), <String>['Shall we involve our families?']);
    expect(ideas(<ChatMessage>[...chat, them('Ok')]), contains('Shall we involve our families?'));
  });

  test('ideas follow the app language', () {
    AppStrings.current = AppLanguage.hindi;
    expect(ideas(const <ChatMessage>[]).take(2), <String>['अस्सलामु अलैकुम, सब ख़ैरियत?', 'Lucknow में ज़िंदगी कैसी है?']);
    AppStrings.current = AppLanguage.hinglish;
    expect(ideas(<ChatMessage>[them('Assalamu alaikum')]), <String>['Wa alaikum assalam']);
    expect(ideas(<ChatMessage>[them('Good night')]).last, 'Shabba khair, apna khayal rakhiye.');
  });
}
