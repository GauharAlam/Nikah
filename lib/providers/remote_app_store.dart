import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../data/backend.dart';
import '../features/discovery/discovery_controller.dart';
import '../features/agent/agent_controller.dart';
import '../features/expert/expert_controller.dart';
import '../features/family/family_controller.dart';
import '../features/messaging/chat_controller.dart';
import '../features/notifications/notifications_controller.dart';
import '../features/profiles/profile_controller.dart';
import '../features/proposals/connections_controller.dart';
import '../features/session/session_controller.dart';
import '../features/settings/settings_controller.dart';
import '../features/support/support_controller.dart';
import '../features/team/team_controller.dart';
import '../features/visitors/visitors_controller.dart';
import '../l10n/app_strings.dart';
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
import '../models/wali.dart';
import '../models/wallet.dart';
import '../models/ward_profile.dart';
import '../services/live_capture.dart';
import '../services/photo_store.dart';
import 'app_store.dart';

/// Production [AppStore]. Owns the feature controllers, starts and stops them
/// with the auth session, and forwards screen calls to them. The server stays
/// the only source of truth: mutations go out, results return through streams.
class RemoteAppStore extends AppStore {
  RemoteAppStore(super.prefs, this._backend) {
    session = SessionController(_backend, _report, prefs);
    drafts = ProfileController(_backend, _report, session);
    discovery = DiscoveryController(_backend, _report, session, prefs);
    chat = ChatController(_backend, _report, session, discovery);
    connections = ConnectionsController(_backend, _report, session, discovery, chat);
    circle = FamilyController(_backend, _report, session);
    inbox = NotificationsController(_backend, _report, session);
    supportChat = SupportController(_backend, _report, session);
    settings = SettingsController(prefs);
    visitorsController = VisitorsController(_backend, _report, session, prefs);
    expertDeskController = ExpertController(_backend, _report, session);
    session.addListener(expertDeskController.sync);
    inbox.addListener(() => expertDeskController.onNotifications(inbox.items));
    agentController = AgentController(_backend, _report, session);
    session.addListener(agentController.sync);
    inbox.addListener(() => agentController.onNotifications(inbox.items));
    teamController = TeamController(_backend, _report, session);
    session.addListener(teamController.sync);
    inbox.addListener(() => teamController.onNotifications(inbox.items));
    discovery.canPreview = () => isExplorer;
    session.onFamilyLink = circle.link;
    <StoreArea, Listenable>{
      StoreArea.session: session,
      StoreArea.profile: drafts,
      StoreArea.discovery: discovery,
      StoreArea.chat: chat,
      StoreArea.connections: connections,
      StoreArea.family: circle,
      StoreArea.inbox: inbox,
      StoreArea.settings: settings,
      StoreArea.visitors: visitorsController,
      StoreArea.expert: expertDeskController,
      StoreArea.agent: agentController,
      StoreArea.team: teamController,
    }.forEach((StoreArea area, Listenable controller) {
      controller.addListener(() => _areaChanged(area));
    });
    // Replies from the team sit with the other alerts.
    supportChat.addListener(() => _areaChanged(StoreArea.inbox));
    _authSub = _backend.authChanges.listen(_onAuth, onError: (Object _) {
      session.failStart('We could not check your sign-in. Please try again.');
    });
  }

  final Backend _backend;
  StreamSubscription<AuthUser?>? _authSub;

  late final SessionController session;
  late final ProfileController drafts;
  late final DiscoveryController discovery;
  late final ChatController chat;
  late final ConnectionsController connections;
  late final FamilyController circle;
  late final NotificationsController inbox;
  late final SupportController supportChat;
  late final SettingsController settings;
  late final VisitorsController visitorsController;
  late final ExpertController expertDeskController;
  late final AgentController agentController;
  late final TeamController teamController;

  final Map<StoreArea, int> _revisions = <StoreArea, int>{};
  int _storeWide = 0;
  bool _relaying = false;

  /// One controller changed: only screens watching its area rebuild.
  void _areaChanged(StoreArea area) {
    _revisions[area] = (_revisions[area] ?? 0) + 1;
    _relaying = true;
    notifyListeners();
    _relaying = false;
  }

  @override
  int revision(StoreArea area) => (_revisions[area] ?? 0) + _storeWide;

  /// A change made on the store itself, such as the language, reaches everyone.
  @override
  void notifyListeners() {
    if (!_relaying) _storeWide++;
    super.notifyListeners();
  }

  /// Pushes follow the app's language, so the server is told when it changes.
  @override
  void setLanguage(AppLanguage next) {
    super.setLanguage(next);
    if (session.user != null) {
      _send(() => _backend.setNotificationLanguage(session.uid, next.wire));
    }
  }

  void _report(Object error) {
    errors.value = error is BackendException
        ? error.message
        : 'Something went wrong. Please try again.';
  }

  /// Runs a server call; failures surface through [errors].
  void _send(Future<void> Function() call) {
    unawaited(() async {
      try {
        await call();
      } on Object catch (e) {
        _report(e);
      }
    }());
  }

  Future<void> _stopAll() async {
    await session.stop();
    await drafts.stop();
    await discovery.stop();
    await chat.stop();
    await connections.stop();
    await circle.stop();
    await inbox.stop();
    await supportChat.stop();
    await visitorsController.stop();
    await expertDeskController.stop();
    await agentController.stop();
    await teamController.stop();
    teamLock.close();
  }

  Future<void> _onAuth(AuthUser? user) async {
    if (user != null && user.uid == session.uid) {
      if ((session.user?.mustProveEmail ?? false) && !user.mustProveEmail) {
        // They opened the link: now there is something to load.
        session.begin(user);
        await _startSession(user);
        return;
      }
      final bool newNumber = user.phone.isNotEmpty && (session.user?.phone ?? '').isEmpty;
      if (session.refresh(user)) unawaited(discovery.refresh());
      // They joined with Google and added their number only now: an agent, or
      // the team, may have written that number.
      if (newNumber && !session.isRestoring) unawaited(_takeUpInvites());
      _lookForInvites(user);
      return;
    }
    _existing = null;
    _askedInvites = null;
    await _stopAll();
    if (user == null) {
      session.signedOut();
      return;
    }
    session.begin(user);
    if (user.mustProveEmail) {
      // The server would refuse every read.
      session.restored();
      return;
    }
    await _startSession(user);
  }

  Future<void> _startSession(AuthUser user) async {
    if (!await drafts.loadDraft(user)) {
      session.failStart('We could not load your profile. Check your connection and try again.');
      return;
    }
    final String uid = user.uid;
    session.start(uid);
    session.followPurchases(uid);
    circle.start(uid);
    discovery.start();
    connections.start(uid);
    chat.start(uid);
    inbox.start(uid);
    supportChat.start(uid);
    drafts.start(uid);
    _send(() => _backend.registerPushToken(uid));
    _send(() => _backend.setNotificationLanguage(uid, language.wire));
    if (user.isApproved) {
      _send(_backend.touchActive);
      unawaited(visitorsController.refresh());
    }
    final bool started = drafts.profile?.quickStart ?? false;
    if (started) {
      _lookForInvites(user);
    } else if (!user.isExpert && !user.isReviewer && !user.isAgent && (user.emailProved || user.phone.isNotEmpty)) {
      await _takeUpInvites();
      // They may have signed out meanwhile.
      if (session.uid != uid) return;
    }
    _looking = !started && !session.isExpert && !session.isReviewer && !session.isAgent && user.email.isNotEmpty;
    session.restored();
    if (_looking) unawaited(_lookForExistingAccount(user.uid));
  }

  /// Someone new may be a scholar, lawyer or advisor, or on the MyQalb team, all
  /// added by email, or an agent, added by number. Or an agent added them. Asked before anything opens, so they never see the steps of
  /// a member. A slow or failed answer only means their page opens a little later.
  Future<bool> _takeUpInvites() async {
    final String uid = session.uid;
    try {
      final TakenInvites got = await _backend.takeUpInvites().timeout(const Duration(seconds: 8));
      final bool news = (got.expert && !session.isExpert) || (got.team != 'none' && got.team != session.teamRole) || (got.agent && !session.isAgent);
      if (session.uid == uid && got.offer != null) session.offered(got.offer);
      if (!news) return true;
      // The server goes by the sign-in, which does not say it yet.
      await _backend.refreshClaims();
      if (session.uid == uid) session.joined(expert: got.expert, team: got.team, agent: got.agent);
      return true;
    } on Object {
      // Their account says so too, once it is done.
      return false;
    }
  }

  /// A member may be invited as well, before their email was proved here. Asked
  /// once for each proved email on this phone, while the app is already open.
  void _lookForInvites(AuthUser user) {
    if (!user.emailProved || user.email.isEmpty || (user.isExpert && user.isReviewer)) return;
    if (!(drafts.profile?.quickStart ?? false)) return;
    final String key = 'bk_invites_${user.uid}';
    if (_askedInvites == user.email || prefs.getString(key) == user.email) return;
    _askedInvites = user.email;
    unawaited(() async {
      if (await _takeUpInvites()) await prefs.setString(key, user.email);
    }());
  }

  String? _askedInvites;

  ExistingAccount? _existing;

  /// While [_existing] is being looked for.
  bool _looking = false;

  @override
  ExistingAccount? get existingAccount => _existing;

  /// A new account with a Google email may be a second one by mistake: the
  /// person made theirs with a mobile number and gave this email on it.
  Future<void> _lookForExistingAccount(String uid) async {
    try {
      final ExistingAccount? found = await _backend.findMyAccount();
      if (session.uid == uid) _existing = found;
    } on Object {
      // Only a help: without it they simply carry on with a new account.
    } finally {
      if (session.uid == uid) {
        _looking = false;
        _areaChanged(StoreArea.session);
      }
    }
  }

  @override
  Future<void> useExistingAccount() async {
    final ExistingAccount? found = _existing;
    if (found == null) return;
    await _backend.leaveForExistingAccount(found);
    _existing = null;
    // The sign-out reaches the store a moment later; the next screen needs it.
    for (int i = 0; i < 100 && session.isSignedIn; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    if (!found.byPhone) await _backend.signInWithGoogle();
  }

  // ─── Session ──────────────────────────────────────────────────────────────
  @override
  Backend get backend => _backend;
  @override
  String get uid => session.uid;
  @override
  bool get isRestoring => session.isRestoring;
  @override
  bool get isSignedIn => session.isSignedIn;
  @override
  bool get isLoggedIn => session.isActive;
  @override
  bool get isReviewer => session.isReviewer;
  @override
  bool get isAdmin => session.isAdmin;
  @override
  bool get isExpert => session.isExpert;
  @override
  bool get isAgent => session.isAgent;
  @override
  AgentOffer? get agentOffer => session.agentOffer;
  @override
  AgentLink? get agentLink => session.account.agentLink;
  @override
  bool get hasMemberProfile => (drafts.profile?.quickStart ?? false) || session.reviewStage != ReviewStage.draft;
  @override
  ReviewStage get reviewStage => session.reviewStage;
  @override
  String get rejectionReason => session.account.rejectionReason;
  @override
  bool get pledgeAccepted => session.pledgeAccepted;
  @override
  void acceptPledge() => session.acceptPledge();
  @override
  String get verifiedPhone => session.user?.phone ?? '';
  @override
  String? get startupError => session.startupError;
  @override
  void retryStartup() {
    final AuthUser? user = session.user;
    if (user == null) return;
    session.clearStartupError();
    unawaited(_startSession(user));
  }

  @override
  Future<String?> sendOtp(String e164Phone) => _backend.sendOtp(e164Phone);
  @override
  Future<void> confirmOtp(String verificationId, String code) =>
      _backend.confirmOtp(verificationId, code);
  @override
  Future<void> signInWithGoogle() => _backend.signInWithGoogle();
  @override
  Future<void> signInWithEmail(String email, String password) => _backend.signInWithEmail(email, password);
  @override
  Future<void> joinWithEmail(String email, String password) => _backend.joinWithEmail(email, password);
  @override
  Future<void> sendPasswordLink(String email) => _backend.sendPasswordLink(email);

  @override
  LoginStep get loginStep {
    final AuthUser? user = session.user;
    if (user == null) return LoginStep.none;
    if (user.mustProveEmail) return LoginStep.proveEmail;
    // An agent signs in with the number the team added. A password is optional.
    if (!session.limits.requirePassword || user.hasPassword || isAgent) return LoginStep.none;
    // A second account made by mistake is left behind, so it needs no password.
    // They choose at quick start.
    final bool started = drafts.profile?.quickStart ?? false;
    if (!started && (_looking || _existing != null)) return LoginStep.none;
    return LoginStep.setPassword;
  }

  @override
  String get loginEmail => (session.user?.emailProved ?? false) ? session.user!.email : '';
  @override
  String get unprovedEmail => (session.user?.mustProveEmail ?? false) ? session.user!.email : '';
  @override
  bool get hasPassword => session.user?.hasPassword ?? false;
  @override
  Future<void> sendEmailProof() => _backend.sendEmailProof();
  @override
  Future<bool> checkEmailProof() => _backend.checkEmailProof();
  @override
  Future<bool> sendLoginEmailLink(String email) => _backend.sendLoginEmailLink(email);
  @override
  Future<bool> setLoginPassword(String password) => _backend.setLoginPassword(password);
  @override
  void signOut() => _send(() async {
        await _backend.signOut();
        await PhotoStore.forgetAll();
      });
  @override
  void enterOnboarding() {}

  @override
  Future<void> deleteAccount() async {
    await _backend.deleteAccount();
    await prefs.clear();
    await PhotoStore.forgetAll();
  }

  // ─── Limits ───────────────────────────────────────────────────────────────
  @override
  int get dailyProposalLimit => connections.dailyProposalLimit;
  @override
  int get monthlyCredits => session.limits.monthlyAllowance(premium: session.isPremium);
  @override
  int get freeMonthlyCredits => session.limits.monthlyContactCredits;
  @override
  int get premiumMonthlyCredits => session.limits.monthlyAllowance(premium: true);
  @override
  int get decisionsPerDay => session.limits.decisionsPerDay;
  @override
  int get pendingLimit => connections.pendingLimit;
  @override
  bool get requireIdProof => session.limits.requireIdProof;
  @override
  bool get requireLivePhoto => session.limits.requireLivePhoto;

  @override
  bool get requirePhone => session.limits.requirePhone;
  @override
  bool get graduatesOnly => session.limits.graduatesOnly;
  @override
  int get minAge => session.limits.minAge;
  @override
  bool get isPremium => session.isPremium;
  @override
  DateTime? get premiumUntil => session.account.premiumUntil;
  @override
  int get proposalsSentToday => session.account.proposalsSentToday;
  @override
  int get proposalsLeft => connections.proposalsLeft;
  @override
  int get contactCredits => connections.contactCredits;
  @override
  int? get freeProfilesLeft => discovery.freeLeft;
  @override
  bool get reachedProfileLimit => discovery.limitReached;
  @override
  int get freeProfileAllowance => discovery.freeLimit;
  @override
  String get freeProfileWindow => session.limits.freeProfileWindow;

  // ─── Draft and verification ───────────────────────────────────────────────
  @override
  WardProfile? get profile => drafts.profile;
  @override
  void updateProfile(WardProfile Function(WardProfile) mutate) => drafts.updateProfile(mutate);
  @override
  Future<void> saveDraft(WardProfile next) => drafts.saveDraft(next);
  @override
  Future<String> uploadPhoto(String localPath, {void Function(double)? onProgress}) =>
      drafts.uploadPhoto(localPath, onProgress: onProgress);
  @override
  List<String> get rejectedPhotos => session.account.rejectedPhotos;
  @override
  Future<String> photoSource(String stored) => _backend.photoUrl(stored);
  @override
  Future<void> removePhoto(String stored) => drafts.removePhoto(stored);
  @override
  Future<void> submitProfile() => _backend.submitProfile();
  @override
  Future<void> submitEdits() => drafts.submitEdits();
  @override
  void updatePrivacy({
    String? photoPrivacy,
    bool? showCaste,
    bool? allowFamilyShare,
    bool? nearbyOptIn,
    bool? allowContactRequests,
    bool? showOnline,
  }) =>
      drafts.updatePrivacy(
        photoPrivacy: photoPrivacy,
        showCaste: showCaste,
        allowFamilyShare: allowFamilyShare,
        nearbyOptIn: nearbyOptIn,
        allowContactRequests: allowContactRequests,
        showOnline: showOnline,
      );
  DateTime? _lastActive;

  @override
  Future<void> markActive() async {
    if (!session.isActive) return;
    final DateTime now = DateTime.now();
    if (_lastActive != null && now.difference(_lastActive!) < const Duration(seconds: 90)) return;
    _lastActive = now;
    _send(_backend.touchActive);
  }

  @override
  Future<void> updatePartnerPrefs(PartnerPrefs prefs) async {
    await drafts.updatePartnerPrefs(prefs);
    // The deck was chosen with the old preferences.
    if (session.isActive) unawaited(discovery.refresh());
  }
  @override
  bool get isPaused => session.account.paused;
  @override
  Future<void> setPaused(bool paused) => _backend.setPaused(paused);
  @override
  Future<List<BlockedMember>> blockedMembers() => _backend.listBlocks();
  @override
  Future<void> unblockProfile(String id) => _backend.unblockProfile(id);
  @override
  Future<String> exportData() async =>
      const JsonEncoder.withIndent('  ').convert(await _backend.exportMyData());
  @override
  String get subjectCode => session.account.subjectCode;
  @override
  bool get subjectConfirmed => session.account.subjectConfirmed;
  @override
  bool get isSubjectOfProfile => session.account.subjectOf != null;
  @override
  Future<void> confirmSubject(String code, {required bool agree}) =>
      _backend.confirmSubject(code, agree: agree);
  @override
  Future<void> withdrawSubject() => _backend.withdrawSubject();
  @override
  List<VerificationDoc> get verificationDocs => drafts.documents;
  @override
  bool get isVerifiedMember => drafts.isVerified;
  @override
  int get verificationProgress => drafts.verificationProgress;
  @override
  Future<void> uploadVerificationDoc(String docId, List<String> localPaths,
          {LiveCapture? capture, void Function(double)? onProgress}) =>
      drafts.uploadVerificationDoc(docId, localPaths, capture: capture, onProgress: onProgress);

  // ─── Discovery ────────────────────────────────────────────────────────────
  @override
  List<MatchProfile> get directory => discovery.directory;
  @override
  Future<IntroductionCount> countIntroductions(MatchFilters filters) => _backend.countIntroductions(filters);
  @override
  MatchProfile profileById(String id) => discovery.profileById(id);
  @override
  Future<void> loadFullProfile(String id) => discovery.loadFull(id);
  @override
  List<MatchProfile> get discoveredProfiles => discovery.introductions;
  @override
  MatchFilters get filters => discovery.filters;
  @override
  void setFilters(MatchFilters next) => discovery.setFilters(next);
  @override
  bool get isLoadingIntroductions => discovery.isLoading;
  @override
  String? get introductionsError => discovery.error;
  @override
  Future<void> refreshIntroductions({bool keepDeck = false}) =>
      discovery.refresh(keepDeck: keepDeck);
  @override
  Future<void> loadMoreIntroductions() => discovery.loadMore();
  @override
  void markProfileViewed(String id) {}
  @override
  void markIncompatible(String matchId) => discovery.markIncompatible(matchId);
  @override
  List<MatchProfile> get bookmarkedProfiles => discovery.bookmarked;
  @override
  bool get isLoadingBookmarks => discovery.isLoadingBookmarks;
  @override
  bool isBookmarked(String id) => discovery.isBookmarked(id);
  @override
  Future<void> loadBookmarks() => discovery.loadBookmarks();
  @override
  Future<void> setBookmark(String id, {required bool saved}) =>
      discovery.setBookmark(id, saved: saved);
  @override
  Future<IntroductionPage> searchProfiles({required String query, required bool nearby, String? cursor}) =>
      discovery.search(query: query, nearby: nearby, cursor: cursor);

  // ─── Proposals and contact ────────────────────────────────────────────────
  @override
  Proposal? incomingProposal(String matchId) => connections.incoming(matchId);
  @override
  Proposal? outgoingProposal(String matchId) => connections.outgoing(matchId);
  @override
  bool hasProposed(String matchId) => connections.hasProposed(matchId);
  @override
  List<Proposal> get sentProposals => connections.sent;
  @override
  List<Proposal> get pendingIncomingProposals => connections.pendingIncoming;
  @override
  int get pendingRequestCount => connections.pendingIncoming.length;
  @override
  bool sendProposal(String matchId) => connections.sendProposal(matchId);
  @override
  bool acceptProposal(String matchId) => connections.accept(matchId);
  @override
  bool declineProposal(String matchId) => connections.decline(matchId);
  @override
  Future<bool> withdrawProposal(String matchId) => connections.withdraw(matchId);
  @override
  bool contactRequested(String matchId) => connections.contactRequested(matchId);
  @override
  bool isContactShared(String matchId) => connections.isContactShared(matchId);
  @override
  bool requestContact(String matchId) => connections.requestContact(matchId);
  @override
  List<MatchProfile> get incomingContactRequests => connections.incomingContactRequests;
  @override
  Future<void> respondContact(String matchId, {required bool accept}) =>
      connections.respondContact(matchId, accept: accept);
  @override
  String sharedPhone(String matchId) => connections.sharedPhone(matchId);

  // ─── Matches and chat ─────────────────────────────────────────────────────
  @override
  bool isApproved(String matchId) => chat.isMatched(matchId);
  @override
  List<MatchProfile> get chatMatches => connections.chatMatches;
  @override
  List<MatchProfile> get sharedContactProfiles => connections.sharedContactProfiles;
  @override
  List<String> get chatThreadIds => chat.threadIds;
  @override
  List<ChatMessage> messages(String matchId) => chat.messages(matchId);
  @override
  String lastMessagePreview(String matchId) => chat.preview(matchId);
  @override
  DateTime? lastMessageAt(String matchId) => chat.lastAt(matchId);
  @override
  bool? lastMessageSeen(String matchId) => chat.lastSeen(matchId);
  @override
  int unreadCount(String matchId) => chat.unreadCount(matchId);
  @override
  int get totalUnread => chat.totalUnread;
  @override
  void markThreadRead(String matchId) => chat.markRead(matchId);
  @override
  void sendMessage(String matchId, String text) => chat.sendMessage(matchId, text);
  @override
  void unmatch(String matchId) => chat.unmatch(matchId);
  @override
  int get chatLimit => connections.chatLimit;
  @override
  int get chatRoomUsed => chat.roomUsed;
  @override
  List<MatchProfile> get chatRoomHolders => chat.roomHolders.map(discovery.profileById).toList();
  @override
  List<MatchProfile> get waitingForMyRoom => chat.waitingForMe.map(discovery.profileById).toList();
  @override
  DateTime? chatWaitUntil(String matchId) => chat.waitUntil(matchId);
  @override
  bool isWaitingForTheirRoom(String matchId) => chat.isWaitingForThem(matchId);
  @override
  ChatEnd? chatEnd(String matchId) => chat.endOf(matchId);
  @override
  WaliWait? waliWait(String matchId) => chat.waliWait(matchId);
  @override
  bool isBlocked(String matchId) => discovery.isBlocked(matchId);
  @override
  Future<void> blockProfile(String matchId) => discovery.block(matchId);
  @override
  Future<void> reportProfile(String matchId, String reason, {String details = '', String context = 'profile'}) =>
      _backend.reportProfile(matchId, reason, details: details, context: context);
  @override
  void openThread(String matchId) => chat.openThread(matchId);
  @override
  void closeThread() => chat.closeThread();
  @override
  bool isThreadOpen(String matchId) => chat.isMatched(matchId);
  @override
  bool isSeen(String matchId, ChatMessage message) => chat.isSeen(matchId, message);
  @override
  void retryMessage(String matchId, String messageId) => chat.retry(matchId, messageId);
  @override
  Future<void> loadOlderMessages() => chat.loadOlder();
  @override
  bool get reachedChatStart => chat.reachedStart;
  @override
  List<MatchProfile> get closedMatches =>
      chat.closedIds.map(discovery.profileById).toList();
  @override
  List<MatchProfile> get pendingContacts => connections.pendingContacts;

  // ─── Nikah Journey ────────────────────────────────────────────────────────
  @override
  NikahJourney journey(String matchId) => chat.journey(matchId);
  @override
  Future<void> markFamiliesSpoke(String matchId, {bool spoke = true}) =>
      chat.markFamiliesSpoke(matchId, spoke: spoke);
  @override
  Future<void> saveIstikhara(String matchId, {bool done = true}) => chat.saveIstikhara(matchId, done: done);
  @override
  Future<void> saveDecision(String matchId, JourneyDecision? decision) => chat.saveDecision(matchId, decision);
  @override
  Future<Map<String, String>> myAnswers(String matchId) => chat.myAnswers(matchId);
  @override
  Future<Map<String, String>?> theirAnswers(String matchId) => chat.theirAnswers(matchId);
  @override
  Future<void> saveAnswers(String matchId, Map<String, String> answers) =>
      chat.saveAnswers(matchId, answers);

  // ─── Family and invites ───────────────────────────────────────────────────
  @override
  FamilyState get family => circle.family;
  @override
  FamilyState? get guardianView => circle.guardianView;
  @override
  bool get isGuardian => session.account.familyOf != null;
  @override
  FamilyAdmin get familyAdmin => circle.admin;
  @override
  Future<String> createFamilyInvite({
    required String name,
    required String relationship,
    required String phone,
    required List<String> permissions,
  }) =>
      circle.createInvite(name: name, relationship: relationship, phone: phone, permissions: permissions);
  @override
  Future<void> joinFamily(String code) => circle.join(code);
  @override
  Future<void> rejectFamilyInvite(String code) => _backend.rejectFamilyInvite(code);
  @override
  Future<void> cancelFamilyInvite(String id) => _backend.cancelFamilyInvite(id);
  @override
  Future<String> resendFamilyInvite(String id) => _backend.resendFamilyInvite(id);
  @override
  Future<void> updateGuardianPermissions(String guardian, List<String> permissions) =>
      _backend.updateGuardianPermissions(guardian, permissions);
  @override
  Future<FamilyOverview?> familyOverview() => circle.overview();
  @override
  Future<void> answerForMember(String from, {required bool accept}) =>
      circle.answerForMember(from, accept: accept);
  @override
  Future<List<FamilyChat>> familyChats() => circle.chats();
  @override
  Future<List<FamilyChatMessage>> familyMessages(String other, {DateTime? before}) =>
      circle.messages(other, before: before);
  @override
  Future<void> familySendMessage(String other, String text) => circle.sendMessage(other, text);
  @override
  Future<ChatReaders> chatReaders(String other) => _backend.chatFamily(other);
  @override
  Future<void> removeGuardian(String guardian) => circle.removeGuardian(guardian);
  @override
  Future<void> leaveFamily() => circle.leave();
  @override
  Future<void> shareWithFamily(String profileId) => circle.share(profileId);
  @override
  void giveFamilyOpinion(String profileId, String opinion) =>
      circle.giveOpinion(profileId, opinion);
  @override
  Future<InviteInfo> inviteInfo() => _backend.getInviteCode();

  // ─── Notifications and settings ───────────────────────────────────────────
  @override
  List<NotificationItem> get notifications => inbox.items;
  @override
  int get unreadNotificationCount => inbox.unreadCount;
  @override
  void markNotificationRead(String id) => inbox.markRead(id);
  @override
  void markAllNotificationsRead() => inbox.markAllRead();

  /// The timeline is the member's real server notifications.
  @override
  List<ActivityLogEntry> get activityLog => inbox.items
      .map((NotificationItem n) => ActivityLogEntry(
            id: n.id,
            kind: switch (n.type) {
              NotificationType.chat => ActivityKind.chat,
              NotificationType.intro ||
              NotificationType.match ||
              NotificationType.visit ||
              NotificationType.contact =>
                ActivityKind.intro,
              _ => ActivityKind.general,
            },
            title: n.title,
            detail: n.body,
            createdAt: n.createdAt,
          ))
      .toList();
  @override
  bool get showArabic => settings.showArabic;
  @override
  void setShowArabic(bool value) => settings.setShowArabic(value);

  // ─── Meetings ─────────────────────────────────────────────────────────────
  @override
  Stream<List<MeetingSlot>> watchMeetings(String otherId) => session.user == null
      ? const Stream<List<MeetingSlot>>.empty()
      : _backend.watchMeetings(session.uid, otherId);
  @override
  Future<void> proposeMeeting(
    String otherId, {
    required DateTime at,
    required MeetingFormat format,
    String notes = '',
  }) =>
      _backend.proposeMeeting(otherId, at: at, format: format, notes: notes);
  @override
  Future<void> respondMeeting(
    String otherId,
    String meetingId,
    String action, {
    DateTime? at,
    MeetingFormat? format,
    String notes = '',
  }) =>
      _backend.respondMeeting(otherId, meetingId, action, at: at, format: format, notes: notes);

  // ─── Purchases ────────────────────────────────────────────────────────────
  @override
  Future<void> validatePurchase({
    required String productId,
    required String platform,
    required String token,
  }) async {
    await _backend.validatePurchase(productId: productId, platform: platform, token: token);
    // Bought views only show once the deck is asked for again.
    if (discovery.limitReached) unawaited(discovery.refresh(keepDeck: true));
  }

  @override
  bool get nearbyEnabled => session.limits.nearbyEnabled;

  @override
  bool get invitesEnabled => session.limits.invitesEnabled;

  @override
  Set<String> get subscriptionProductIds => session.limits.subscriptionIds;
  @override
  Set<String> get creditProductIds => session.limits.creditIds;
  @override
  Map<String, String> get boostProductKinds => session.limits.boostKinds;
  @override
  int get purchasedCredits => session.account.purchasedCredits < 0 ? 0 : session.account.purchasedCredits;
  @override
  Future<WalletSummary> walletHistory() => _backend.walletHistory();
  @override
  Personality? get personality => session.account.personality;
  @override
  Future<Personality> savePersonality(List<int> answers) => _backend.savePersonality(answers);
  @override
  bool get pendingLimitReached => connections.pendingLimitReached;
  @override
  List<PurchaseRecord> get purchases => session.purchases;
  @override
  bool wantsNotification(String category) => inbox.wants(category);
  @override
  void setWantsNotification(String category, bool on) => inbox.setWants(category, on);

  @override
  void dispose() {
    unawaited(_authSub?.cancel());
    session.dispose();
    drafts.dispose();
    discovery.dispose();
    chat.dispose();
    connections.dispose();
    circle.dispose();
    inbox.dispose();
    expertDeskController.dispose();
    agentController.dispose();
    teamController.dispose();
    teamLock.dispose();
    supportChat.dispose();
    settings.dispose();
    super.dispose();
  }

  // ─── Ask a scholar ────────────────────────────────────────────────────────
  @override
  Future<List<QaItem>> qaList({String? madhab, String? category, String query = ''}) =>
      _backend.listQa(madhab: madhab, category: category, query: query);
  @override
  Future<QaItem> qaGet(String id) => _backend.getQa(id);
  @override
  Future<List<QaItem>> qaMine() => _backend.myQa();
  @override
  Future<String> qaAsk({
    required String category,
    required String madhab,
    required String text,
    required bool public,
  }) =>
      _backend.askQa(category: category, madhab: madhab, text: text.trim(), public: public);
  @override
  Future<int> qaHelpful(String id, {required bool on}) => _backend.markQaHelpful(id, on: on);
  @override
  Future<void> qaReport(String id, String reason) => _backend.reportQa(id, reason);
  @override
  Future<List<QaExpert>> qaExperts() async {
    final DateTime? at = _expertsAt;
    if (at != null && DateTime.now().difference(at) < const Duration(minutes: 10)) return _experts;
    _experts = await _backend.listExperts();
    _expertsAt = DateTime.now();
    return _experts;
  }

  /// The experts rarely change, and two pages ask for them.
  List<QaExpert> _experts = const <QaExpert>[];
  DateTime? _expertsAt;

  @override
  Future<QaExpert> qaExpert(String id) => _backend.getExpert(id);

  // ─── The desk of someone who answers ──────────────────────────────────────
  @override
  ExpertDesk? get expertDesk => expertDeskController.desk;
  @override
  AgentDesk? get agentDesk => agentController.desk;
  @override
  String? get agentDeskError => agentController.error;
  @override
  Future<void> refreshAgentDesk() => agentController.refresh();
  @override
  Future<void> addAgentPerson(NewAgentPerson person) => agentController.add(person);
  @override
  Future<void> removeAgentPerson(String id) => agentController.remove(id);
  @override
  Future<AgentCounts?> agentCounts(String id) => _backend.getAgentCounts(id);

  @override
  Future<void> answerAgentOffer({required bool agree, bool counts = false}) async {
    final AgentOffer? offer = session.agentOffer;
    if (offer == null) return;
    try {
      await _backend.answerAgentOffer(agree: agree, counts: counts);
    } on BackendException catch (e) {
      // The agent took it back meanwhile, so there is nothing left to answer.
      if (e.code != 'not-found') rethrow;
      agree = false;
    }
    if (agree && !(drafts.profile?.quickStart ?? false)) {
      // Only on this phone until they go on: the next page shows it, to correct.
      drafts.prefill((WardProfile p) => p.copyWith(
            displayName: p.displayName.isEmpty ? offer.name : null,
            gender: offer.groom ? Gender.male : Gender.female,
            hasGender: true,
            city: p.city.isEmpty ? offer.city : null,
            homeState: p.city.isEmpty ? offer.state : null,
            country: p.city.isEmpty && offer.state.isNotEmpty ? 'India' : null,
          ));
    }
    session.offered(null);
  }

  @override
  Future<void> setAgentShare(AgentShare share) => _backend.setAgentShare(share);
  @override
  String? get expertDeskError => expertDeskController.error;
  @override
  Future<void> refreshExpertDesk() => expertDeskController.refresh();
  @override
  Future<void> claimQuestion(String id, {bool release = false}) => expertDeskController.claim(id, release: release);
  @override
  Future<bool> answerQuestion(String id, String body, List<QaReference> references) =>
      expertDeskController.answer(id, body, references);

  // ─── The Team page ────────────────────────────────────────────────────────
  @override
  TeamInbox? get teamInbox => teamController.inbox;
  @override
  String? get teamError => teamController.error;
  @override
  Future<void> refreshTeam() => teamController.refresh();
  @override
  Future<void> teamDecide(Future<void> Function(Backend server) decision) => teamController.decide(decision);

  // ─── Chat with the team ───────────────────────────────────────────────────
  @override
  int get supportUnread => supportChat.unread;
  @override
  Stream<List<SupportMessage>> supportMessages() => supportChat.messages();
  @override
  Future<void> supportSend(String text) => supportChat.write(text.trim());
  @override
  void markSupportRead() => supportChat.markRead();

  // ─── Profile visitors ─────────────────────────────────────────────────────
  @override
  VisitorsPage get visitors => visitorsController.page;
  @override
  bool get visitorsLoading => visitorsController.loading;
  @override
  bool get visitorsLoaded => visitorsController.loaded;
  @override
  String? get visitorsError => visitorsController.error;
  @override
  int get newVisitorCount => visitorsController.fresh;
  @override
  Future<void> refreshVisitors() => visitorsController.refresh();
  @override
  Future<void> markVisitorsSeen() => visitorsController.markSeen();
  @override
  void recordVisit(String profileId) {
    if (!browsePrivately) visitorsController.recordVisit(profileId);
  }

  @override
  bool get browsePrivately => session.account.browsePrivately;
  @override
  Future<void> setBrowsePrivately(bool on) async {
    await _backend.updatePrivacy(browsePrivately: on);
    await visitorsController.refresh();
  }
}
