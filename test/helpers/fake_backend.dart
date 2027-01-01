import 'dart:async';

import 'package:nikah_app/data/backend.dart';
import 'package:nikah_app/models/chat_message.dart';
import 'package:nikah_app/models/agent_desk.dart';
import 'package:nikah_app/models/expert_desk.dart';
import 'package:nikah_app/models/filters.dart';
import 'package:nikah_app/models/match_profile.dart';
import 'package:nikah_app/models/meeting.dart';
import 'package:nikah_app/models/nikah_journey.dart';
import 'package:nikah_app/models/notification_item.dart';
import 'package:nikah_app/models/partner_prefs.dart';
import 'package:nikah_app/models/personality.dart';
import 'package:nikah_app/models/proposal.dart';
import 'package:nikah_app/models/qa.dart';
import 'package:nikah_app/models/support.dart';
import 'package:nikah_app/models/team_work.dart';
import 'package:nikah_app/models/verification_doc.dart';
import 'package:nikah_app/models/wallet.dart';
import 'package:nikah_app/services/live_capture.dart';

MatchProfile card(String id) => MatchProfile.fromCard(<String, dynamic>{
      'id': id,
      'name': 'Member $id',
      'age': 27,
      'photos': <String>['https://example.com/$id.jpg'],
    });

/// In-memory [Backend]. Records calls and lets a test push server state.
class FakeBackend implements Backend {
  final StreamController<AuthUser?> auth = StreamController<AuthUser?>.broadcast();
  final StreamController<AccountState> account = StreamController<AccountState>.broadcast();
  final StreamController<AppLimits> limits = StreamController<AppLimits>.broadcast();
  final StreamController<List<Proposal>> proposals = StreamController<List<Proposal>>.broadcast();
  final StreamController<List<String>> bookmarks = StreamController<List<String>>.broadcast();
  final StreamController<List<MatchThread>> matches = StreamController<List<MatchThread>>.broadcast();
  final StreamController<List<ChatMessage>> messages = StreamController<List<ChatMessage>>.broadcast();
  final StreamController<Map<String, String>> shares = StreamController<Map<String, String>>.broadcast();
  final StreamController<List<ContactRequestRecord>> contacts = StreamController<List<ContactRequestRecord>>.broadcast();
  final StreamController<List<NotificationItem>> notifications = StreamController<List<NotificationItem>>.broadcast();
  final StreamController<List<VerificationDoc>> documents = StreamController<List<VerificationDoc>>.broadcast();

  final List<String> calls = <String>[];
  Map<String, dynamic>? draft;
  Map<String, dynamic>? savedDraft;
  List<IntroductionPage> pages = <IntroductionPage>[];

  /// Profiles the server refuses to return.
  final Set<String> hiddenProfiles = <String>{};

  /// Full profiles, in place of the one-photo card.
  Map<String, MatchProfile> fullProfiles = <String, MatchProfile>{};

  /// Holds the next page back until completed.
  Completer<void>? gate;

  /// The filters of every deck request, in order.
  final List<MatchFilters> fetchedWith = <MatchFilters>[];
  Object? failNext;
  Object? failDraft;

  /// Fails only the next call whose name starts with this.
  String? failOn;
  Object? failSend;
  String lastQuery = '';
  bool lastNearby = false;
  int messageListeners = 0;
  List<ChatMessage> olderPage = <ChatMessage>[];
  final List<String> sentIds = <String>[];

  Future<void> _record(String call) async {
    calls.add(call);
    if (failOn != null && call.startsWith(failOn!)) {
      failOn = null;
      throw const BackendException('refused');
    }
    final Object? failure = failNext;
    failNext = null;
    if (failure != null) throw failure;
  }

  @override
  Stream<AuthUser?> get authChanges => auth.stream;
  @override
  Future<String?> sendOtp(String e164Phone) async => 'verification';
  @override
  Future<void> confirmOtp(String verificationId, String code) => _record('confirmOtp');
  @override
  Future<void> signInWithGoogle() => _record('google');
  @override
  Future<void> signInWithEmail(String email, String password) => _record('signInWithEmail:$email');
  @override
  Future<void> joinWithEmail(String email, String password) => _record('joinWithEmail:$email');
  @override
  Future<void> sendPasswordLink(String email) => _record('sendPasswordLink:$email');
  @override
  Future<void> sendEmailProof() => _record('sendEmailProof');

  /// Whether the person has opened the emailed link.
  bool linkOpened = false;

  /// Whether Google proved the address already, so no link is needed.
  bool emailProved = false;
  @override
  Future<bool> checkEmailProof() async {
    await _record('checkEmailProof');
    return linkOpened;
  }

  @override
  Future<bool> sendLoginEmailLink(String email) async {
    await _record('sendLoginEmailLink:$email');
    return !emailProved;
  }

  @override
  Future<bool> setLoginPassword(String password) async {
    await _record('setLoginPassword');
    return linkOpened || emailProved;
  }

  @override
  Future<void> refreshClaims() => _record('refreshClaims');
  @override
  Future<void> signOut() => _record('signOut');

  /// What [findMyAccount] answers.
  ExistingAccount? existing;
  @override
  Future<ExistingAccount?> findMyAccount() async {
    await _record('findMyAccount');
    return existing;
  }
  @override
  Future<void> leaveForExistingAccount(ExistingAccount found) async {
    await _record('leaveForExistingAccount:${found.method}');
    auth.add(null);
  }
  @override
  Future<void> deleteAccount() => _record('deleteAccount');
  @override
  Stream<AccountState> watchAccount(String uid) => account.stream;
  @override
  Stream<AppLimits> watchLimits() => limits.stream;
  @override
  Future<Map<String, dynamic>?> loadDraft(String uid) async {
    final Object? failure = failDraft;
    failDraft = null;
    if (failure != null) throw failure;
    return draft;
  }
  @override
  Future<void> saveDraft(String uid, Map<String, dynamic> d) async {
    savedDraft = d;
    await _record('saveDraft');
  }

  @override
  Future<void> submitProfile() => _record('submitProfile');
  @override
  Future<String> uploadPhoto(String uid, String localPath, {void Function(double)? onProgress}) async {
    onProgress?.call(1);
    return 'photos/$uid/1.jpg';
  }

  @override
  Future<String> photoUrl(String storagePath) async => 'https://example.com/p.jpg';
  @override
  Future<void> deletePhoto(String storagePath) => _record('deletePhoto');

  List<MatchProfile> preview = <MatchProfile>[];
  @override
  Future<List<MatchProfile>> previewIntroductions() async {
    await _record('previewIntroductions');
    return preview;
  }

  IntroductionCount introCount = const IntroductionCount(0);
  @override
  Future<IntroductionCount> countIntroductions(MatchFilters filters) async {
    await _record('countIntroductions:${filters.caste}');
    return introCount;
  }

  @override
  Future<IntroductionPage> fetchIntroductions(MatchFilters filters, String? cursor, {bool nearby = false}) async {
    lastQuery = filters.query;
    lastNearby = nearby;
    fetchedWith.add(filters);
    await _record('fetchIntroductions:$cursor');
    final Completer<void>? held = gate;
    gate = null;
    await held?.future;
    return pages.isEmpty ? const IntroductionPage(<MatchProfile>[], null) : pages.removeAt(0);
  }

  @override
  Future<List<MatchProfile>> getProfiles(List<String> ids) async {
    await _record('getProfiles');
    return ids
        .where((String id) => !hiddenProfiles.contains(id))
        .map((String id) => fullProfiles[id] ?? card(id))
        .toList();
  }

  @override
  Future<void> hideProfile(String target) => _record('hide:$target');
  @override
  Stream<List<String>> watchBookmarks(String uid) => bookmarks.stream;
  @override
  Future<void> setBookmark(String target, {required bool saved}) => _record('bookmark:$target:$saved');
  @override
  Stream<List<Proposal>> watchProposals(String uid) => proposals.stream;
  @override
  Future<void> sendProposal(String to) => _record('propose:$to');
  @override
  Future<void> respondProposal(String from, {required bool accept}) =>
      _record('respond:$from:$accept');
  @override
  Future<void> withdrawProposal(String to) => _record('withdraw:$to');
  @override
  Stream<List<ContactRequestRecord>> watchContactRequests(String uid) => contacts.stream;
  @override
  Stream<Map<String, String>> watchSharedContacts(String uid) => shares.stream;
  @override
  Future<void> requestContact(String to) => _record('contact:$to');
  @override
  Future<void> respondContact(String from, {required bool accept}) =>
      _record('respondContact:$from:$accept');
  @override
  Stream<List<MatchThread>> watchMatches(String uid) => matches.stream;
  @override
  Stream<List<ChatMessage>> watchMessages(String pairId, String uid) {
    messageListeners++;
    return messages.stream;
  }

  @override
  Future<List<ChatMessage>> olderMessages(String pairId, String uid, DateTime before) async => olderPage;
  @override
  Future<void> sendMessage(String pairId, String uid, String text, {required String id}) async {
    sentIds.add(id);
    final Object? failure = failSend;
    failSend = null;
    if (failure != null) throw failure;
    await _record('message:$pairId:$text');
  }

  @override
  Future<void> markThreadRead(String pairId, String uid) => _record('read:$pairId');
  @override
  Future<void> unmatch(String other) => _record('unmatch:$other');
  @override
  Future<void> blockProfile(String target) => _record('block:$target');
  @override
  Future<void> reportProfile(String target, String reason, {String details = '', String context = 'profile'}) =>
      _record('report:$target:$reason:$context');
  @override
  Future<void> updatePrivacy({
    String? photoPrivacy,
    bool? showCaste,
    bool? allowFamilyShare,
    bool? nearbyOptIn,
    bool? allowContactRequests,
    bool? showOnline,
    bool? browsePrivately,
  }) =>
      _record(browsePrivately != null
          ? 'browsePrivately:$browsePrivately'
          : showOnline != null
              ? 'showOnline:$showOnline'
              : 'privacy:$photoPrivacy');
  VisitorsPage visitors = const VisitorsPage();
  DateTime? visitorsSince;
  @override
  Future<void> recordVisit(String target) => _record('visit:$target');
  @override
  Future<VisitorsPage> listVisitors({required DateTime since}) async {
    await _record('listVisitors');
    visitorsSince = since;
    return visitors;
  }
  /// Ask a scholar: what the server would return.
  List<QaItem> qaPublished = <QaItem>[];
  List<QaItem> qaMine = <QaItem>[];
  Map<String, dynamic>? lastQuestion;
  @override
  Future<List<QaItem>> listQa({String? madhab, String? category, String query = ''}) async {
    await _record('listQa');
    return qaPublished
        .where((QaItem q) => (madhab == null || q.madhab == madhab) && (category == null || q.category == category))
        .toList();
  }

  @override
  Future<QaItem> getQa(String id) async {
    await _record('getQa:$id');
    return <QaItem>[...qaPublished, ...qaMine].firstWhere((QaItem q) => q.id == id,
        orElse: () => throw const BackendException('This question is not available.', code: 'not-found'));
  }

  @override
  Future<List<QaItem>> myQa() async {
    await _record('myQa');
    return qaMine;
  }

  @override
  Future<String> askQa({required String category, required String madhab, required String text, required bool public}) async {
    await _record('askQa');
    lastQuestion = <String, dynamic>{'category': category, 'madhab': madhab, 'text': text, 'public': public};
    return 'q${calls.length}';
  }

  @override
  Future<int> markQaHelpful(String id, {required bool on}) async {
    await _record('qaHelpful:$id:$on');
    return on ? 1 : 0;
  }

  @override
  Future<void> reportQa(String id, String reason) => _record('qaReport:$id');
  List<QaExpert> experts = <QaExpert>[];
  @override
  Future<List<QaExpert>> listExperts() async {
    await _record('listExperts');
    return experts;
  }

  @override
  Future<QaExpert> getExpert(String id) async {
    await _record('getExpert:$id');
    return experts.firstWhere((QaExpert e) => e.id == id,
        orElse: () => throw const BackendException('This page is not available any more.', code: 'not-found'));
  }

  /// The chat with the team.
  /// Whether the owner invited this email as an expert.
  bool invited = false;

  /// The role on the team waiting for this email.
  String invitedTeam = 'none';
  @override
  Future<TakenInvites> takeUpInvites() async {
    await _record('takeUpInvites');
    return (expert: invited, team: invitedTeam, agent: invitedAgent, offer: agentOffer);
  }

  /// Whether the team wrote this number as an agent's.
  bool invitedAgent = false;

  /// The agent who wrote this number, if any.
  AgentOffer? agentOffer;
  AgentDesk? agentDesk;
  @override
  Future<AgentDesk> getAgentDesk() async {
    await _record('getAgentDesk');
    return agentDesk ?? (throw const BackendException('Agents only.', code: 'permission-denied'));
  }

  @override
  Future<void> addAgentPerson(NewAgentPerson person) => _record('agentAdd:$person');
  @override
  Future<void> removeAgentPerson(String id) => _record('agentRemove:$id');
  AgentCounts? agentCounts;
  @override
  Future<AgentCounts?> getAgentCounts(String id) async {
    await _record('agentPerson:$id');
    return agentCounts;
  }

  @override
  Future<void> answerAgentOffer({required bool agree, bool counts = false}) => _record('agentAnswer:$agree:$counts');
  @override
  Future<void> setAgentShare(AgentShare share) => _record('agentShare:${share.name}');

  ExpertDesk? desk;
  @override
  Future<ExpertDesk> getExpertDesk() async {
    await _record('getExpertDesk');
    return desk ?? (throw const BackendException('Scholars only.', code: 'permission-denied'));
  }

  @override
  Future<void> claimQuestion(String id, {bool release = false}) => _record(release ? 'release:$id' : 'claim:$id');

  bool trusted = false;
  List<QaReference> sentReferences = <QaReference>[];
  @override
  Future<bool> answerQuestion(String id, String body, List<QaReference> references) async {
    await _record('answer:$id:$body');
    sentReferences = references;
    return trusted;
  }

  final StreamController<int> supportUnread = StreamController<int>.broadcast();
  final StreamController<List<SupportMessage>> supportMessages = StreamController<List<SupportMessage>>.broadcast();
  @override
  Stream<int> watchSupportUnread(String uid) => supportUnread.stream;
  @override
  Stream<List<SupportMessage>> watchSupport(String uid) => supportMessages.stream;
  @override
  Future<void> sendSupport(String text) => _record('support:$text');
  @override
  Future<void> markSupportRead(String uid) => _record('supportRead');
  PartnerPrefs? partnerPrefs;
  @override
  Future<void> updatePartnerPrefs(PartnerPrefs prefs) {
    partnerPrefs = prefs;
    return _record('partnerPrefs');
  }
  @override
  Future<void> touchActive() => _record('touchActive');
  final StreamController<FamilyState> familyStream = StreamController<FamilyState>.broadcast();
  @override
  Future<InviteInfo> getInviteCode() async =>
      const InviteInfo('ABC234', 1, 2, link: 'https://nikah-prod.web.app/ref/ABC234', waiting: 3);
  @override
  Future<void> submitEdits() => _record('submitEdits');
  @override
  Stream<FamilyState> watchFamily(String member) => familyStream.stream;
  final StreamController<FamilyAdmin> familyAdmin = StreamController<FamilyAdmin>.broadcast();
  FamilyOverview overview = const FamilyOverview();
  List<BlockedMember> blocks = <BlockedMember>[];
  @override
  Stream<FamilyAdmin> watchFamilyAdmin(String member) => familyAdmin.stream;
  @override
  Future<void> rejectFamilyInvite(String code) => _record('rejectInvite:$code');
  @override
  Future<void> cancelFamilyInvite(String id) => _record('cancelInvite:$id');
  @override
  Future<String> resendFamilyInvite(String id) async {
    await _record('resendInvite:$id');
    return 'NEW234';
  }

  @override
  Future<void> updateGuardianPermissions(String guardian, List<String> permissions) =>
      _record('permissions:$guardian:${permissions.join(',')}');
  @override
  Future<FamilyOverview> familyOverview(String member) async {
    await _record('overview:$member');
    return overview;
  }

  List<FamilyChat> guardianChats = <FamilyChat>[];
  List<FamilyChatMessage> guardianMessages = <FamilyChatMessage>[];
  ChatReaders readers = const ChatReaders();
  @override
  Future<List<FamilyChat>> familyChats(String member) async {
    await _record('familyChats:$member');
    return guardianChats;
  }

  @override
  Future<List<FamilyChatMessage>> familyMessages(String member, String other, {DateTime? before}) async {
    await _record('familyMessages:$member:$other${before == null ? '' : ':older'}');
    return before == null ? guardianMessages : const <FamilyChatMessage>[];
  }

  @override
  Future<void> familySendMessage(String member, String other, String text) =>
      _record('familySend:$member:$other:$text');
  @override
  Future<ChatReaders> chatFamily(String other) async {
    await _record('chatFamily:$other');
    return readers;
  }

  @override
  Future<void> familyRespondProposal(String member, String from, {required bool accept}) =>
      _record('familyAnswer:$member:$from:$accept');
  @override
  Future<void> confirmSubject(String code, {required bool agree}) => _record('subject:$code:$agree');
  @override
  Future<void> withdrawSubject() => _record('withdrawSubject');
  @override
  Future<void> setPaused(bool paused) => _record('paused:$paused');
  @override
  Future<List<BlockedMember>> listBlocks() async => blocks;
  @override
  Future<void> unblockProfile(String target) => _record('unblock:$target');
  @override
  Future<Map<String, dynamic>> exportMyData() async => <String, dynamic>{'draft': <String, dynamic>{'fullName': 'Sara'}};
  @override
  Future<String> createFamilyInvite({
    required String name,
    required String relationship,
    required String phone,
    required List<String> permissions,
  }) async {
    await _record('invite:$relationship:${permissions.join(',')}');
    return 'FAM234';
  }
  @override
  Future<void> joinFamily(String code) => _record('join:$code');
  @override
  Future<void> removeGuardian(String guardian, {String? member}) => _record('removeGuardian:$guardian');
  @override
  Future<void> shareWithFamily(String profileId) => _record('shareFamily:$profileId');
  @override
  Future<void> giveFamilyOpinion(String member, String profileId, String opinion) =>
      _record('opinion:$member:$profileId:$opinion');
  final Map<String, Map<String, String>> answers = <String, Map<String, String>>{};
  @override
  Future<void> setJourneyStep(String pairId, String uid, String step) => _record('journey:$step');
  final StreamController<Map<String, JourneyNote>> journeyNotes = StreamController<Map<String, JourneyNote>>.broadcast();
  @override
  Stream<Map<String, JourneyNote>> watchJourneyNotes(String uid) => journeyNotes.stream;
  @override
  Future<void> saveJourney(String other, {bool? istikhara, bool decide = false, JourneyDecision? decision}) =>
      _record('saveJourney:$other:${decide ? decision?.name : 'istikhara $istikhara'}');
  @override
  Future<void> saveAnswers(String pairId, String uid, Map<String, String> a) async {
    answers[uid] = a;
    await _record('answers');
  }

  @override
  Future<Map<String, String>?> loadAnswers(String pairId, String uid) async => answers[uid];
  @override
  Stream<List<NotificationItem>> watchNotifications(String uid) => notifications.stream;
  @override
  Future<void> markNotificationRead(String uid, String id) => _record('notified:$id');
  @override
  Future<void> registerPushToken(String uid) => _record('push');
  @override
  Stream<List<VerificationDoc>> watchDocuments(String uid) => documents.stream;
  LiveCapture? lastCapture;
  @override
  Future<void> submitDocument(String uid, String type, List<String> localPaths,
      {LiveCapture? capture, void Function(double)? onProgress}) async {
    lastCapture = capture;
    onProgress?.call(0.5);
    await _record('document:$type');
    onProgress?.call(1);
  }
  @override
  Future<void> validatePurchase({required String productId, required String platform, required String token}) =>
      _record('purchase:$productId:$platform');
  final StreamController<List<PurchaseRecord>> purchaseRecords = StreamController<List<PurchaseRecord>>.broadcast();
  final StreamController<Map<String, bool>> notificationPrefs = StreamController<Map<String, bool>>.broadcast();
  @override
  Stream<List<PurchaseRecord>> watchPurchases(String uid) => purchaseRecords.stream;

  /// What `walletHistory` returns.
  WalletSummary wallet = const WalletSummary();
  @override
  Future<WalletSummary> walletHistory() async {
    await _record('walletHistory');
    return wallet;
  }

  /// The answers of the last quiz saved.
  List<int>? personalityAnswers;
  @override
  Future<Personality> savePersonality(List<int> answers) async {
    await _record('savePersonality');
    personalityAnswers = answers;
    return Personality.score(answers);
  }
  @override
  Stream<Map<String, bool>> watchNotificationPrefs(String uid) => notificationPrefs.stream;
  @override
  Future<void> setNotificationPref(String uid, String category, bool on) => _record('pref:$category:$on');
  final StreamController<List<MeetingSlot>> meetingStream = StreamController<List<MeetingSlot>>.broadcast();
  @override
  Stream<List<MeetingSlot>> watchMeetings(String uid, String otherId) => meetingStream.stream;
  @override
  Future<void> proposeMeeting(
    String otherId, {
    required DateTime at,
    required MeetingFormat format,
    String notes = '',
  }) =>
      _record('proposeMeeting:$otherId:${format.name}:$notes');
  @override
  Future<void> respondMeeting(
    String otherId,
    String meetingId,
    String action, {
    DateTime? at,
    MeetingFormat? format,
    String notes = '',
  }) =>
      _record('respondMeeting:$otherId:$meetingId:$action${at == null ? '' : ':${format?.name}'}');
  @override
  Future<void> setNotificationLanguage(String uid, String lang) => _record('pushLanguage:$lang');
  /// What waits for the team, and the members it can open.
  TeamInbox teamInbox = const TeamInbox();
  Map<String, TeamProfile> teamProfiles = <String, TeamProfile>{};
  Map<String, TeamThread> teamThreads = <String, TeamThread>{};
  Map<String, List<String>> files = <String, List<String>>{};
  @override
  Future<TeamInbox> getTeamInbox() async {
    await _record('getTeamInbox');
    return teamInbox;
  }

  @override
  Future<TeamProfile> getTeamProfile(String uid) async {
    await _record('getTeamProfile:$uid');
    return teamProfiles[uid] ?? (throw const BackendException('This member is not here any more.', code: 'not-found'));
  }

  @override
  Future<TeamThread> getTeamThread(String uid) async {
    await _record('getTeamThread:$uid');
    return teamThreads[uid] ?? (throw const BackendException('This member has not written to the team.', code: 'not-found'));
  }

  @override
  Future<void> replyAsTeam(String uid, String text) => _record('replyAsTeam:$uid:$text');
  @override
  Future<void> closeTeamThread(String uid) => _record('closeTeamThread:$uid');
  @override
  Future<void> holdProfile(String uid, String reason) => _record('holdProfile:$uid:$reason');
  @override
  Future<void> decideQuestion(String id, {required String action, String reason = '', String? category, String? madhab}) =>
      _record('decideQuestion:$id:$action:${reason.isEmpty ? '$madhab/$category' : reason}');
  @override
  Future<void> resolveReport(String id, {required String decision, String note = ''}) =>
      _record('resolveReport:$id:$decision');
  @override
  Future<void> releaseHold(String uid) => _record('releaseHold:$uid');
  @override
  Future<List<String>> documentUrls(String uid, String type, {String? upload}) async {
    await _record('documentUrls:$uid:$type:$upload');
    return files[type] ?? const <String>[];
  }

  @override
  Future<void> reviewProfile(
    String uid, {
    required String decision,
    required int version,
    String reason = '',
    List<String> rejectedPhotos = const <String>[],
  }) =>
      _record('reviewProfile:$uid:$decision:$version${reason.isEmpty ? '' : ':$reason'}${rejectedPhotos.isEmpty ? '' : ':${rejectedPhotos.join(',')}'}');
  @override
  Future<void> reviewDocument(String uid, String type, {required String decision, String reason = '', String? upload}) =>
      _record('reviewDocument:$uid:$type:$decision:$upload${reason.isEmpty ? '' : ':$reason'}');
}
