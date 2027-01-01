import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/backend.dart';
import '../features/session/session_controller.dart' show LoginStep;
import '../l10n/app_strings.dart';
import '../models/chat_message.dart';
import '../models/agent_desk.dart';
import '../models/expert_desk.dart';
import '../models/filters.dart';
import '../models/marriage_age.dart';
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
import '../models/wali.dart';
import '../models/wallet.dart';
import '../models/ward_profile.dart';
import '../services/live_capture.dart';
import '../services/team_lock.dart';

export '../features/session/session_controller.dart' show AuthStage, LoginStep;
export 'remote_app_store.dart';

/// The parts of the store that change independently. A screen names the ones
/// it shows, so a change elsewhere does not rebuild it.
enum StoreArea { session, profile, discovery, chat, connections, family, inbox, settings, visitors, expert, team, agent }

/// The pages that explain themselves once to a new member. See `widgets/first_tips.dart`.
enum AppTips { today, proposals, journey }

extension StoreWatch on BuildContext {
  /// The store, rebuilding this widget only when one of [areas] changes.
  ///
  /// An incoming chat message changes [StoreArea.chat] alone, so a screen that
  /// does not list it stays as it is.
  AppStore watchStore(Set<StoreArea> areas) {
    select<AppStore, int>((AppStore s) {
      int sum = 0;
      for (final StoreArea a in areas) {
        sum += s.revision(a);
      }
      return sum;
    });
    return Provider.of<AppStore>(this, listen: false);
  }
}

/// What screens see. [RemoteAppStore] is the production implementation and
/// delegates to feature controllers. `DemoAppStore` is a debug-only simulation.
///
/// New screens should read a feature controller directly; this interface stays
/// while existing screens move across.
abstract class AppStore extends ChangeNotifier {
  AppStore(this.prefs) {
    AppStrings.current =
        AppLanguage.values.asNameMap()[prefs.getString(_kLanguage)] ?? AppLanguage.english;
  }

  final SharedPreferences prefs;

  int _revision = 0;

  /// A number that changes whenever [area] does. The demo store has one state
  /// for everything, so there every area changes together.
  int revision(StoreArea area) => _revision;

  @override
  void notifyListeners() {
    _revision++;
    super.notifyListeners();
  }

  /// Failures to show the member. Screens never need to catch these.
  final ValueNotifier<String?> errors = ValueNotifier<String?>(null);

  Backend? get backend => null;

  // ─── Language ─────────────────────────────────────────────────────────────
  static const String _kLanguage = 'bk_language';

  AppLanguage get language => AppStrings.current;

  void setLanguage(AppLanguage next) {
    AppStrings.current = next;
    unawaited(prefs.setString(_kLanguage, next.name));
    notifyListeners();
  }

  // ─── Welcome ──────────────────────────────────────────────────────────────
  static const String kWelcomeSeen = 'bk_welcome_seen';

  /// Whether this phone has been through the welcome pages before sign-in.
  bool get welcomeSeen => prefs.getBool(kWelcomeSeen) ?? false;

  void markWelcomeSeen() {
    unawaited(prefs.setBool(kWelcomeSeen, true));
    notifyListeners();
  }

  // ─── First tips ───────────────────────────────────────────────────────────
  static const String kTips = 'bk_tips';

  /// Kept on this phone only. Nobody waits for tips until [startTips].
  List<String> get _tips => prefs.getStringList(kTips) ?? const <String>[];
  bool tipWaiting(AppTips page) => _tips.contains(page.name);

  /// When a profile goes live, and when the member asks to see them again.
  void startTips() =>
      unawaited(prefs.setStringList(kTips, <String>[for (final AppTips p in AppTips.values) p.name]));
  void tipSeen(AppTips page) =>
      unawaited(prefs.setStringList(kTips, <String>[..._tips.where((String t) => t != page.name)]));
  void skipTips() => unawaited(prefs.remove(kTips));

  // ─── A profile shared by link ─────────────────────────────────────────────
  static const String kSharedProfile = 'bk_shared_profile';

  /// Someone sent this phone a profile link (`/p/<id>`). It is kept, even
  /// across restarts, until the member is approved and it can open.
  void rememberSharedProfile(String id) {
    // A redirect runs again on every refresh: only a new link is news.
    if (pendingSharedProfile == id) return;
    unawaited(prefs.setString(kSharedProfile, jsonEncode(<String, Object>{
      'id': id,
      'at': DateTime.now().millisecondsSinceEpoch,
    })));
    // Called from a route redirect: tell the home screen after it, never during a build.
    scheduleMicrotask(notifyListeners);
  }

  /// The profile waiting to open, if any.
  String? get pendingSharedProfile => _sharedLink()?.id;

  /// Hands over the waiting profile once, and forgets it. [later] is true
  /// when it was shared a while ago, such as before the member was approved.
  ({String id, bool later})? takeSharedProfile() {
    final ({String id, int at})? link = _sharedLink();
    if (link == null) return null;
    unawaited(prefs.remove(kSharedProfile));
    final bool later = DateTime.now().millisecondsSinceEpoch - link.at > const Duration(minutes: 5).inMilliseconds;
    return (id: link.id, later: later);
  }

  ({String id, int at})? _sharedLink() {
    try {
      final Object? raw = jsonDecode(prefs.getString(kSharedProfile) ?? 'null');
      if (raw is Map && raw['id'] is String && raw['at'] is int) return (id: raw['id'] as String, at: raw['at'] as int);
    } on FormatException {
      return null;
    }
    return null;
  }

  // ─── Session ──────────────────────────────────────────────────────────────
  String get uid;
  bool get isRestoring;
  bool get isSignedIn;
  bool get isLoggedIn;

  /// On the MyQalb team, with the Team page in the app. An admin also answers
  /// members' chats there.
  bool get isReviewer => false;
  bool get isAdmin => false;

  /// A scholar, legal expert or relationship advisor, with a desk of their own.
  bool get isExpert => false;

  /// Someone who arranges marriages, with a page for the people they bring.
  bool get isAgent => false;

  /// Who added this new person, until they answer. See [answerAgentOffer].
  AgentOffer? get agentOffer => null;

  /// The agent this member said yes to, and what that agent sees.
  AgentLink? get agentLink => null;

  /// They are here to find a match too, not only to answer questions.
  bool get hasMemberProfile => true;
  ReviewStage get reviewStage;
  String get rejectionReason;
  bool get pledgeAccepted;
  void acceptPledge();

  /// The number proved by SMS. Empty until the member has verified one.
  String get verifiedPhone;

  /// Why start-up could not finish, if it could not.
  String? get startupError => null;
  void retryStartup() {}
  Future<String?> sendOtp(String e164Phone);
  Future<void> confirmOtp(String verificationId, String code);
  Future<void> signInWithGoogle();
  Future<void> signInWithEmail(String email, String password);
  Future<void> joinWithEmail(String email, String password);
  Future<void> sendPasswordLink(String email) async {}

  /// What is still missing for signing in with an email and a password.
  /// Nothing else opens until it is done.
  LoginStep get loginStep => LoginStep.none;

  /// The proved email of this account, empty when there is none.
  String get loginEmail => '';

  /// The email someone just joined with, while its link is not opened.
  String get unprovedEmail => '';
  bool get hasPassword => false;

  /// See the same names in [Backend].
  Future<void> sendEmailProof() async {}
  Future<bool> checkEmailProof() async => true;
  Future<bool> sendLoginEmailLink(String email) async => false;
  Future<bool> setLoginPassword(String password) async => true;
  void signOut();

  /// A new, empty account made by mistake: the account this person already
  /// has, found from the email they signed in with. Null otherwise.
  ExistingAccount? get existingAccount => null;

  /// Leaves the mistaken account for [existingAccount]. With Google, signs in
  /// to it straight away; with a phone, the caller opens the number screen.
  Future<void> useExistingAccount() async {}
  void enterOnboarding();

  /// Deletes the member's account and clears this device. Fails, leaving
  /// everything in place, if the session is not recent enough.
  Future<void> deleteAccount();

  // ─── Limits ───────────────────────────────────────────────────────────────
  int get dailyProposalLimit;
  /// This member's contact credits each month: the Premium allowance while Premium.
  int get monthlyCredits;

  /// What a free and a Premium member get each month, for the plans table.
  int get freeMonthlyCredits => monthlyCredits;
  int get premiumMonthlyCredits => monthlyCredits;
  int get decisionsPerDay;
  int get pendingLimit;
  bool get requireIdProof;

  /// Whether a live photo is needed before submitting a profile.
  bool get requireLivePhoto;

  /// Whether a verified mobile number is needed before submitting a profile.
  bool get requirePhone;
  bool get graduatesOnly;

  /// The admin setting *Minimum age*.
  int get minAge;

  /// Whether the person [p] is for is old enough to marry. False while the
  /// date of birth is not known.
  bool oldEnough(WardProfile? p) {
    final int? age = p?.age;
    return age != null && age >= minAgeFor(p!.gender, floor: minAge);
  }

  /// Says how old a bride and a groom must be.
  String get ageRule => trArgs('For nikah, a bride must be at least {bride} years old and a groom at least {groom}.', <String, Object>{
        'bride': minAgeFor(Gender.female, floor: minAge),
        'groom': minAgeFor(Gender.male, floor: minAge),
      });
  bool get isPremium;
  DateTime? get premiumUntil;
  int get proposalsSentToday;
  int get proposalsLeft;
  int get contactCredits;
  int? get freeProfilesLeft;
  bool get reachedProfileLimit;
  int get freeProfileAllowance;

  /// `day`, `month` or `total`: when [freeProfileAllowance] starts again.
  String get freeProfileWindow => 'total';

  // ─── Draft and verification ───────────────────────────────────────────────
  WardProfile? get profile;
  void updateProfile(WardProfile Function(WardProfile) mutate);
  Future<void> saveDraft(WardProfile next);
  Future<String> uploadPhoto(String localPath, {void Function(double)? onProgress});
  List<String> get rejectedPhotos => const <String>[];
  Future<String> photoSource(String stored);
  Future<void> removePhoto(String stored);
  Future<void> submitProfile();
  /// Sends the saved draft for review. Completes when the server has it.
  Future<void> submitEdits();
  void updatePrivacy({
    String? photoPrivacy,
    bool? showCaste,
    bool? allowFamilyShare,
    bool? nearbyOptIn,
    bool? allowContactRequests,
    bool? showOnline,
  });
  /// Who the member is looking for. Completes when the server has it.
  Future<void> updatePartnerPrefs(PartnerPrefs prefs);

  /// The app is in use. A live member tells the server, at most every minute
  /// and a half, so others see them as live while it lasts.
  Future<void> markActive() async {}
  bool get isPaused => false;
  Future<void> setPaused(bool paused) async {}
  Future<List<BlockedMember>> blockedMembers() async => const <BlockedMember>[];
  Future<void> unblockProfile(String id) async {}

  /// The member's own data as one JSON document.
  Future<String> exportData();

  /// For a family-made profile: the code the person enters on their phone.
  String get subjectCode => '';
  bool get subjectConfirmed => false;
  bool get isSubjectOfProfile => false;
  Future<void> confirmSubject(String code, {required bool agree}) async {}
  Future<void> withdrawSubject() async {}
  List<VerificationDoc> get verificationDocs;
  bool get isVerifiedMember;
  int get verificationProgress;
  Future<void> uploadVerificationDoc(String docId, List<String> localPaths,
      {LiveCapture? capture, void Function(double)? onProgress});

  // ─── Discovery ────────────────────────────────────────────────────────────
  List<MatchProfile> get directory;

  /// How many people Today would show for [filters]. The demo counts its own list.
  Future<IntroductionCount> countIntroductions(MatchFilters filters) async =>
      IntroductionCount(directory.where(filters.acceptsProfile).length);
  MatchProfile profileById(String id);
  Future<void> loadFullProfile(String id) async {}
  List<MatchProfile> get discoveredProfiles;
  MatchFilters get filters;
  void setFilters(MatchFilters next);
  bool get isLoadingIntroductions;
  String? get introductionsError;
  Future<void> refreshIntroductions({bool keepDeck = false});
  Future<void> loadMoreIntroductions();
  void markProfileViewed(String id);
  void markIncompatible(String matchId);
  List<MatchProfile> get bookmarkedProfiles;
  bool get isLoadingBookmarks;
  bool isBookmarked(String id);
  Future<void> loadBookmarks();
  Future<void> setBookmark(String id, {required bool saved});

  /// One page of search results.
  Future<IntroductionPage> searchProfiles({required String query, required bool nearby, String? cursor});

  // ─── Proposals and contact ────────────────────────────────────────────────
  Proposal? incomingProposal(String matchId);
  Proposal? outgoingProposal(String matchId);
  bool hasProposed(String matchId);
  List<Proposal> get sentProposals;
  List<Proposal> get pendingIncomingProposals;
  int get pendingRequestCount;
  bool sendProposal(String matchId);
  bool acceptProposal(String matchId);
  bool declineProposal(String matchId);
  Future<bool> withdrawProposal(String matchId);
  bool contactRequested(String matchId);
  bool isContactShared(String matchId);
  bool requestContact(String matchId);
  List<MatchProfile> get incomingContactRequests;
  Future<void> respondContact(String matchId, {required bool accept});
  String sharedPhone(String matchId);

  // ─── Matches and chat ─────────────────────────────────────────────────────
  bool isApproved(String matchId);
  List<MatchProfile> get chatMatches;
  List<MatchProfile> get sharedContactProfiles;
  List<String> get chatThreadIds;
  List<ChatMessage> messages(String matchId);
  String lastMessagePreview(String matchId);

  /// When the last message of a conversation was sent, for the list of chats.
  DateTime? lastMessageAt(String matchId) => messages(matchId).lastOrNull?.createdAt;

  /// Whether the other person read it. Null when they wrote it themselves.
  bool? lastMessageSeen(String matchId) => null;
  int unreadCount(String matchId);
  int get totalUnread;
  void markThreadRead(String matchId);
  void sendMessage(String matchId, String text);
  void unmatch(String matchId);
  bool isBlocked(String matchId);

  // ─── The chat limit ───────────────────────────────────────────────────────
  /// Conversations a member may have open at once (set in admin).
  int get chatLimit => 4;

  /// Places in use: open chats, and accepted matches waiting on the other side.
  int get chatRoomUsed => chatRoomHolders.length;
  bool get chatLimitReached => chatRoomUsed >= chatLimit;

  /// Who holds a place, so the member can choose whom to end.
  List<MatchProfile> get chatRoomHolders => chatMatches;

  /// Accepted matches waiting for this member to end another conversation.
  List<MatchProfile> get waitingForMyRoom => const <MatchProfile>[];
  DateTime? chatWaitUntil(String matchId) => null;

  /// The match is accepted, and opens once the other member makes room.
  bool isWaitingForTheirRoom(String matchId) => false;

  /// Why the chat with [matchId] is not open, if it is not.
  ChatEnd? chatEnd(String matchId) => null;

  /// Whose wali the open chat with [matchId] still waits for, if it does.
  WaliWait? waliWait(String matchId) => null;

  /// Both complete only once the server has accepted the action.
  Future<void> blockProfile(String matchId);
  Future<void> reportProfile(String matchId, String reason, {String details = '', String context = 'profile'});

  /// Conversations stream only while on screen.
  void openThread(String matchId) {}
  void closeThread() {}
  bool isThreadOpen(String matchId) => isApproved(matchId);
  bool isSeen(String matchId, ChatMessage message) => false;
  void retryMessage(String matchId, String messageId) {}
  Future<void> loadOlderMessages() async {}
  bool get reachedChatStart => true;

  /// Relationships that ended, and contact requests still waiting.
  List<MatchProfile> get closedMatches => const <MatchProfile>[];
  List<MatchProfile> get pendingContacts => const <MatchProfile>[];

  // ─── Nikah Journey ────────────────────────────────────────────────────────
  NikahJourney journey(String matchId);
  Future<void> markFamiliesSpoke(String matchId, {bool spoke = true});

  /// Istikhara and the decision are private. A null decision takes the last one back.
  Future<void> saveIstikhara(String matchId, {bool done = true});
  Future<void> saveDecision(String matchId, JourneyDecision? decision);
  Future<Map<String, String>> myAnswers(String matchId);
  Future<Map<String, String>?> theirAnswers(String matchId);
  Future<void> saveAnswers(String matchId, Map<String, String> answers);

  // ─── Family and invites ───────────────────────────────────────────────────
  FamilyState get family;
  FamilyState? get guardianView;
  bool get isGuardian;
  FamilyAdmin get familyAdmin => const FamilyAdmin();
  Future<String> createFamilyInvite({
    required String name,
    required String relationship,
    required String phone,
    required List<String> permissions,
  });
  Future<void> joinFamily(String code);
  Future<void> rejectFamilyInvite(String code) async {}
  Future<void> cancelFamilyInvite(String id) async {}
  Future<String> resendFamilyInvite(String id) async => '';
  Future<void> updateGuardianPermissions(String guardian, List<String> permissions) async {}
  Future<FamilyOverview?> familyOverview() async => null;
  Future<void> answerForMember(String from, {required bool accept}) async {}

  /// For a guardian with chat access: the member's open chats, one chat, and writing in it.
  Future<List<FamilyChat>> familyChats() async => const <FamilyChat>[];
  Future<List<FamilyChatMessage>> familyMessages(String other, {DateTime? before}) async =>
      const <FamilyChatMessage>[];
  Future<void> familySendMessage(String other, String text) async {}

  /// For someone in a chat: the family members on either side who can read it.
  Future<ChatReaders> chatReaders(String other) async => const ChatReaders();

  /// The member's guardians who can read and write in their chats.
  List<FamilyMember> get chatWalis =>
      familyAdmin.members.where((FamilyMember m) => m.permissions.contains('read_chats')).toList();

  /// A wali invited to be in the chats who has not entered the code yet.
  FamilyInvitation? get invitedWali => familyAdmin.invitations
      .where((FamilyInvitation i) =>
          i.isUsable && i.permissions.contains('read_chats') && waliRelationships.contains(i.relationship))
      .firstOrNull;

  String get _waliChoiceKey => 'bk_wali_choice_$uid';

  /// Whether the member has said how they want this chat: with a wali, or
  /// without one. Kept on this phone; the other person is never told.
  bool waliChoiceMade(String matchId) =>
      chatWalis.isNotEmpty || (prefs.getStringList(_waliChoiceKey) ?? const <String>[]).contains(matchId);

  void rememberWaliChoice(String matchId) {
    unawaited(prefs.setStringList(
        _waliChoiceKey, <String>{...prefs.getStringList(_waliChoiceKey) ?? const <String>[], matchId}.toList()));
    notifyListeners();
  }

  Future<void> removeGuardian(String guardian);

  /// A family member leaves the circle they joined.
  Future<void> leaveFamily() async {}
  Future<void> shareWithFamily(String profileId);
  void giveFamilyOpinion(String profileId, String opinion);
  Future<InviteInfo> inviteInfo();

  // ─── Notifications and settings ───────────────────────────────────────────
  List<NotificationItem> get notifications;
  int get unreadNotificationCount;
  void markNotificationRead(String id);
  void markAllNotificationsRead();
  bool get showArabic;
  void setShowArabic(bool value);

  // ─── Purchases ────────────────────────────────────────────────────────────
  /// Grants nothing locally: entitlements come from the server only.
  Future<void> validatePurchase({
    required String productId,
    required String platform,
    required String token,
  });
  /// Feature switches the team controls from admin Settings.
  bool get nearbyEnabled => true;
  bool get invitesEnabled => true;

  Set<String> get subscriptionProductIds => const AppLimits().subscriptionIds;
  Set<String> get creditProductIds => const AppLimits().creditIds;

  /// One-off boosts by product id, with the kind of limit each one raises.
  Map<String, String> get boostProductKinds => const AppLimits().boostKinds;

  /// Bought and earned contact credits still unspent, within [contactCredits].
  int get purchasedCredits => 0;

  /// Balances and the history of every credit. Without a server, only the
  /// balances this device knows.
  Future<WalletSummary> walletHistory() async {
    final int wallet = purchasedCredits;
    final int monthlyLeft = (contactCredits - wallet).clamp(0, monthlyCredits);
    return WalletSummary(
      premium: isPremium,
      allowance: monthlyCredits,
      freeAllowance: freeMonthlyCredits,
      premiumAllowance: premiumMonthlyCredits,
      monthlyUsed: monthlyCredits - monthlyLeft,
      wallet: wallet,
    );
  }

  // ─── Personality quiz ─────────────────────────────────────────────────────
  /// The member's own quiz result, once taken.
  Personality? get personality => null;

  /// Saves the quiz answers and returns the result. Taking it again replaces it.
  Future<Personality> savePersonality(List<int> answers);

  /// A free member has as many unanswered proposals as they may have.
  bool get pendingLimitReached => false;
  List<PurchaseRecord> get purchases => const <PurchaseRecord>[];

  /// Whether a member wants push for a category. Everything starts on.
  bool wantsNotification(String category) => true;
  void setWantsNotification(String category, bool on) {}

  // ─── Demo-only surfaces ───────────────────────────────────────────────────
  // Guardian portal, meetings and the local timeline have no server support.
  // `AppConfig.guardianFeatures` keeps them out of production, where these
  // members stay inert so no seeded person can ever appear.
  Guardian get guardian => Guardian.none;
  void updateGuardian(Guardian next) {}
  void setOnboardingGuardian(Guardian next) {}
  void verifyGuardianSms() {}
  bool privacy(String key) => false;
  void togglePrivacy(String key, bool value) {}

  // ─── Looking around before a profile ──────────────────────────────────────
  /// Signed in, with name, email and who they look for given, but no profile
  /// yet: they may look around, and any real action asks them to make one.
  bool get isExplorer =>
      isSignedIn && !isLoggedIn && reviewStage == ReviewStage.draft && (profile?.quickStart ?? false);

  static const String _intentKey = 'pending_intent';

  /// What the member tried to do before they had a profile, offered again once they do.
  PendingIntent? get pendingIntent {
    final String? raw = prefs.getString(_intentKey);
    if (raw == null) return null;
    try {
      final Map<String, dynamic> j = jsonDecode(raw) as Map<String, dynamic>;
      return PendingIntent(j['profileId'] as String, j['name'] as String? ?? '');
    } on Object {
      return null;
    }
  }

  Future<void> rememberIntent(PendingIntent intent) =>
      prefs.setString(_intentKey, jsonEncode(<String, String>{'profileId': intent.profileId, 'name': intent.name}));

  Future<void> clearIntent() => prefs.remove(_intentKey);

  // ─── Ask a scholar ────────────────────────────────────────────────────────
  // Screens call these and show their own loading and errors. A failure
  // throws [BackendException] with words fit for the member.

  /// Answered questions asked in public, newest first.
  Future<List<QaItem>> qaList({String? madhab, String? category, String query = ''}) async => const <QaItem>[];

  /// One question: answered and public, or the member's own.
  Future<QaItem> qaGet(String id) async =>
      throw const BackendException('This question is not available.', code: 'not-found');

  /// The member's own questions, newest first.
  Future<List<QaItem>> qaMine() async => const <QaItem>[];

  /// Sends a question for the team to check. Returns its id.
  Future<String> qaAsk({
    required String category,
    required String madhab,
    required String text,
    required bool public,
  }) async =>
      throw const BackendException('Please try again.');

  /// Marks an answer helpful, or takes the mark back. Returns the new count.
  Future<int> qaHelpful(String id, {required bool on}) async => 0;
  Future<void> qaReport(String id, String reason) async {}

  /// The scholars, legal experts and relationship advisors who answer, by name.
  Future<List<QaExpert>> qaExperts() async => const <QaExpert>[];

  /// One of them, with their page and latest public answers.
  Future<QaExpert> qaExpert(String id) async =>
      throw const BackendException('This page is not available any more.', code: 'not-found');

  // ─── The desk of someone who answers ──────────────────────────────────────
  /// Null while it loads, or when it could not: see [expertDeskError]. Changes
  /// [StoreArea.expert].
  ExpertDesk? get expertDesk => null;
  String? get expertDeskError => null;
  Future<void> refreshExpertDesk() async {}

  /// Takes a question so nobody else writes the same answer, or gives it back.
  Future<void> claimQuestion(String id, {bool release = false}) async {}

  /// Sends an answer. True when members can read it at once, without the team.
  Future<bool> answerQuestion(String id, String body, List<QaReference> references) async => false;

  String get _expertWelcomeKey => 'bk_expert_welcome_$uid';

  /// Whether they saw how the desk works. Shown once, before anything else.
  bool get expertWelcomed => prefs.getBool(_expertWelcomeKey) ?? false;

  void finishExpertWelcome() {
    if (expertWelcomed) return;
    unawaited(prefs.setBool(_expertWelcomeKey, true));
    notifyListeners();
  }

  // ─── The page of an agent ─────────────────────────────────────────────────
  /// Null while it loads, or when it could not: see [agentDeskError]. Changes
  /// [StoreArea.agent].
  AgentDesk? get agentDesk => null;
  String? get agentDeskError => null;
  Future<void> refreshAgentDesk() async {}
  Future<void> addAgentPerson(NewAgentPerson person) async {}

  /// Takes out someone who has not said yes yet.
  Future<void> removeAgentPerson(String id) async {}

  /// How many proposals and matches they have, or null when they do not show it.
  Future<AgentCounts?> agentCounts(String id) async => null;

  /// Yes or no to the agent who added this person. After a yes the steps of a
  /// new member begin with what the agent wrote, and each can be changed.
  Future<void> answerAgentOffer({required bool agree, bool counts = false}) async {}
  Future<void> setAgentShare(AgentShare share) async {}

  // ─── The Team page ────────────────────────────────────────────────────────
  /// Asks for the phone's lock before the page opens.
  final TeamLock teamLock = TeamLock();

  /// What waits for the team. Null while it loads, or when it could not: see
  /// [teamError]. Changes [StoreArea.team].
  TeamInbox? get teamInbox => null;
  String? get teamError => null;
  Future<void> refreshTeam() async {}

  /// Runs one decision on the server, and loads the list again.
  Future<void> teamDecide(Future<void> Function(Backend server) decision) async {}

  static const String _qaMadhabKey = 'bk_qa_madhab';

  /// The madhab the member chose last time they asked. Hanafi at first.
  String get qaMadhab {
    final String? saved = prefs.getString(_qaMadhabKey);
    return qaMadhabs.contains(saved) ? saved! : 'hanafi';
  }

  Future<void> rememberQaMadhab(String madhab) => prefs.setString(_qaMadhabKey, madhab);

  // ─── Chat with the team ───────────────────────────────────────────────────
  /// Replies from the MyQalb team the member has not read. Changes [StoreArea.inbox].
  int get supportUnread => 0;

  /// The chat with the team, while it is on screen.
  Stream<List<SupportMessage>> supportMessages() => Stream<List<SupportMessage>>.value(const <SupportMessage>[]);
  Future<void> supportSend(String text) async {}
  void markSupportRead() {}

  // ─── Profile visitors ─────────────────────────────────────────────────────
  /// Who visited the member's profile, as the server allows them to see it.
  VisitorsPage get visitors => const VisitorsPage();
  bool get visitorsLoading => false;
  bool get visitorsLoaded => false;
  String? get visitorsError => null;

  /// Visits since the member last opened Activity, for the tab badge.
  int get newVisitorCount => 0;
  Future<void> refreshVisitors() async {}
  Future<void> markVisitorsSeen() async {}

  /// Opening a full profile counts as a visit, unless the member browses privately.
  void recordVisit(String profileId) {}

  /// The member's visits are not recorded, and they do not see their visitors.
  bool get browsePrivately => false;
  Future<void> setBrowsePrivately(bool on) async {}
  List<ActivityLogEntry> get activityLog => const <ActivityLogEntry>[];
  List<MeetingRequest> get meetings => const <MeetingRequest>[];
  MeetingRequest? get nextMeeting => null;
  void scheduleMeeting(MeetingRequest request) {}

  /// Meeting times with a matched member. The server decides who may answer.
  Stream<List<MeetingSlot>> watchMeetings(String otherId) =>
      const Stream<List<MeetingSlot>>.empty();
  Future<void> proposeMeeting(
    String otherId, {
    required DateTime at,
    required MeetingFormat format,
    String notes = '',
  }) async {}
  Future<void> respondMeeting(
    String otherId,
    String meetingId,
    String action, {
    DateTime? at,
    MeetingFormat? format,
    String notes = '',
  }) async {}
  bool get pushEnabled => true;
  void setPushEnabled(bool value) {}
  bool get emailDigest => false;
  void setEmailDigest(bool value) {}

  /// Redraws after a change saved outside the store, such as app lock.
  void settingsChanged() => notifyListeners();

  // ─── Formatting helpers shared with screens ───────────────────────────────
  static String privacyLabel(String key) => switch (key) {
        'blurPhotos' => 'Photo modesty blur',
        'readReceipts' => 'Read receipts for matches',
        'activityAlerts' => 'Guardian activity alerts',
        'chatChaperone' => 'Chaperoned chat audit',
        'hideFromNonVerified' => 'Hide me from non-verified members',
        _ => key,
      };

  static String fmtTime(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    final int hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final String suffix = dt.hour >= 12 ? 'PM' : 'AM';
    return '${two(hour)}:${two(dt.minute)} $suffix';
  }

  static String fmtDate(DateTime dt) {
    const List<String> days = <String>[
      'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
    ];
    const List<String> months = <String>[
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${days[dt.weekday - 1]}, ${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }
}

/// A proposal someone wanted to send before they had a profile.
class PendingIntent {
  const PendingIntent(this.profileId, this.name);
  final String profileId;
  final String name;
}
