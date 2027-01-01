import '../models/chat_message.dart';
import '../models/agent_desk.dart';
import '../models/expert_desk.dart';
import '../models/filters.dart';
import '../models/match_profile.dart';
import '../models/meeting.dart';
import '../models/nikah_journey.dart';
import '../models/notification_item.dart';
import '../models/partner_prefs.dart';
import '../models/personality.dart';
import '../models/proposal.dart';
import '../models/qa.dart';
import '../models/support.dart';
import '../models/team_work.dart';
import '../models/verification_doc.dart';
import '../models/wallet.dart';
import '../services/live_capture.dart';

/// Review progress of a member's profile. Owned by the server.
enum ReviewStage {
  draft,
  submitted,
  approved,
  changesRequested,
  rejected;

  static ReviewStage fromWire(Object? value) => switch (value) {
        'submitted' => submitted,
        'approved' => approved,
        'changes_requested' => changesRequested,
        'rejected' => rejected,
        _ => draft,
      };
}

/// An account the person made before, found from the email they just proved
/// with Google. [hint] shows part of how they signed up, such as a masked number.
class ExistingAccount {
  const ExistingAccount({required this.method, required this.hint});

  /// 'phone' or 'google'.
  final String method;
  final String hint;

  bool get byPhone => method == 'phone';
}

class AuthUser {
  const AuthUser({
    required this.uid,
    this.phone = '',
    this.email = '',
    this.isApproved = false,
    this.isReviewer = false,
    this.isAdmin = false,
    this.isExpert = false,
    this.isAgent = false,
    this.emailProved = false,
    this.byPassword = false,
    this.hasPassword = false,
  });

  final String uid;
  final String phone;
  final String email;

  /// By Google, or by opening the link we emailed.
  final bool emailProved;

  /// This sign-in was made with the email and password.
  final bool byPassword;

  /// Whether the account has a password at all.
  final bool hasPassword;

  /// Anyone can make a password account with any address, so the server
  /// answers nothing until the link is opened.
  bool get mustProveEmail => byPassword && !emailProved;
  final bool isApproved;
  /// On the MyQalb team: may check reports, profiles and questions.
  final bool isReviewer;

  /// On the team too, and may also read and answer members' chats with it.
  final bool isAdmin;

  /// A scholar, legal expert or relationship advisor who may answer questions.
  final bool isExpert;

  /// Someone who arranges marriages and brings people to MyQalb.
  final bool isAgent;
}

/// Server-owned account state. The client only ever reads this.
class AccountState {
  const AccountState({
    this.stage = ReviewStage.draft,
    this.rejectionReason = '',
    this.rejectedPhotos = const <String>[],
    this.editsPending = false,
    this.proposalsSentToday = 0,
    this.decisionsToday = 0,
    this.monthlyCreditsUsed = 0,
    this.purchasedCredits = 0,
    this.bonusProposalsToday = 0,
    this.bonusPendingLimit = 0,
    this.premiumUntil,
    this.plan = '',
    this.familyOf,
    this.subjectOf,
    this.subjectCode = '',
    this.subjectConfirmed = false,
    this.paused = false,
    this.browsePrivately = false,
    this.personality,
    this.expert,
    this.staff,
    this.agent,
    this.agentLink,
  });

  final ReviewStage stage;
  final String rejectionReason;

  /// Photos a reviewer asked the member to replace.
  final List<String> rejectedPhotos;

  /// Published-profile edits waiting for review.
  final bool editsPending;
  final int proposalsSentToday;
  final int decisionsToday;

  /// Contact credits taken from this month's allowance. The allowance itself
  /// comes from [AppLimits].
  final int monthlyCreditsUsed;

  /// Bought and earned credits still unspent. They never expire.
  final int purchasedCredits;

  /// Extra proposals bought for today, and extra waiting slots still running.
  final int bonusProposalsToday;
  final int bonusPendingLimit;
  final DateTime? premiumUntil;
  final String plan;

  /// The member whose circle this account belongs to, if any.
  final String? familyOf;

  /// The profile this person confirmed was made for them, if any.
  final String? subjectOf;

  /// For a family-made profile: the code the person enters on their own phone.
  final String subjectCode;
  final bool subjectConfirmed;
  final bool paused;

  /// The member's own visits are not recorded, and they do not see their visitors.
  final bool browsePrivately;

  /// The member's personality quiz result, once they have taken it.
  final Personality? personality;

  /// Set when the owner adds this person as an expert, and false once they are
  /// switched off. The server goes by the sign-in and its own list.
  final bool? expert;

  /// Set when they get or lose a role on the team: `admin`, `reviewer` or
  /// `none`. The server goes by the sign-in.
  final String? staff;

  /// Set when the team adds this person as an agent, and false once they are
  /// switched off. The server goes by its own list.
  final bool? agent;

  /// The agent this member said yes to, if any.
  final AgentLink? agentLink;

  bool get isPremium =>
      premiumUntil != null && premiumUntil!.isAfter(DateTime.now());
}

/// Quotas served from `config/app`.
class AppLimits {
  const AppLimits({
    this.proposalsPerDay = 5,
    this.decisionsPerDay = 10,
    this.pendingLimit = 15,
    this.freeProfileWindow = 'total',
    this.monthlyContactCredits = 30,
    this.premiumMonthlyContactCredits = 60,
    this.requireIdProof = true,
    this.requireLivePhoto = true,
    this.requirePhone = false,
    this.requirePassword = false,
    this.graduatesOnly = true,
    this.minAge = 18,
    this.activeChatLimit = 4,
    this.chatIdleDays = 30,
    this.chatWaitDays = 7,
    this.nearbyEnabled = true,
    this.invitesEnabled = true,
    this.subscriptionIds = const <String>{'nikah_weekly', 'nikah_monthly', 'nikah_quarterly'},
    this.creditIds = const <String>{'nikah_credit_single', 'nikah_credits_small'},
    this.boostKinds = const <String, String>{
      'nikah_daily_intro_boost': 'daily_proposal_boost',
      'nikah_pending_limit_boost': 'pending_limit_boost',
      'nikah_unlock_profile': 'profile_views_boost',
    },
  });

  final int proposalsPerDay;
  final int decisionsPerDay;
  final int pendingLimit;

  /// When a free member's profiles to view start again: `day`, `month`, or
  /// `total` for never.
  final String freeProfileWindow;
  final int monthlyContactCredits;

  /// The monthly allowance while Premium. Never below [monthlyContactCredits].
  final int premiumMonthlyContactCredits;
  final bool requireIdProof;

  /// A live photo, for verification only, is needed to submit a profile.
  final bool requireLivePhoto;

  /// This month's contact credits for a free or a Premium member.
  int monthlyAllowance({required bool premium}) => premium && premiumMonthlyContactCredits > monthlyContactCredits
      ? premiumMonthlyContactCredits
      : monthlyContactCredits;

  /// A verified mobile number is needed to submit. Off while SMS codes are paused.
  final bool requirePhone;

  /// Everyone sets an email and a password once, however they joined.
  final bool requirePassword;
  final bool graduatesOnly;

  /// The youngest age for anyone. A groom is never younger than 21, see `minAgeFor`.
  final int minAge;

  /// Conversations open at once. See `activeChatLimit` in `functions/src/rules.ts`.
  final int activeChatLimit;

  /// A chat with no message for this many days closes itself.
  final int chatIdleDays;

  /// How long an accepted match waits for the proposer to make room.
  final int chatWaitDays;

  /// Feature switches from admin Settings. Off hides the feature.
  final bool nearbyEnabled;
  final bool invitesEnabled;

  /// Store product ids. Prices always come from the store.
  final Set<String> subscriptionIds;
  final Set<String> creditIds;

  /// One-off boosts, by product id, with the kind of limit each one raises.
  final Map<String, String> boostKinds;
}

/// One purchase, as the server recorded it.
class PurchaseRecord {
  const PurchaseRecord({
    required this.productId,
    required this.state,
    required this.createdAt,
    this.expiresAt,
  });
  final String productId;
  final String state;
  final DateTime createdAt;
  final DateTime? expiresAt;
}

/// Push categories a member can turn off. Account notices always send.
const Map<String, String> notificationCategories = <String, String>{
  'proposals': 'Proposals',
  'matches': 'New matches',
  'messages': 'Messages',
  'contacts': 'Contact requests',
  'family': 'Family circle',
  'visitors': 'Profile visitors',
  'suggestions': 'Profile of the day and weekly picks',
};

/// One visit to the member's profile. [profile] is set for Premium members only:
/// a free member learns when, never who.
class ProfileVisit {
  const ProfileVisit({required this.at, this.count = 1, this.profile});
  final DateTime at;
  final int count;
  final MatchProfile? profile;
}

/// Who visited the member's profile, as the server allows them to see it.
class VisitorsPage {
  const VisitorsPage({
    this.private = false,
    this.premium = false,
    this.week = 0,
    this.total = 0,
    this.fresh = 0,
    this.visits = const <ProfileVisit>[],
  });

  /// The member browses privately, so visitors are hidden from them too.
  final bool private;
  final bool premium;

  /// Visitors in the last seven days, in all, and since the member last looked.
  final int week;
  final int total;
  final int fresh;
  final List<ProfileVisit> visits;
}

/// How many people Today would show for some filters, counted by the server.
class IntroductionCount {
  const IntroductionCount(this.count, {this.nearFit = 0});

  /// Full matches.
  final int count;

  /// Shown after them, labelled as nearly fitting.
  final int nearFit;
}

class IntroductionPage {
  const IntroductionPage(
    this.profiles,
    this.cursor, {
    this.freeLeft,
    this.freeLimit = 15,
    this.limitReached = false,
  });
  final List<MatchProfile> profiles;

  /// Free views left. Null for premium members.
  final int? freeLeft;
  final int freeLimit;
  final bool limitReached;

  /// Null when there is nothing further to load.
  final String? cursor;
}

/// Why a match is not an open chat. Null while it is open.
enum ChatEnd {
  /// Accepted, but one side must end another conversation first.
  waiting,

  /// This member ended it.
  mine,

  /// The other member ended it.
  theirs,

  /// Nobody wrote for a long while.
  idle,

  /// The MyQalb team closed it, for safety.
  team,

  /// It waited too long for room.
  lapsed,

  /// Blocked.
  blocked,
}

/// Whose wali an open chat still waits for. Nobody can write until then.
enum WaliWait { mine, theirs }

/// One open or closed match, seen from this member's side.
class MatchThread {
  const MatchThread({
    required this.pairId,
    required this.otherId,
    required this.isOpen,
    this.end,
    this.waitingForMe = false,
    this.waitUntil,
    this.lastMessage = '',
    this.lastMessageAt,
    this.lastFromMe = false,
    this.unread = 0,
    this.myStep,
    this.theirReadAt,
    this.talked = false,
    this.answered = false,
    this.theyAnswered = false,
    this.meetingAt,
    this.agreed = false,
    this.waliWait,
  });

  final String pairId;
  final String otherId;
  final bool isOpen;

  /// Null when the chat needs no wali, or has one.
  final WaliWait? waliWait;

  /// Why it is not open, when it is not.
  final ChatEnd? end;

  /// Waiting for this member to end another conversation, until [waitUntil].
  final bool waitingForMe;
  final DateTime? waitUntil;

  /// Takes one of this member's places: open, or waiting on the other side.
  bool get takesRoom => isOpen || (end == ChatEnd.waiting && !waitingForMe);
  final String lastMessage;
  final DateTime? lastMessageAt;

  /// This member wrote the last message.
  final bool lastFromMe;
  final int unread;
  final String? myStep;

  /// The journey, as the server marked it on the match. See [NikahJourney].
  final bool talked;
  final bool answered;
  final bool theyAnswered;
  final DateTime? meetingAt;
  final bool agreed;

  /// When the other member last read this conversation.
  final DateTime? theirReadAt;
}

class ContactRequestRecord {
  const ContactRequestRecord({
    required this.profileId,
    required this.isIncoming,
    required this.status,
  });

  final String profileId;
  final bool isIncoming;
  final String status;
}

class InviteInfo {
  const InviteInfo(
    this.code,
    this.invited,
    this.earned, {
    this.link = '',
    this.waiting = 0,
    this.perInvite = 2,
    this.friendGets = 2,
    this.cap = 10,
  });
  final String code;

  /// Friends approved so far.
  final int invited;

  /// Credits earned so far.
  final int earned;

  /// The page a shared link opens. Empty from an older server.
  final String link;

  /// Friends who entered the code and are not approved yet.
  final int waiting;

  /// What each approved friend earns the member, and what the friend gets.
  final int perInvite;
  final int friendGets;

  /// The most a member can earn from invites, in all.
  final int cap;

  bool get capReached => earned >= cap;
}

/// A profile summary shared with family. Never holds a photo or contact.
class FamilyPick {
  const FamilyPick({
    required this.id,
    required this.title,
    required this.summary,
    this.opinions = const <String, String>{},
  });

  final String id;
  final String title;
  final String summary;

  /// Guardian uid to opinion.
  final Map<String, String> opinions;
}

/// What a family member may do. Only permissions with a real feature behind them.
const Map<String, String> familyPermissionLabels = <String, String>{
  'view_shortlist': 'See profiles I share and give an opinion',
  'view_profile': 'See a summary of my profile',
  'view_proposals': 'See proposals I receive',
  'manage_proposals': 'Answer proposals for me',
  'read_chats': 'Read and write in my chats',
};

const Map<String, String> familyRelationships = <String, String>{
  'father': 'Father',
  'mother': 'Mother',
  'brother': 'Brother',
  'sister': 'Sister',
  'uncle': 'Uncle',
  'aunt': 'Aunt',
  'guardian': 'Guardian',
  'other': 'Other',
};

/// Who counts as the wali a woman's new chat needs. The server checks the same list (`WALI_RELATIONSHIPS`).
const Set<String> waliRelationships = <String>{'father', 'brother', 'uncle', 'guardian'};

class FamilyMember {
  const FamilyMember({
    required this.uid,
    required this.name,
    required this.relationship,
    required this.permissions,
  });
  final String uid;
  final String name;
  final String relationship;
  final List<String> permissions;
}

class FamilyInvitation {
  const FamilyInvitation({
    required this.id,
    required this.name,
    required this.relationship,
    required this.status,
    this.expiresAt,
    this.permissions = const <String>[],
  });
  final String id;
  final String name;
  final String relationship;
  final String status;
  final DateTime? expiresAt;

  /// What they may do once they join.
  final List<String> permissions;
  bool get isPending => status == 'pending';

  /// Its code still works. An old one has to be sent again.
  bool get isUsable => isPending && !(expiresAt?.isBefore(DateTime.now()) ?? false);
}

class FamilyEvent {
  const FamilyEvent({required this.action, required this.at});
  final String action;
  final DateTime at;
}

/// The owner's view of their circle.
class FamilyAdmin {
  const FamilyAdmin({
    this.members = const <FamilyMember>[],
    this.invitations = const <FamilyInvitation>[],
    this.history = const <FamilyEvent>[],
  });
  final List<FamilyMember> members;
  final List<FamilyInvitation> invitations;
  final List<FamilyEvent> history;
}

class FamilyProposal {
  const FamilyProposal({required this.from, required this.summary});
  final String from;
  final String summary;
}

/// What the server lets this guardian see, decided per permission.
class FamilyOverview {
  const FamilyOverview({
    this.permissions = const <String>[],
    this.profileSummary,
    this.proposals,
  });
  final List<String> permissions;
  final String? profileSummary;
  final List<FamilyProposal>? proposals;
}

/// One of the member's open chats, as a guardian with `read_chats` sees it.
class FamilyChat {
  const FamilyChat({required this.other, required this.firstName, this.lastMessage = '', this.lastMessageAt});
  final String other;
  final String firstName;
  final String lastMessage;
  final DateTime? lastMessageAt;
}

/// Who wrote a message, from the guardian's side.
enum FamilyChatFrom { system, me, wali, member, other }

/// A message in the member's chat, as a guardian with `read_chats` sees it.
class FamilyChatMessage {
  const FamilyChatMessage({
    required this.id,
    required this.text,
    required this.at,
    required this.from,
    this.senderName,
    this.relationship,
    this.note,
    this.noteAboutMember = true,
  });
  final String id;
  final String text;
  final DateTime at;
  final FamilyChatFrom from;
  final String? senderName;
  final String? relationship;

  /// `wali_on` or `wali_off` for a line about family access.
  final String? note;

  /// The line is about the member's family, not the other person's.
  final bool noteAboutMember;
}

/// A family member who can read a chat. Shown to both people in it.
class ChatReader {
  const ChatReader({required this.name, required this.relationship});
  final String name;
  final String relationship;
}

/// Who can read one chat, on each side.
class ChatReaders {
  const ChatReaders({this.mine = const <ChatReader>[], this.theirs = const <ChatReader>[]});
  final List<ChatReader> mine;
  final List<ChatReader> theirs;
  bool get isEmpty => mine.isEmpty && theirs.isEmpty;
}

class BlockedMember {
  const BlockedMember(this.id, this.name);
  final String id;
  final String name;
}

class FamilyState {
  const FamilyState({
    this.guardians = const <String, String>{},
    this.shortlist = const <FamilyPick>[],
  });

  /// Guardian uid to display name.
  final Map<String, String> guardians;
  final List<FamilyPick> shortlist;
}

/// What a screen should do about a failure.
enum FailureKind { offline, notAllowed, notFound, limitReached, recentSignInNeeded, invalid, other }

/// The same number is in functions/src/rules.ts and Firebase's password policy.
const int kPasswordMin = 10;

/// Server failure with text that is safe to show a member.
class BackendException implements Exception {
  const BackendException(this.message, {this.code = ''});
  final String message;
  final String code;

  FailureKind get kind => kindOf(code);

  /// Maps Firebase error codes to the action a screen should take.
  static FailureKind kindOf(String code) => switch (code) {
        'unavailable' || 'network-request-failed' || 'deadline-exceeded' => FailureKind.offline,
        'permission-denied' || 'unauthenticated' => FailureKind.notAllowed,
        'not-found' => FailureKind.notFound,
        'resource-exhausted' || 'too-many-requests' => FailureKind.limitReached,
        'requires-recent-login' => FailureKind.recentSignInNeeded,
        'invalid-argument' || 'failed-precondition' => FailureKind.invalid,
        _ => FailureKind.other,
      };

  @override
  String toString() => message;
}

/// Everything the app needs from a server. [FirebaseBackend] is the real one;
/// tests use a fake.
abstract class Backend {
  // Auth
  Stream<AuthUser?> get authChanges;

  /// Sends a code. Resolves to a verification id, or null when the device
  /// verified the number by itself and no code is needed.
  Future<String?> sendOtp(String e164Phone);

  /// Signs in, or links the number when already signed in another way.
  Future<void> confirmOtp(String verificationId, String code);
  Future<void> signInWithGoogle();

  /// Also proves it is them again, before something like account deletion.
  Future<void> signInWithEmail(String email, String password);

  /// Makes a new account. It can do nothing until the email is proved.
  Future<void> joinWithEmail(String email, String password);

  /// Emails a link to choose a new password. Never says whether anyone has [email].
  Future<void> sendPasswordLink(String email);

  /// Emails the link that proves the address of the signed-in password account.
  Future<void> sendEmailProof();

  /// Whether that link was opened. When it was, [authChanges] says so too.
  Future<bool> checkEmailProof();

  /// Emails a link that adds [email] to the signed-in account once opened.
  /// False when no link is needed, because the address is proved already.
  Future<bool> sendLoginEmailLink(String email);

  /// Sets the password and signs in with it. False, and nothing changes, while
  /// the link of [sendLoginEmailLink] has not been opened.
  Future<bool> setLoginPassword(String password);
  Future<void> refreshClaims();
  Future<void> signOut();

  /// For a new, empty account: the account this person already has, when the
  /// email they signed in with was given on it. Null when there is none.
  Future<ExistingAccount?> findMyAccount();

  /// Removes the new, empty account and signs out, so they can sign in to
  /// [found]. Their Google sign-in is added to it once they do.
  Future<void> leaveForExistingAccount(ExistingAccount found);

  /// Confirms the person's identity afresh is the caller's job: this fails with
  /// [FailureKind.recentSignInNeeded] on an old session.
  Future<void> deleteAccount();

  // Account and draft
  Stream<AccountState> watchAccount(String uid);
  Stream<AppLimits> watchLimits();
  Future<Map<String, dynamic>?> loadDraft(String uid);
  Future<void> saveDraft(String uid, Map<String, dynamic> draft);
  Future<void> submitProfile();
  Future<String> uploadPhoto(String uid, String localPath, {void Function(double)? onProgress});
  Future<String> photoUrl(String storagePath);
  Future<void> deletePhoto(String storagePath);

  // Discovery
  /// [cursor] is opaque: pass back what the previous page returned.
  Future<IntroductionPage> fetchIntroductions(MatchFilters filters, String? cursor, {bool nearby = false});

  /// For the Filters page: how many people Today would show, by Today's own rules.
  Future<IntroductionCount> countIntroductions(MatchFilters filters);
  /// A look around before a profile exists: a few profiles, never any photos.
  Future<List<MatchProfile>> previewIntroductions();
  Future<List<MatchProfile>> getProfiles(List<String> ids);
  Future<void> hideProfile(String target);

  /// Ids this member saved, newest first.
  Stream<List<String>> watchBookmarks(String uid);
  Future<void> setBookmark(String target, {required bool saved});

  // Proposals and contact
  Stream<List<Proposal>> watchProposals(String uid);
  Future<void> sendProposal(String to);
  Future<void> respondProposal(String from, {required bool accept});
  Future<void> withdrawProposal(String to);
  Stream<List<ContactRequestRecord>> watchContactRequests(String uid);
  Stream<Map<String, String>> watchSharedContacts(String uid);
  Future<void> requestContact(String to);
  Future<void> respondContact(String from, {required bool accept});

  // Matches and chat
  Stream<List<MatchThread>> watchMatches(String uid);
  /// The newest messages of one conversation, live.
  Stream<List<ChatMessage>> watchMessages(String pairId, String uid);

  /// A page of messages older than [before], oldest first.
  Future<List<ChatMessage>> olderMessages(String pairId, String uid, DateTime before);

  /// [id] is chosen by the sender, so a retry can never send a message twice.
  Future<void> sendMessage(String pairId, String uid, String text, {required String id});
  Future<void> markThreadRead(String pairId, String uid);
  Future<void> unmatch(String other);
  Future<void> blockProfile(String target);
  Future<void> reportProfile(String target, String reason, {String details, String context});
  Future<void> updatePrivacy({
    String? photoPrivacy,
    bool? showCaste,
    bool? allowFamilyShare,
    bool? nearbyOptIn,
    bool? allowContactRequests,
    bool? showOnline,
    bool? browsePrivately,
  });
  /// Records that the member opened [target]'s full profile.
  Future<void> recordVisit(String target);
  /// Who visited the member's profile. [since] decides which visits are new.
  Future<VisitorsPage> listVisitors({required DateTime since});

  // Ask a scholar. Questions never carry who asked.
  /// Answered questions asked in public, newest first.
  Future<List<QaItem>> listQa({String? madhab, String? category, String query = ''});
  /// One question: answered and public, or the member's own.
  Future<QaItem> getQa(String id);
  /// The member's own questions, in every state.
  Future<List<QaItem>> myQa();
  /// Sends a question for the team to check. Returns its id.
  Future<String> askQa({required String category, required String madhab, required String text, required bool public});
  /// Marks an answer helpful, or takes the mark back. Returns the new count.
  Future<int> markQaHelpful(String id, {required bool on});
  Future<void> reportQa(String id, String reason);
  /// The scholars and legal experts who answer.
  Future<List<QaExpert>> listExperts();
  /// One of them, with their page and latest public answers.
  Future<QaExpert> getExpert(String id);

  // For the people who answer
  /// Takes up the invitations waiting for this proved email, if there are any:
  /// whether this person answers questions, and their role on the team
  /// (`admin`, `reviewer` or `none`).
  Future<TakenInvites> takeUpInvites();

  /// The agent's own page: their points, and everyone they added.
  Future<AgentDesk> getAgentDesk();
  Future<void> addAgentPerson(NewAgentPerson person);

  /// Only someone who has not said yes yet.
  Future<void> removeAgentPerson(String id);

  /// Null when the person does not show it.
  Future<AgentCounts?> getAgentCounts(String id);

  /// The person's own answer to whoever added them. [counts] lets the agent
  /// see how many proposals and matches they have.
  Future<void> answerAgentOffer({required bool agree, bool counts = false});
  Future<void> setAgentShare(AgentShare share);
  /// The questions waiting for them, their answers and their page.
  Future<ExpertDesk> getExpertDesk();
  /// Takes a question so nobody else writes the same answer, or gives it back.
  Future<void> claimQuestion(String id, {bool release});
  /// Sends an answer. True when members can read it at once, without the team.
  Future<bool> answerQuestion(String id, String body, List<QaReference> references);

  // Chat with the team
  /// Replies the member has not read yet.
  Stream<int> watchSupportUnread(String uid);
  /// The latest messages, oldest first.
  Stream<List<SupportMessage>> watchSupport(String uid);
  Future<void> sendSupport(String text);
  Future<void> markSupportRead(String uid);
  /// Replaces the member's partner preferences. Takes effect at once, with no review.
  Future<void> updatePartnerPrefs(PartnerPrefs prefs);
  Future<void> touchActive();
  Future<void> setPaused(bool paused);
  Future<List<BlockedMember>> listBlocks();
  Future<void> unblockProfile(String target);
  Future<Map<String, dynamic>> exportMyData();

  // Invites and edits
  Future<InviteInfo> getInviteCode();
  Future<void> submitEdits();

  // Family Circle
  Stream<FamilyState> watchFamily(String member);
  Stream<FamilyAdmin> watchFamilyAdmin(String member);
  Future<String> createFamilyInvite({
    required String name,
    required String relationship,
    required String phone,
    required List<String> permissions,
  });
  Future<void> joinFamily(String code);
  Future<void> rejectFamilyInvite(String code);
  Future<void> cancelFamilyInvite(String id);
  Future<String> resendFamilyInvite(String id);
  Future<void> updateGuardianPermissions(String guardian, List<String> permissions);
  Future<FamilyOverview> familyOverview(String member);
  Future<void> familyRespondProposal(String member, String from, {required bool accept});
  Future<void> confirmSubject(String code, {required bool agree});
  Future<void> withdrawSubject();
  Future<void> removeGuardian(String guardian, {String? member});
  Future<void> shareWithFamily(String profileId);
  Future<void> giveFamilyOpinion(String member, String profileId, String opinion);
  Future<List<FamilyChat>> familyChats(String member);
  Future<List<FamilyChatMessage>> familyMessages(String member, String other, {DateTime? before});
  Future<void> familySendMessage(String member, String other, String text);

  /// For someone in a chat: the family members on either side who can read it.
  Future<ChatReaders> chatFamily(String other);

  // Nikah Journey
  /// Shared with the other person: used only to say the families have spoken.
  Future<void> setJourneyStep(String pairId, String uid, String step);

  /// The member's private notes about their matches, by the other person's id.
  Stream<Map<String, JourneyNote>> watchJourneyNotes(String uid);

  /// Saves one private step. [decide] is there to send a [decision] of null, which takes the last one back.
  Future<void> saveJourney(String other, {bool? istikhara, bool decide = false, JourneyDecision? decision});
  Future<void> saveAnswers(String pairId, String uid, Map<String, String> answers);
  Future<Map<String, String>?> loadAnswers(String pairId, String uid);

  // Notifications
  Stream<List<NotificationItem>> watchNotifications(String uid);
  Future<void> markNotificationRead(String uid, String id);
  Future<void> registerPushToken(String uid);
  Stream<Map<String, bool>> watchNotificationPrefs(String uid);
  Future<void> setNotificationPref(String uid, String category, bool on);

  // ─── Meetings ─────────────────────────────────────────────────────────────
  /// Meeting times with [otherId], soonest first.
  Stream<List<MeetingSlot>> watchMeetings(String uid, String otherId);
  Future<void> proposeMeeting(
    String otherId, {
    required DateTime at,
    required MeetingFormat format,
    String notes = '',
  });

  /// [action] is `accept`, `decline`, `cancel` or `reschedule`. A reschedule
  /// carries the new time.
  Future<void> respondMeeting(
    String otherId,
    String meetingId,
    String action, {
    DateTime? at,
    MeetingFormat? format,
    String notes = '',
  });

  /// The language the server writes this member's pushes in: `en`, `hi` or `hinglish`.
  Future<void> setNotificationLanguage(String uid, String lang);

  // Verification
  Stream<List<VerificationDoc>> watchDocuments(String uid);
  /// [onProgress] runs from 0 to 1 across all the files.
  Future<void> submitDocument(String uid, String type, List<String> localPaths,
      {LiveCapture? capture, void Function(double)? onProgress});

  // Purchases
  Future<void> validatePurchase({
    required String productId,
    required String platform,
    required String token,
  });
  Stream<List<PurchaseRecord>> watchPurchases(String uid);

  /// The member's credit balances and every credit bought, used or given back.
  Future<WalletSummary> walletHistory();

  /// Scores the personality quiz on the server. [answers] holds one choice,
  /// 0 to 3, for each of [personalityQuestions].
  Future<Personality> savePersonality(List<int> answers);

  // The Team page, for accounts with a role. The server checks it on every call.
  /// What waits for the team. Chats only for an admin.
  Future<TeamInbox> getTeamInbox();
  Future<TeamProfile> getTeamProfile(String uid);

  /// [decision] is `uphold` or `dismiss`.
  Future<void> resolveReport(String id, {required String decision, String note});

  /// Hides a profile from everyone while the team looks. [reason] is for the audit log.
  Future<void> holdProfile(String uid, String reason);
  Future<void> releaseHold(String uid);

  /// Short-lived links to one document. Opening them is written in the audit
  /// log. [upload] is the one on screen: a newer file is refused, not shown.
  Future<List<String>> documentUrls(String uid, String type, {String? upload});

  /// A member's chat with the team, admins only. Also in the audit log.
  Future<TeamThread> getTeamThread(String uid);
  Future<void> replyAsTeam(String uid, String text);

  /// Nothing more to answer in this chat.
  Future<void> closeTeamThread(String uid);

  /// [action] is `accept`, which sends it to the experts of [madhab], or
  /// `decline` with a [reason] the person who asked reads.
  Future<void> decideQuestion(String id, {required String action, String reason, String? category, String? madhab});

  /// [decision] is `approve`, `changes` or `reject`. [version] is the
  /// submission the reviewer actually saw.
  Future<void> reviewProfile(
    String uid, {
    required String decision,
    required int version,
    String reason,
    List<String> rejectedPhotos,
  });

  /// [decision] is `approve`, `reject` or `resubmit`. [upload] is the one they saw.
  Future<void> reviewDocument(
    String uid,
    String type, {
    required String decision,
    String reason,
    String? upload,
  });
}
