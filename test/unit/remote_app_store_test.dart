import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nikah_app/data/backend.dart';
import 'package:nikah_app/l10n/app_strings.dart';
import 'package:nikah_app/models/chat_message.dart';
import 'package:nikah_app/models/match_profile.dart';
import 'package:nikah_app/models/nikah_journey.dart';
import 'package:nikah_app/models/partner_prefs.dart';
import 'package:nikah_app/models/proposal.dart';
import 'package:nikah_app/models/qa.dart';
import 'package:nikah_app/models/ward_profile.dart';
import 'package:nikah_app/providers/app_store.dart';

import '../helpers/fake_backend.dart';

Future<void> settle() => Future<void>.delayed(Duration.zero);

Proposal proposal(String id, ProposalDirection direction, ProposalStatus status) => Proposal(
      id: id,
      profileId: id,
      direction: direction,
      status: status,
      createdAt: DateTime(2026),
    );

void main() {
  late FakeBackend backend;
  late RemoteAppStore store;

  Future<void> signIn({bool approved = true}) async {
    backend.auth.add(AuthUser(uid: 'me', isApproved: approved));
    await settle();
    await settle();
    await settle();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    backend = FakeBackend();
    store = RemoteAppStore(await SharedPreferences.getInstance(), backend);
    addTearDown(store.dispose);
  });

  test('waits for the first auth state, then shows a signed-out member', () async {
    expect(store.isRestoring, isTrue);
    backend.auth.add(null);
    await settle();
    expect(store.isRestoring, isFalse);
    expect(store.isSignedIn, isFalse);
  });

  test('a real member never sees demo data', () async {
    await signIn();
    expect(store.directory, isEmpty);
    expect(store.discoveredProfiles, isEmpty);
    expect(store.notifications, isEmpty);
    expect(store.pendingIncomingProposals, isEmpty);
    expect(store.chatThreadIds, isEmpty);
  });

  test('signing in alone does not activate the account', () async {
    await signIn(approved: false);
    expect(store.isSignedIn, isTrue);
    expect(store.isLoggedIn, isFalse);
    expect(store.reviewStage, ReviewStage.draft);
  });

  test('only the server approval opens the app, and it refreshes claims', () async {
    await signIn(approved: false);
    backend.account.add(const AccountState(stage: ReviewStage.submitted));
    await settle();
    expect(store.isLoggedIn, isFalse);

    backend.account.add(const AccountState(stage: ReviewStage.approved));
    await settle();
    expect(store.isLoggedIn, isTrue);
    expect(backend.calls, contains('refreshClaims'));
  });

  test('a rejection carries the reviewer reason', () async {
    await signIn(approved: false);
    backend.account.add(const AccountState(stage: ReviewStage.rejected, rejectionReason: 'Blurry photo'));
    await settle();
    expect(store.rejectionReason, 'Blurry photo');
  });

  test('a saved draft restores the member to their step', () async {
    backend.draft = <String, dynamic>{'fullName': 'Sara', 'step': 4, 'stepVersion': 3, 'gender': 'female'};
    await signIn(approved: false);
    expect(store.profile!.displayName, 'Sara');
    expect(store.profile!.onboardingStep, 4);
    expect(store.profile!.hasGender, isTrue);
  });

  test('the draft keeps the fields the server validates', () async {
    await signIn(approved: false);
    await store.saveDraft(const WardProfile(
      displayName: 'Sara',
      hasGender: true,
      phoneCode: '+91',
      phone: '9876543210',
      qualification: 'Diploma',
    ));
    expect(backend.savedDraft!['fullName'], 'Sara');
    expect(backend.savedDraft!['gender'], 'female');
    expect(backend.savedDraft!['phone'], '+919876543210');
    expect(backend.savedDraft!['qualificationGraduate'], isFalse);
  });

  test('discovery pages through the server without repeating anyone', () async {
    await signIn();
    backend.pages = <IntroductionPage>[
      IntroductionPage(<MatchProfile>[card('a'), card('b')], '100.0'),
      IntroductionPage(<MatchProfile>[card('b'), card('c')], null),
    ];
    await store.refreshIntroductions();
    expect(store.discoveredProfiles.map((MatchProfile p) => p.id), <String>['a', 'b']);

    await store.loadMoreIntroductions();
    expect(store.discoveredProfiles.map((MatchProfile p) => p.id), <String>['a', 'b', 'c']);
    expect(backend.calls, contains('fetchIntroductions:100.0'));

    final int calls = backend.calls.length;
    await store.loadMoreIntroductions();
    expect(backend.calls.length, calls, reason: 'nothing further to load');
  });

  test('a discovery failure becomes a retryable state', () async {
    await signIn();
    backend.failNext = const BackendException('You appear to be offline.');
    await store.refreshIntroductions();
    expect(store.introductionsError, 'You appear to be offline.');
    await store.refreshIntroductions();
    expect(store.introductionsError, isNull);
  });

  test('Incompatible spends a server decision and drops the card', () async {
    await signIn();
    backend.pages = <IntroductionPage>[
      IntroductionPage(<MatchProfile>[card('a'), card('b'), card('c'), card('d')], '1.0'),
    ];
    await store.refreshIntroductions();
    store.markIncompatible('a');
    await settle();
    expect(backend.calls, contains('hide:a'));
    expect(store.discoveredProfiles.map((MatchProfile p) => p.id), isNot(contains('a')));
  });

  test('a proposal goes to the server and creates no local match', () async {
    await signIn();
    expect(store.sendProposal('a'), isTrue);
    await settle();
    expect(backend.calls, contains('propose:a'));
    expect(store.isApproved('a'), isFalse);
  });

  test('the local limit stops an obviously refused proposal', () async {
    await signIn();
    backend.account.add(const AccountState(stage: ReviewStage.approved, proposalsSentToday: 5));
    await settle();
    expect(store.proposalsLeft, 0);
    expect(store.sendProposal('a'), isFalse);
    await settle();
    expect(backend.calls, isNot(contains('propose:a')));
  });

  test('limits come from server config', () async {
    await signIn();
    backend.limits.add(const AppLimits(proposalsPerDay: 8, decisionsPerDay: 20, pendingLimit: 30));
    await settle();
    expect(store.dailyProposalLimit, 8);
    expect(store.decisionsPerDay, 20);
    expect(store.pendingLimit, 30);
  });

  test('credits are what is left of the allowance, plus the unspent wallet', () async {
    await signIn();
    backend.account.add(const AccountState(stage: ReviewStage.approved, monthlyCreditsUsed: 4));
    await settle();
    expect(store.contactCredits, 26);

    backend.account.add(const AccountState(
      stage: ReviewStage.approved, monthlyCreditsUsed: 30, purchasedCredits: 5,
    ));
    await settle();
    expect(store.contactCredits, 5);

    // An overspent allowance or a refunded wallet never eats into the other.
    backend.account.add(const AccountState(
      stage: ReviewStage.approved, monthlyCreditsUsed: 34, purchasedCredits: 2,
    ));
    await settle();
    expect(store.contactCredits, 2);
    backend.account.add(const AccountState(
      stage: ReviewStage.approved, monthlyCreditsUsed: 10, purchasedCredits: -5,
    ));
    await settle();
    expect(store.contactCredits, 20);
  });

  test('an unanswered proposal cannot be accepted, an incoming one can', () async {
    await signIn();
    backend.proposals.add(<Proposal>[
      proposal('out', ProposalDirection.outgoing, ProposalStatus.pending),
      proposal('in', ProposalDirection.incoming, ProposalStatus.pending),
      proposal('done', ProposalDirection.incoming, ProposalStatus.declined),
    ]);
    await settle();
    expect(store.acceptProposal('out'), isFalse);
    expect(store.acceptProposal('done'), isFalse);
    expect(store.acceptProposal('in'), isTrue);
    await settle();
    expect(backend.calls, contains('respond:in:true'));
    expect(store.isApproved('in'), isFalse, reason: 'the match arrives from the server');
  });

  test('matches and messages arrive from the server', () async {
    await signIn();
    backend.matches.add(<MatchThread>[
      MatchThread(pairId: 'p', otherId: 'a', isOpen: true, lastMessageAt: DateTime(2026)),
    ]);
    await settle();
    expect(store.isApproved('a'), isTrue);
    expect(store.chatThreadIds, contains('a'));

    store.openThread('a');
    backend.messages.add(<ChatMessage>[
      ChatMessage(id: '1', text: 'Salam', time: '', createdAt: DateTime(2026), sender: MessageSender.match),
    ]);
    await settle();
    expect(store.messages('a').single.text, 'Salam');

    store.sendMessage('a', 'Wa alaikum salam');
    await settle();
    expect(backend.calls, contains('message:p:Wa alaikum salam'));
  });

  test('the team can switch Nearby and Refer and earn off', () async {
    await signIn();
    expect(store.nearbyEnabled, isTrue);
    expect(store.invitesEnabled, isTrue);
    backend.limits.add(const AppLimits(nearbyEnabled: false, invitesEnabled: false));
    await settle();
    expect(store.nearbyEnabled, isFalse);
    expect(store.invitesEnabled, isFalse);
  });

  test('at the chat limit nothing is sent or accepted until the member makes room', () async {
    await signIn();
    backend.limits.add(const AppLimits(activeChatLimit: 2));
    backend.proposals.add(<Proposal>[proposal('c', ProposalDirection.incoming, ProposalStatus.pending)]);
    backend.matches.add(<MatchThread>[
      const MatchThread(pairId: 'p1', otherId: 'a', isOpen: true),
      // Accepted by me, waiting for them: it keeps my place.
      const MatchThread(pairId: 'p2', otherId: 'b', isOpen: false, end: ChatEnd.waiting),
      // Waiting for me: it does not, and it is not a closed match.
      MatchThread(pairId: 'p3', otherId: 'd', isOpen: false, end: ChatEnd.waiting, waitingForMe: true,
          waitUntil: DateTime(2026, 12, 9)),
      const MatchThread(pairId: 'p4', otherId: 'e', isOpen: false, end: ChatEnd.theirs),
    ]);
    await settle();

    expect(store.chatLimit, 2);
    expect(store.chatRoomUsed, 2);
    expect(store.chatLimitReached, isTrue);
    expect(store.chatRoomHolders.map((MatchProfile p) => p.id), unorderedEquals(<String>['a', 'b']));
    expect(store.waitingForMyRoom.map((MatchProfile p) => p.id), <String>['d']);
    expect(store.chatWaitUntil('d'), DateTime(2026, 12, 9));
    expect(store.isWaitingForTheirRoom('b'), isTrue);
    expect(store.closedMatches.map((MatchProfile p) => p.id), <String>['e']);
    expect(store.chatEnd('e'), ChatEnd.theirs);

    expect(store.sendProposal('x'), isFalse);
    expect(store.acceptProposal('c'), isFalse);
    await settle();
    expect(backend.calls.where((String c) => c.startsWith('propose') || c.startsWith('respond')), isEmpty);

    // Room again once one closes.
    backend.matches.add(const <MatchThread>[MatchThread(pairId: 'p1', otherId: 'a', isOpen: true)]);
    await settle();
    expect(store.chatLimitReached, isFalse);
    expect(store.acceptProposal('c'), isTrue);
  });

  test('a closed match cannot be messaged and leaves the lists', () async {
    await signIn();
    backend.matches.add(const <MatchThread>[MatchThread(pairId: 'p', otherId: 'a', isOpen: true)]);
    await settle();
    backend.matches.add(const <MatchThread>[MatchThread(pairId: 'p', otherId: 'a', isOpen: false)]);
    await settle();
    expect(store.isApproved('a'), isFalse);
    store.sendMessage('a', 'Salam');
    await settle();
    expect(backend.calls.where((String c) => c.startsWith('message')), isEmpty);
  });

  test('shared numbers are only what the server revealed', () async {
    await signIn();
    expect(store.sharedPhone('a'), '');
    backend.shares.add(<String, String>{'a': '+911234567890'});
    await settle();
    expect(store.isContactShared('a'), isTrue);
    expect(store.sharedPhone('a'), '+911234567890');
  });

  test('server failures reach the member', () async {
    await signIn(approved: false);
    backend.failNext = const BackendException('Daily proposal limit reached.');
    store.sendProposal('a');
    await settle();
    await settle();
    expect(store.errors.value, 'Daily proposal limit reached.');
  });

  test('unknown failures show a generic message', () async {
    await signIn(approved: false);
    backend.failNext = StateError('secret internal detail');
    store.sendProposal('a');
    await settle();
    await settle();
    expect(store.errors.value, isNot(contains('secret')));
  });

  test('an unknown profile shows a placeholder, never someone else', () async {
    await signIn(approved: false);
    expect(store.profileById('nobody').name, 'Member');
  });

  test('signing out clears the member from memory', () async {
    await signIn();
    backend.matches.add(const <MatchThread>[MatchThread(pairId: 'p', otherId: 'a', isOpen: true)]);
    await settle();
    backend.auth.add(null);
    await settle();
    await settle();
    expect(store.isSignedIn, isFalse);
    expect(store.isApproved('a'), isFalse);
    expect(store.profile, isNull);
  });

  test('deleting the account calls the server and clears preferences', () async {
    await signIn();
    store.acceptPledge();
    await store.deleteAccount();
    await settle();
    await settle();
    expect(backend.calls, contains('deleteAccount'));
    expect(store.pledgeAccepted, isFalse);
  });

  test('privacy changes reach the server once approved', () async {
    await signIn();
    backend.account.add(const AccountState(stage: ReviewStage.approved));
    await settle();
    store.updatePrivacy(photoPrivacy: 'matches');
    await settle();
    expect(backend.calls, contains('privacy:matches'));
    expect(store.profile!.photoPrivacy, 'matches');
  });

  test('partner preferences go live at once, and a refusal puts the old ones back', () async {
    await signIn();
    backend.account.add(const AccountState(stage: ReviewStage.approved));
    await settle();
    const PartnerPrefs prefs = PartnerPrefs(minAge: 25, maxAge: 32, sects: <String>['Sunni']);
    await store.updatePartnerPrefs(prefs);
    expect(backend.partnerPrefs, prefs);
    expect(store.profile!.partnerPrefs, prefs);
    expect(backend.savedDraft!['partnerMinAge'], 25);
    await settle();
    expect(backend.calls, contains('fetchIntroductions:null'), reason: 'the deck is chosen again');

    backend.failOn = 'partnerPrefs';
    await expectLater(store.updatePartnerPrefs(const PartnerPrefs()), throwsA(isA<BackendException>()));
    expect(store.profile!.partnerPrefs, prefs);
  });

  test('before approval, partner preferences travel with the draft only', () async {
    await signIn(approved: false);
    await store.updatePartnerPrefs(const PartnerPrefs(caste: 'Syed', casteStrict: true));
    await settle();
    expect(backend.calls, isNot(contains('partnerPrefs')));
    expect(backend.savedDraft!['partnerCaste'], 'Syed');
    expect(backend.savedDraft!['partnerCasteStrict'], isTrue);
  });

  test('the journey ticks from the match, and private steps go to the server alone', () async {
    await signIn();
    Future<NikahJourney> match(MatchThread t) async {
      backend.matches.add(<MatchThread>[t]);
      await settle();
      return store.journey('a');
    }

    NikahJourney j = await match(const MatchThread(pairId: 'p', otherId: 'a', isOpen: true));
    expect(j.current, JourneyStep.talking);
    j = await match(const MatchThread(pairId: 'p', otherId: 'a', isOpen: true, talked: true, theyAnswered: true));
    expect((j.current, j.theyAnswered), (JourneyStep.questions, true));

    // An agreed meeting counts once its time has passed, not before.
    j = await match(MatchThread(
        pairId: 'p', otherId: 'a', isOpen: true, meetingAt: DateTime.now().add(const Duration(days: 1))));
    expect((j.isDone(JourneyStep.families), j.meetingAhead), (false, true));
    j = await match(MatchThread(
        pairId: 'p', otherId: 'a', isOpen: true, talked: true, meetingAt: DateTime.now().subtract(const Duration(hours: 1))));
    expect(j.isDone(JourneyStep.families), isTrue);

    await store.saveAnswers('a', <String, String>{'deen1': 'Yes'});
    expect(await store.myAnswers('a'), <String, String>{'deen1': 'Yes'});
    expect(store.journey('a').current, JourneyStep.istikhara, reason: 'answers show at once');

    await store.markFamiliesSpoke('a');
    await store.saveIstikhara('a');
    await store.saveDecision('a', JourneyDecision.yes);
    await store.saveDecision('a', null);
    expect(
      backend.calls.where((String c) => c.startsWith('journey:') || c.startsWith('saveJourney')),
      <String>['journey:families', 'saveJourney:a:istikhara true', 'saveJourney:a:yes', 'saveJourney:a:null'],
      reason: 'istikhara and the decision never go on the shared match',
    );

    backend.journeyNotes.add(const <String, JourneyNote>{'a': JourneyNote(istikhara: true, decision: JourneyDecision.yes)});
    await settle();
    j = store.journey('a');
    expect((j.current, j.note.decision, j.isDone(JourneyStep.decision)), (JourneyStep.decision, JourneyDecision.yes, false));
    j = await match(const MatchThread(pairId: 'p', otherId: 'a', isOpen: true, agreed: true));
    expect(JourneyStep.values.every(j.isDone), isTrue);
  });

  test('a step tapped in an older build counts for the families only', () async {
    await signIn();
    backend.matches.add(const <MatchThread>[MatchThread(pairId: 'p', otherId: 'a', isOpen: true, myStep: 'decision')]);
    await settle();
    expect(JourneyStep.values.where(store.journey('a').isDone), <JourneyStep>[JourneyStep.families]);
  });

  test('an approved member marks activity', () async {
    await signIn();
    expect(backend.calls, contains('touchActive'));
  });

  test('while the app is open it checks in, at most every minute and a half', () async {
    await signIn();
    backend.account.add(const AccountState(stage: ReviewStage.approved));
    await settle();
    backend.calls.clear();
    await store.markActive();
    await settle();
    expect(backend.calls.where((String c) => c == 'touchActive'), hasLength(1));
    await store.markActive();
    await settle();
    expect(backend.calls.where((String c) => c == 'touchActive'), hasLength(1), reason: 'too soon to check in again');
  });

  test('the online setting reaches the server', () async {
    await signIn();
    backend.account.add(const AccountState(stage: ReviewStage.approved));
    await settle();
    store.updatePrivacy(showOnline: false);
    await settle();
    expect(store.profile?.showOnline, isFalse);
    expect(backend.calls, contains('showOnline:false'));
  });

  test('the free limit comes from the server', () async {
    await signIn();
    backend.pages = <IntroductionPage>[
      IntroductionPage(<MatchProfile>[card('a')], null, freeLeft: 0, limitReached: true),
    ];
    await store.refreshIntroductions();
    expect(store.freeProfilesLeft, 0);
    expect(store.reachedProfileLimit, isTrue);

    backend.account.add(AccountState(
      stage: ReviewStage.approved,
      premiumUntil: DateTime.now().add(const Duration(days: 30)),
    ));
    await settle();
    expect(store.reachedProfileLimit, isFalse);
    expect(store.freeProfilesLeft, isNull);
  });

  test('a guardian sees the shared summaries and gives an opinion', () async {
    await signIn(approved: false);
    backend.account.add(const AccountState(familyOf: 'member1'));
    await settle();
    expect(store.isGuardian, isTrue);

    backend.familyStream.add(const FamilyState(
      shortlist: <FamilyPick>[FamilyPick(id: 'c', title: 'Sara, 26', summary: 'MBA')],
    ));
    await settle();
    expect(store.guardianView!.shortlist.single.title, 'Sara, 26');

    store.giveFamilyOpinion('c', 'good');
    await settle();
    expect(backend.calls, contains('opinion:member1:c:good'));
  });

  test('the server is told the language pushes should use', () async {
    addTearDown(() => AppStrings.current = AppLanguage.english);
    await signIn();
    await settle();
    expect(backend.calls, contains('pushLanguage:en'));
    store.setLanguage(AppLanguage.hindi);
    await settle();
    expect(backend.calls, contains('pushLanguage:hi'));
    store.setLanguage(AppLanguage.hinglish);
    await settle();
    expect(backend.calls.last, 'pushLanguage:hinglish');
  });

  test('edits and family sharing go to the server', () async {
    await signIn();
    backend.account.add(const AccountState(stage: ReviewStage.approved));
    await settle();
    await store.submitEdits();
    await store.shareWithFamily('a');
    await settle();
    expect(backend.calls, containsAll(<String>['submitEdits', 'shareFamily:a']));
    expect((await store.inviteInfo()).code, 'ABC234');
  });

  test('match percent comes from the server card', () {
    expect(MatchProfile.fromCard(<String, dynamic>{'id': 'x', 'matchPercent': 73}).matchPercent, 73);
  });

  test('purchases are granted by the server only', () async {
    await signIn();
    await store.validatePurchase(productId: 'nikah_monthly', platform: 'android', token: 't');
    expect(backend.calls, contains('purchase:nikah_monthly:android'));
    expect(store.isPremium, isFalse);
    backend.account.add(AccountState(
      stage: ReviewStage.approved,
      premiumUntil: DateTime.now().add(const Duration(days: 30)),
    ));
    await settle();
    expect(store.isPremium, isTrue);
    expect(store.proposalsLeft, greaterThan(1000));
  });

  test('questions to scholars go to the server, and a server answer is read in full', () async {
    await signIn();
    await store.qaAsk(category: 'nikah', madhab: 'hanafi', text: '  Can the mahr be paid in parts later?  ', public: false);
    expect(backend.lastQuestion, <String, dynamic>{
      'category': 'nikah',
      'madhab': 'hanafi',
      'text': 'Can the mahr be paid in parts later?',
      'public': false,
    });
    expect(store.qaMadhab, 'hanafi', reason: 'Hanafi until the member picks another');
    await store.rememberQaMadhab('shafii');
    expect(store.qaMadhab, 'shafii');

    final QaItem item = QaItem.fromJson(<String, dynamic>{
      'id': 'q1', 'category': 'nikah', 'madhab': 'hanafi', 'text': 'Q', 'status': 'published', 'public': true,
      'helpful': 3, 'answer': <String, dynamic>{
        'body': 'A', 'title': 'Mufti', 'name': 'Ahmad', 'madhab': 'hanafi', 'at': 1700000000000,
        'references': <Map<String, String>>[<String, String>{'type': 'quran', 'source': 'An-Nisa', 'detail': '4:4'}],
      },
    });
    expect(item.isAnswered, isTrue);
    expect(item.answer!.scholar, 'Mufti Ahmad');
    expect(item.answer!.references.single.detail, '4:4');
    backend.qaPublished = <QaItem>[item];
    expect((await store.qaList(madhab: 'shafii')), isEmpty);
    expect((await store.qaGet('q1')).helpful, 3);
    expect(await store.qaHelpful('q1', on: true), 1);
    await store.qaReport('q1', 'The reference looks wrong');
    expect(backend.calls, containsAll(<String>['askQa', 'getQa:q1', 'qaHelpful:q1:true', 'qaReport:q1']));
    expect(qaQuestionProblem('Call 98765 43210 about my mahr please'), contains('phone number'));
  });
}
