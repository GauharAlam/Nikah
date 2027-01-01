import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../../data/backend.dart';
import '../../models/agent_desk.dart';
import '../core/feature_controller.dart';

/// Where a signed-in member is in the app.
enum AuthStage { guest, onboarding, active }

/// What someone signed in still has to do before the app opens.
enum LoginStep {
  none,

  /// They joined with an email: open the link we sent.
  proveEmail,

  /// They joined with Google or a phone: choose an email and a password.
  setPassword,
}

/// Auth user, server-owned account state and limits.
class SessionController extends FeatureController {
  SessionController(super.backend, super.report, this._prefs);

  final SharedPreferences _prefs;

  AuthUser? _user;
  AccountState _account = const AccountState();
  AppLimits _limits = const AppLimits();
  AuthStage _stage = AuthStage.guest;
  bool _restoring = true;
  String? _startupError;
  List<PurchaseRecord> _purchases = <PurchaseRecord>[];

  /// Runs when the account says this member belongs to a family circle.
  void Function(String? member)? onFamilyLink;

  AuthUser? get user => _user;
  String get uid => _user?.uid ?? '';
  bool get isRestoring => _restoring;
  String? get startupError => _startupError;
  bool get isSignedIn => _stage != AuthStage.guest;
  bool get isActive => _stage == AuthStage.active;

  /// Their role on the team: `admin`, `reviewer` or `none`. Taken away, the
  /// Team page closes at once, before the sign-in is refreshed.
  String get teamRole {
    if (_account.staff == 'none') return 'none';
    if (_joinedTeam != 'none') return _joinedTeam;
    return _signedInRole;
  }

  /// The role the sign-in itself carries.
  String get _signedInRole => (_user?.isAdmin ?? false) ? 'admin' : (_user?.isReviewer ?? false) ? 'reviewer' : 'none';

  bool get isReviewer => teamRole != 'none';
  bool get isAdmin => teamRole == 'admin';
  String _joinedTeam = 'none';

  /// They answer questions. Switched off, the desk closes at once, before the
  /// sign-in is refreshed.
  bool get isExpert => (_account.expert ?? true) && ((_user?.isExpert ?? false) || _joinedAsExpert);
  bool _joinedAsExpert = false;

  /// They bring people. Switched off, their page closes at once.
  bool get isAgent => (_account.agent ?? true) && ((_user?.isAgent ?? false) || _joinedAsAgent);
  bool _joinedAsAgent = false;

  /// An agent wrote their number, and they have not answered yet.
  AgentOffer? get agentOffer => _offer;
  AgentOffer? _offer;
  void offered(AgentOffer? offer) {
    _offer = offer;
    notifyListeners();
  }

  /// The server took up their invitation just now: to answer questions, to the
  /// team, or as an agent. The sign-in says so a moment later.
  void joined({bool expert = false, String team = 'none', bool agent = false}) {
    if (expert) _joinedAsExpert = true;
    if (agent) _joinedAsAgent = true;
    if (team != 'none') _joinedTeam = team;
    notifyListeners();
  }

  bool get hasApprovedClaim => _user?.isApproved ?? false;
  AuthStage get stage => _stage;
  AccountState get account => _account;
  AppLimits get limits => _limits;
  ReviewStage get reviewStage => _account.stage;
  bool get isPremium => _account.isPremium;
  List<PurchaseRecord> get purchases => _purchases;

  bool get pledgeAccepted => _prefs.getBool('bk_pledge_$uid') ?? false;

  void acceptPledge() {
    unawaited(_prefs.setBool('bk_pledge_$uid', true));
    notifyListeners();
  }

  /// A token refresh for the same member. Returns true when it brought approval.
  bool refresh(AuthUser user) {
    final bool gained = user.isApproved && !hasApprovedClaim;
    _user = user;
    notifyListeners();
    return gained;
  }

  void begin(AuthUser user) {
    _user = user;
    _stage = AuthStage.onboarding;
  }

  void signedOut() {
    _user = null;
    _stage = AuthStage.guest;
    _restoring = false;
    notifyListeners();
  }

  void start(String uid) {
    follow(backend.watchAccount(uid), _onAccount);
    follow(backend.watchLimits(), (AppLimits l) {
      _limits = l;
      notifyListeners();
    });
  }

  void failStart(String message) {
    _startupError = message;
    notifyListeners();
  }

  void clearStartupError() {
    _startupError = null;
    notifyListeners();
  }

  /// Follows the member's purchases only while they exist as a session.
  void followPurchases(String uid) {
    follow(backend.watchPurchases(uid), (List<PurchaseRecord> p) {
      _purchases = p;
      notifyListeners();
    });
  }

  void restored() {
    _restoring = false;
    notifyListeners();
  }

  void _onAccount(AccountState account) {
    final ReviewStage before = _account.stage;
    _account = account;
    onFamilyLink?.call(account.familyOf);
    final bool approved = account.stage == ReviewStage.approved;
    _stage = approved ? AuthStage.active : AuthStage.onboarding;
    // The approved claim is set just after the stage changes.
    if (approved && before != ReviewStage.approved) send(backend.refreshClaims);
    // The owner added them as an expert, or switched them off, while the app was open.
    if (account.expert == false) _joinedAsExpert = false;
    if (account.agent == false) _joinedAsAgent = false;
    final bool? expert = account.expert;
    final bool? agent = account.agent;
    // The same for a role on the team.
    final String? staff = account.staff;
    if (staff != null && staff != _joinedTeam) _joinedTeam = 'none';
    final bool expertNews = expert != null && expert != (_user?.isExpert ?? false) && !_joinedAsExpert;
    final bool staffNews = staff != null && staff != _signedInRole && _joinedTeam == 'none';
    final bool agentNews = agent != null && agent != (_user?.isAgent ?? false) && !_joinedAsAgent;
    if (expertNews || staffNews || agentNews) send(backend.refreshClaims);
    notifyListeners();
  }

  @override
  Future<void> stop() async {
    await super.stop();
    _account = const AccountState();
    _joinedAsExpert = false;
    _joinedTeam = 'none';
    _joinedAsAgent = false;
    _offer = null;
    _purchases = <PurchaseRecord>[];
  }
}
