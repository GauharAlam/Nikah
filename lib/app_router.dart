import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'config/app_config.dart';
import 'data/backend.dart';
import 'providers/app_store.dart';
import 'screens/added_by_screen.dart';
import 'screens/agent/agent_add_screen.dart';
import 'screens/agent/agent_me_screen.dart';
import 'screens/agent/agent_people_screen.dart';
import 'screens/agent/agent_shell.dart';
import 'screens/agent_share_screen.dart';
import 'screens/approved_screen.dart';
import 'screens/account_screens.dart';
import 'screens/contact_details_screen.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/phone_signin_screen.dart';
import 'screens/quick_start_screen.dart';
import 'screens/registered_screen.dart';
import 'screens/personality_quiz_screen.dart';
import 'screens/plans_screen.dart';
import 'screens/review_status_screen.dart';
import 'screens/safety_center_screen.dart';
import 'screens/saved_profiles_screen.dart';
import 'screens/start_profile_screen.dart';
import 'screens/about_screen.dart';
import 'screens/activities_screen.dart';
import 'screens/chat_screen.dart';
import 'screens/chat_tab_screen.dart';
import 'screens/community_screen.dart';
import 'screens/discovery_screen.dart';
import 'screens/expert/expert_answers_screen.dart';
import 'screens/expert/expert_me_screen.dart';
import 'screens/expert/expert_question_screen.dart';
import 'screens/expert/expert_questions_screen.dart';
import 'screens/expert/expert_shell.dart';
import 'screens/expert/expert_welcome_screen.dart';
import 'screens/expert_screen.dart';
import 'screens/family_chat_screen.dart';
import 'screens/family_circle_screen.dart';
import 'screens/invite_screen.dart';
import 'screens/edit_profile_screen.dart';
import 'screens/filters_screen.dart';
import 'screens/home_shell.dart';
import 'screens/islamic_practice_screen.dart';
import 'screens/journey_questions_screen.dart';
import 'screens/journey_screen.dart';
import 'screens/landing_front_screen.dart';
import 'screens/login_details_screen.dart';
import 'screens/email_signin_screen.dart';
import 'screens/match_detail_screen.dart';
import 'screens/matches_hub_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/photo_viewer_screen.dart';
import 'screens/premium_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/proposals_screen.dart';
import 'screens/qa_screens.dart';
import 'screens/schedule_meeting_screen.dart';
import 'screens/partner_preferences_screen.dart';
import 'screens/search_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/support_screen.dart';
import 'screens/team/team_chat_screen.dart';
import 'screens/team/team_files_screen.dart';
import 'screens/team/team_home_screen.dart';
import 'screens/team/team_profile_screen.dart';
import 'screens/team/team_question_screen.dart';
import 'screens/team/team_report_screen.dart';
import 'screens/team/team_settings_screen.dart';
import 'screens/verification_screen.dart';
import 'screens/wallet_screen.dart';
import 'screens/wali_hub_screen.dart';
import 'screens/wali_onboarding_screen.dart';
import 'screens/wali_sms_portal_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/app_brand.dart';
import 'widgets/tab_page.dart';

/// Central table of routes. Replaces the old boolean-flag router and
/// restores system back-gesture behaviour on every sub-page.
class AppRoutes {
  static const String splash = '/splash';
  static const String landing = '/landing';
  static const String signIn = '/signin';

  /// With an email and password: signing in, and making an account.
  static const String emailSignIn = '/signin/email';
  static const String emailJoin = '/signin/join';

  /// Where everyone sets their email and password once. See [LoginStep].
  static const String loginDetails = '/login-details';

  /// The same page, opened from Settings.
  static const String settingsLogin = '/settings/login';
  static const String startProfile = '/start';

  /// Name, email and who they look for, before looking around.
  static const String quickStart = '/quick-start';
  static const String registered = '/quick-start/done';
  static const String onboarding = '/onboarding';
  static const String reviewStatus = '/review/status';
  static const String approved = '/approved';
  static const String homeDiscovery = '/home/discovery';
  static const String homeProposals = '/home/proposals';
  static const String homeMatches = '/home/matches';
  /// A former tab; links already sent in notifications lead to [journeyActivity].
  static const String homeActivities = '/home/activities';
  static const String homePremium = '/home/premium';
  static const String homeChats = '/home/chat';
  static const String homeProfile = '/home/profile';

  /// Premium and credits, inside the Me tab. [homePremium] leads here.
  static const String membership = '/home/profile/membership';
  static const String wallet = '/home/profile/wallet';

  /// Activity (who visited), inside the Journey tab.
  static const String journeyActivity = '/home/matches/activity';

  /// Ask a scholar, its own tab. It began inside Journey, and the path stays:
  /// the server sends it in notifications, and build 13 knows no other.
  static const String qa = '/home/matches/qa';
  static const String qaAsk = '/home/matches/qa/ask';
  static const String qaMine = '/home/matches/qa/mine';
  static const String qaSaved = '/home/matches/qa/saved';
  static String qaItem(String id) => '/home/matches/qa/$id';

  /// A scholar's or legal expert's own page.
  static String expert(String id) => '/home/matches/qa/expert/$id';

  /// The desk of someone who answers: their questions, answers and own page.
  static const String expertHome = '/expert';
  static const String expertAnswers = '/expert/answers';
  static const String expertMe = '/expert/me';
  static const String expertWelcome = '/expert/welcome';
  static String expertQuestion(String id) => '/expert/q/$id';

  /// The page of an agent: the people they bring, and their own details.
  static const String agentHome = '/agent';
  static const String agentMe = '/agent/me';
  static const String agentAdd = '/agent/add';

  /// Someone new whose number an agent wrote says yes or no.
  static const String addedBy = '/added-by';

  /// What that agent sees of them.
  static const String agentShare = '/settings/agent';

  /// The member's chat with the MyQalb team.
  static const String support = '/support';
  static const String filters = '/filters';
  static const String search = '/search';
  static const String notifications = '/notifications';
  static const String settings = '/settings';
  static const String about = '/about';
  static const String editProfile = '/profile/edit';
  static const String verifyProfile = '/profile/verify';
  static const String practice = '/profile/practice';
  static const String plans = '/plans';
  static const String personality = '/personality';
  static const String safety = '/safety';
  static const String invite = '/invite';
  static const String familyCircle = '/family/circle';
  static const String familyView = '/family/view';

  /// A guardian with chat access, in one of the member's chats.
  static String familyChat(String other, String name) =>
      '/family/view/chat/$other?name=${Uri.encodeQueryComponent(name)}';
  static const String deleteAccount = '/settings/delete';
  static const String blockedMembers = '/settings/blocked';
  static const String partnerPreferences = '/settings/partner';
  static const String savedProfiles = '/saved';
  static const String contactDetails = '/profile/contact';
  static const String verifyPhone = '/profile/phone';

  /// The MyQalb team: what waits for them, and each piece of it.
  static const String team = '/team';
  static const String teamSettings = '/team/settings';
  static String teamProfile(String uid) => '/team/profile/$uid';
  static String teamFiles(String uid) => '/team/files/$uid';
  static String teamReport(String id) => '/team/report/$id';
  static String teamChat(String uid) => '/team/chat/$uid';
  static String teamQuestion(String id) => '/team/question/$id';
  static const String waliHub = '/wali/hub';
  static const String waliOnboarding = '/wali/onboarding';
  static const String waliPortal = '/wali/portal';

  static String matchDetail(String id) => '/match/$id';
  static String chat(String id) => '/chat/$id';
  static String journey(String id) => '/journey/$id';
  static String journeyQuestions(String id) => '/journey/$id/questions';
  static String schedule(String id) => '/schedule/$id';
  static String photo(String id) => '/photo/$id';
}

/// The screens a notification may open. Anything else is ignored, so a
/// malformed or forged link can never reach an arbitrary route or URL.
String? safeDeepLink(Object? link) {
  if (link is! String) return null;
  const Set<String> fixed = <String>{
    AppRoutes.homeDiscovery, AppRoutes.homeProposals, AppRoutes.homeMatches, AppRoutes.homeActivities, AppRoutes.journeyActivity,
    AppRoutes.notifications, AppRoutes.reviewStatus, AppRoutes.verifyProfile, AppRoutes.editProfile,
    AppRoutes.familyCircle, AppRoutes.familyView, AppRoutes.invite, AppRoutes.qa, AppRoutes.qaMine,
    AppRoutes.support, AppRoutes.expertHome, AppRoutes.expertAnswers, AppRoutes.team, AppRoutes.agentHome,
  };
  if (fixed.contains(link)) return link;
  // A report is known by its member and a random part, never by who made it.
  if (RegExp(r'^/team/report/[A-Za-z0-9_-]{1,128}\.[0-9a-f]{16}$').hasMatch(link)) return link;
  return RegExp(r'^/((chat|match|journey)|home/matches/qa|expert/q|team/(profile|chat|question))/[A-Za-z0-9_-]{1,128}$').hasMatch(link) ? link : null;
}

/// Opens pages without stacking copies of the same one.
///
/// `push` always adds a page, so a double tap on the bell, a second tap on a
/// notification, or a push notification for the page already open would each
/// leave another copy, and Back would have to close every one.
abstract final class AppNav {
  static GoRouter? _lastRouter;
  static String? _lastPush;
  static DateTime _lastPushAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// A second tap within this time is the same tap, made twice.
  static const Duration doubleTap = Duration(milliseconds: 800);

  /// Opens [location] on top, unless it is already the page on top or was
  /// opened a moment ago.
  static void pushOnce(GoRouter router, String location) {
    final String current = router.routerDelegate.currentConfiguration.uri.toString();
    final DateTime now = DateTime.now();
    if (current == location) return;
    if (identical(_lastRouter, router) && _lastPush == location && now.difference(_lastPushAt) < doubleTap) return;
    _lastRouter = router;
    _lastPush = location;
    _lastPushAt = now;
    router.push(location);
  }

  /// Opens the page a notification points to: a main tab is switched to,
  /// anything else opens once on top.
  static void openLink(GoRouter router, String link) {
    if (link.startsWith('/home/') || const <String>{AppRoutes.expertHome, AppRoutes.expertAnswers, AppRoutes.agentHome}.contains(link)) {
      router.go(link);
    } else {
      pushOnce(router, link);
    }
  }

  /// [openLink] for a notification that started the app: it waits until the
  /// app knows who is signed in and shows their first page, and opens on top
  /// of that. Before, the link would be lost behind the splash.
  static void openWhenReady(GoRouter router, AppStore store, String link) {
    bool ready() => !const <String>{'/', AppRoutes.splash}.contains(router.routerDelegate.currentConfiguration.uri.path);
    void open() {
      if (store.isSignedIn) openLink(router, link);
    }

    if (ready()) return open();
    void look() {
      if (!ready()) return;
      router.routerDelegate.removeListener(look);
      WidgetsBinding.instance.addPostFrameCallback((_) => open());
    }

    router.routerDelegate.addListener(look);
  }
}

/// The profile id in a shared link such as `/p/abc123`, or null.
String? sharedProfileId(String location) =>
    RegExp(r'^/p/([A-Za-z0-9_-]{1,128})/?$').firstMatch(location)?.group(1);

/// Where [location] should go for the member's current state, or null to stay.
String? guardRoute(AppStore store, String location) {
  // A shared profile link is kept first, even while signing in is restored,
  // and then the member goes wherever they would on opening the app. The
  // home screen opens the profile once they are approved.
  final String? shared = sharedProfileId(location);
  if (shared != null) {
    store.rememberSharedProfile(shared);
    return guardRoute(store, '/') ?? AppRoutes.homeDiscovery;
  }
  bool at(String path) => location == path;
  if (store.isRestoring) return at(AppRoutes.splash) ? null : AppRoutes.splash;

  final bool public = at(AppRoutes.landing) || at(AppRoutes.signIn) || at(AppRoutes.emailSignIn) || at(AppRoutes.emailJoin);
  if (!store.isSignedIn) return public ? null : AppRoutes.landing;

  // Before anything else is asked: an agent wrote their number, and they say
  // yes or no. Someone who is a member already is not asked.
  if (store.agentOffer != null && !store.isLoggedIn && !store.isAgent && !store.isExpert && !store.isReviewer) {
    return at(AppRoutes.addedBy) || at(AppRoutes.support) || at(AppRoutes.verifyPhone) ? null : AppRoutes.addedBy;
  }

  if (store.loginStep != LoginStep.none) {
    final bool allowed = at(AppRoutes.loginDetails) ||
        // Help. The server answers nobody whose email is not proved.
        (store.loginStep == LoginStep.setPassword && at(AppRoutes.support));
    return allowed ? null : AppRoutes.loginDetails;
  }

  if (at(AppRoutes.team) || location.startsWith('${AppRoutes.team}/')) {
    // Not on the team, or not any more. Their role is checked again on the
    // server for everything they open.
    if (!store.isReviewer) return guardRoute(store, '/') ?? AppRoutes.homeDiscovery;
    return location.startsWith(AppRoutes.teamChat('')) && !store.isAdmin ? AppRoutes.team : null;
  }

  final bool desk = at(AppRoutes.expertHome) || location.startsWith('${AppRoutes.expertHome}/');
  if (store.isExpert) {
    // One answer, never a second redirect: the router follows only the first.
    final String home = store.expertWelcomed ? AppRoutes.expertHome : AppRoutes.expertWelcome;
    if (desk) return store.expertWelcomed || at(AppRoutes.expertWelcome) ? null : home;
    if (_expertMayOpen(location)) return null;
    // Opening the app opens the desk, also for one who is a member too. Someone
    // here only to answer never reaches a page with members or matches.
    final bool entry = public || at(AppRoutes.loginDetails) || location == '/' || at(AppRoutes.splash);
    if (entry || !store.hasMemberProfile) return home;
  } else if (desk) {
    // Not an expert, or not any more.
    return guardRoute(store, '/') ?? AppRoutes.homeDiscovery;
  }

  // An agent is here only for the people they bring. They never reach a page
  // with members or matches.
  final bool agentPage = at(AppRoutes.agentHome) || location.startsWith('${AppRoutes.agentHome}/');
  if (store.isAgent && !store.isExpert) {
    return agentPage || _expertMayOpen(location) ? null : AppRoutes.agentHome;
  }
  if ((agentPage && !store.isAgent) || at(AppRoutes.addedBy)) return guardRoute(store, '/') ?? AppRoutes.homeDiscovery;

  // On the team without a profile of their own: their work is the whole app,
  // until they choose to make a profile.
  if (store.isReviewer && !store.isExpert && !store.hasMemberProfile) {
    return _expertMayOpen(location) || at(AppRoutes.quickStart) ? null : AppRoutes.team;
  }

  if (store.isLoggedIn) {
    if (!store.pledgeAccepted) {
      return at(AppRoutes.approved) ? null : AppRoutes.approved;
    }
    final bool entry = public ||
        at(AppRoutes.loginDetails) ||
        location == '/' ||
        at(AppRoutes.splash) ||
        at(AppRoutes.startProfile) ||
        at(AppRoutes.onboarding) ||
        at(AppRoutes.reviewStatus) ||
        at(AppRoutes.approved);
    if (entry) return AppRoutes.homeDiscovery;
    final bool guardianRoute = location.startsWith('/wali');
    if (guardianRoute && !AppConfig.guardianFeatures) {
      return AppRoutes.homeDiscovery;
    }
    return null;
  }

  // Signed in, not approved.
  if (at(AppRoutes.verifyProfile) ||
      at(AppRoutes.verifyPhone) ||
      at(AppRoutes.practice) ||
      at(AppRoutes.safety) ||
      at(AppRoutes.support) ||
      // Anyone may delete their account, with a profile or without.
      at(AppRoutes.deleteAccount) ||
      at(AppRoutes.familyView) ||
      location.startsWith('/family/view/chat/')) {
    return null;
  }
  // Someone who joined only as family has no profile of their own to finish.
  // One who is also looking for themselves keeps their own app, with their
  // family's page in the Me tab.
  if (store.isGuardian && store.reviewStage == ReviewStage.draft && !(store.profile?.quickStart ?? false)) {
    return AppRoutes.familyView;
  }
  return switch (store.reviewStage) {
    ReviewStage.submitted =>
      at(AppRoutes.reviewStatus) ? null : AppRoutes.reviewStatus,
    ReviewStage.rejected || ReviewStage.changesRequested =>
      at(AppRoutes.reviewStatus) || at(AppRoutes.onboarding)
          ? null
          : AppRoutes.reviewStatus,
    _ => _draftRoute(store, location),
  };
}

/// The pages an expert, an agent, or someone on the team shares with members.
bool _expertMayOpen(String location) =>
    const <String>{
      AppRoutes.support, AppRoutes.notifications, AppRoutes.settingsLogin, AppRoutes.deleteAccount,
      AppRoutes.verifyPhone, AppRoutes.about, AppRoutes.safety, AppRoutes.familyView,
    }.contains(location) ||
    location.startsWith('/family/view/chat/');

/// No profile yet: quick start first, then they may look around the tabs and
/// begin the full profile. Anything else waits until they have one. Quick start
/// also asks for a date of birth, so an account from before it did, or someone
/// too young to marry, stays there and sees no profiles.
String? _draftRoute(AppStore store, String location) {
  bool at(String path) => location == path;
  if (!(store.profile?.quickStart ?? false) || !store.oldEnough(store.profile)) {
    return at(AppRoutes.quickStart) ? null : AppRoutes.quickStart;
  }
  final bool allowed = location.startsWith('/home/') ||
      at(AppRoutes.startProfile) ||
      at(AppRoutes.onboarding) ||
      at(AppRoutes.notifications) ||
      at(AppRoutes.settings) ||
      at(AppRoutes.settingsLogin) ||
      at(AppRoutes.agentShare) ||
      at(AppRoutes.about) ||
      at(AppRoutes.quickStart) ||
      at(AppRoutes.registered);
  return allowed ? null : AppRoutes.homeDiscovery;
}

/// Builds the application router. [store] drives every redirect.
GoRouter buildRouter(AppStore store) {
  return GoRouter(
    initialLocation: '/',
    refreshListenable: store,
    redirect: (_, GoRouterState state) => guardRoute(store, state.matchedLocation),
    routes: <RouteBase>[
      GoRoute(path: '/', builder: (_, _) => const _SplashScreen()),
      GoRoute(path: AppRoutes.splash, builder: (_, _) => const _SplashScreen()),
      GoRoute(path: AppRoutes.landing, builder: (_, _) => const LandingScreen()),
      GoRoute(path: AppRoutes.signIn, builder: (_, _) => const PhoneSignInScreen()),
      GoRoute(path: AppRoutes.emailSignIn, builder: (_, _) => const EmailSignInScreen()),
      GoRoute(path: AppRoutes.emailJoin, builder: (_, _) => const EmailSignInScreen(join: true)),
      GoRoute(path: AppRoutes.loginDetails, builder: (_, _) => const LoginDetailsScreen()),
      GoRoute(path: AppRoutes.settingsLogin, builder: (_, _) => const LoginDetailsScreen(fromSettings: true)),
      GoRoute(path: AppRoutes.quickStart, builder: (_, _) => const QuickStartScreen()),
      GoRoute(path: AppRoutes.registered, builder: (_, _) => const RegisteredScreen()),
      GoRoute(
        path: AppRoutes.verifyPhone,
        builder: (_, _) => const PhoneSignInScreen(linking: true),
      ),
      GoRoute(
        path: AppRoutes.startProfile,
        builder: (_, _) => const StartProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.reviewStatus,
        builder: (_, _) => const ReviewStatusScreen(),
      ),
      GoRoute(path: AppRoutes.approved, builder: (_, _) => const ApprovedScreen()),
      GoRoute(
        path: AppRoutes.practice,
        builder: (_, _) => const IslamicPracticeStepScreen(),
      ),
      GoRoute(
        path: AppRoutes.contactDetails,
        builder: (_, _) => const ContactDetailsScreen(),
      ),
      GoRoute(path: AppRoutes.invite, builder: (_, _) => const InviteScreen()),
      GoRoute(
        path: AppRoutes.familyCircle,
        builder: (_, _) => const FamilyCircleScreen(),
      ),
      GoRoute(
        path: AppRoutes.familyView,
        builder: (_, _) => const FamilyViewScreen(),
      ),
      GoRoute(
        path: '/family/view/chat/:other',
        builder: (_, GoRouterState state) => FamilyChatScreen(
          other: state.pathParameters['other']!,
          name: state.uri.queryParameters['name'] ?? '',
        ),
      ),
      GoRoute(path: AppRoutes.safety, builder: (_, _) => const SafetyCenterScreen()),
      GoRoute(
        path: AppRoutes.support,
        builder: (_, GoRouterState state) => SupportScreen(draft: state.extra is String ? state.extra! as String : ''),
      ),
      GoRoute(
        path: '/journey/:id',
        builder: (_, GoRouterState state) =>
            JourneyScreen(matchId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/journey/:id/questions',
        builder: (_, GoRouterState state) =>
            JourneyQuestionsScreen(matchId: state.pathParameters['id']!),
      ),
      GoRoute(path: AppRoutes.plans, builder: (_, _) => const PlansScreen()),
      GoRoute(path: AppRoutes.personality, builder: (_, _) => const PersonalityQuizScreen()),
      // ── The MyQalb team ────────────────────────────────────────────────────
      GoRoute(path: AppRoutes.team, builder: (_, _) => const TeamHomeScreen()),
      GoRoute(path: AppRoutes.teamSettings, builder: (_, _) => const TeamSettingsScreen()),
      GoRoute(
        path: '/team/profile/:id',
        builder: (_, GoRouterState s) => TeamProfileScreen(key: ValueKey<String>(s.pathParameters['id']!), uid: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/team/files/:id',
        builder: (_, GoRouterState s) => TeamFilesScreen(key: ValueKey<String>(s.pathParameters['id']!), uid: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/team/report/:id',
        builder: (_, GoRouterState s) => TeamReportScreen(key: ValueKey<String>(s.pathParameters['id']!), id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/team/chat/:id',
        builder: (_, GoRouterState s) => TeamChatScreen(key: ValueKey<String>(s.pathParameters['id']!), uid: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/team/question/:id',
        builder: (_, GoRouterState s) => TeamQuestionScreen(key: ValueKey<String>(s.pathParameters['id']!), id: s.pathParameters['id']!),
      ),

      // ── Main tabs shell: Today · Proposals · Journey · Community · Me ──────────────────
      StatefulShellRoute.indexedStack(
        builder: (_, _, StatefulNavigationShell shell) => HomeShell(shell: shell),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(routes: <RouteBase>[
            GoRoute(
              path: AppRoutes.homeDiscovery,
              builder: (_, _) => const DiscoveryScreen(),
            ),
          ]),
          StatefulShellBranch(routes: <RouteBase>[
            GoRoute(
              path: AppRoutes.homeProposals,
              builder: (_, _) => const ProposalsScreen(),
            ),
          ]),
          StatefulShellBranch(routes: <RouteBase>[
            GoRoute(
              path: AppRoutes.homeMatches,
              builder: (_, _) => const MatchesHubScreen(),
              routes: <RouteBase>[
                GoRoute(path: 'activity', pageBuilder: (_, GoRouterState s) => TabPage<void>(s, const ActivitiesScreen())),
              ],
            ),
          ]),
          StatefulShellBranch(routes: <RouteBase>[
            GoRoute(
              path: AppRoutes.qa,
              builder: (_, _) => const CommunityScreen(),
              routes: <RouteBase>[
                GoRoute(
                  path: 'ask',
                  pageBuilder: (_, GoRouterState s) => TabPage<void>(s, QaAskScreen(madhab: s.uri.queryParameters['madhab'])),
                ),
                GoRoute(path: 'mine', pageBuilder: (_, GoRouterState s) => TabPage<void>(s, const QaMineScreen())),
                GoRoute(path: 'saved', pageBuilder: (_, GoRouterState s) => TabPage<void>(s, const QaSavedScreen())),
                GoRoute(
                  path: 'expert/:id',
                  pageBuilder: (_, GoRouterState s) => TabPage<void>(s, ExpertScreen(key: ValueKey<String>(s.pathParameters['id']!), id: s.pathParameters['id']!)),
                ),
                GoRoute(
                  path: ':id',
                  pageBuilder: (_, GoRouterState s) => TabPage<void>(s, QaDetailScreen(key: ValueKey<String>(s.pathParameters['id']!), id: s.pathParameters['id']!)),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: <RouteBase>[
            GoRoute(
              path: AppRoutes.homeProfile,
              builder: (_, _) => const ProfileScreen(),
              routes: <RouteBase>[
                GoRoute(path: 'membership', pageBuilder: (_, GoRouterState s) => TabPage<void>(s, const PremiumScreen())),
                GoRoute(path: 'wallet', pageBuilder: (_, GoRouterState s) => TabPage<void>(s, const WalletScreen())),
              ],
            ),
          ]),
        ],
      ),
      // ── The desk of someone who answers: Questions · My answers · My page ──
      StatefulShellRoute.indexedStack(
        builder: (_, _, StatefulNavigationShell shell) => ExpertShell(shell: shell),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(routes: <RouteBase>[
            GoRoute(path: AppRoutes.expertHome, builder: (_, _) => const ExpertQuestionsScreen()),
          ]),
          StatefulShellBranch(routes: <RouteBase>[
            GoRoute(path: AppRoutes.expertAnswers, builder: (_, _) => const ExpertAnswersScreen()),
          ]),
          StatefulShellBranch(routes: <RouteBase>[
            GoRoute(path: AppRoutes.expertMe, builder: (_, _) => const ExpertMeScreen()),
          ]),
        ],
      ),
      GoRoute(path: AppRoutes.expertWelcome, builder: (_, _) => const ExpertWelcomeScreen()),
      GoRoute(
        path: '/expert/q/:id',
        builder: (_, GoRouterState s) => ExpertQuestionScreen(id: s.pathParameters['id']!),
      ),

      // ── The page of an agent: People · My page ─────────────────────────────
      StatefulShellRoute.indexedStack(
        builder: (_, _, StatefulNavigationShell shell) => AgentShell(shell: shell),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(routes: <RouteBase>[
            GoRoute(path: AppRoutes.agentHome, builder: (_, _) => const AgentPeopleScreen()),
          ]),
          StatefulShellBranch(routes: <RouteBase>[
            GoRoute(path: AppRoutes.agentMe, builder: (_, _) => const AgentMeScreen()),
          ]),
        ],
      ),
      GoRoute(path: AppRoutes.agentAdd, builder: (_, _) => const AgentAddScreen()),
      GoRoute(path: AppRoutes.addedBy, builder: (_, _) => const AddedByScreen()),
      GoRoute(path: AppRoutes.agentShare, builder: (_, _) => const AgentShareScreen()),

      // Former tabs. Links already sent in notifications still land somewhere.
      GoRoute(path: AppRoutes.homePremium, redirect: (_, _) => AppRoutes.membership),
      GoRoute(path: AppRoutes.homeActivities, redirect: (_, _) => AppRoutes.journeyActivity),

      // ── Global (sub) pages ────────────────────────────────────────────────
      GoRoute(
        path: AppRoutes.homeChats,
        builder: (_, _) => const ChatTabScreen(),
      ),
      GoRoute(
        path: '/match/:id',
        builder: (_, GoRouterState state) =>
            MatchDetailScreen(matchId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/schedule/:id',
        builder: (_, GoRouterState state) =>
            ScheduleMeetingScreen(matchId: state.pathParameters['id']!),
      ),
      GoRoute(path: AppRoutes.filters, builder: (_, _) => const FiltersScreen()),
      GoRoute(path: AppRoutes.search, builder: (_, _) => const SearchScreen()),
      GoRoute(
        path: AppRoutes.notifications,
        builder: (_, _) => const NotificationsScreen(),
      ),
      GoRoute(path: AppRoutes.settings, builder: (_, _) => const SettingsScreen()),
      GoRoute(path: AppRoutes.deleteAccount, builder: (_, _) => const DeleteAccountScreen()),
      GoRoute(path: AppRoutes.blockedMembers, builder: (_, _) => const BlockedMembersScreen()),
      GoRoute(path: AppRoutes.partnerPreferences, builder: (_, _) => const PartnerPreferencesScreen()),
      GoRoute(path: AppRoutes.savedProfiles, builder: (_, _) => const SavedProfilesScreen()),
      GoRoute(path: AppRoutes.about, builder: (_, _) => const AboutScreen()),
      GoRoute(
        path: AppRoutes.editProfile,
        builder: (_, _) => const EditProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.verifyProfile,
        builder: (_, _) => const VerificationScreen(),
      ),
      GoRoute(
        path: '/chat/:id',
        pageBuilder: (_, GoRouterState state) {
          final String id = state.pathParameters['id']!;
          return CustomTransitionPage<void>(
            key: state.pageKey,
            child: ChatScreen(matchId: id),
            transitionsBuilder: (_, Animation<double> animation,
                    _, Widget child) =>
                FadeTransition(opacity: animation, child: child),
          );
        },
      ),
      GoRoute(
        path: '/photo/:id',
        builder: (_, GoRouterState state) => PhotoViewerScreen(
          imageUrl: state.uri.queryParameters['url'] ?? '',
          personName: state.uri.queryParameters['name'],
        ),
      ),
      GoRoute(
        path: AppRoutes.waliHub,
        builder: (_, _) => const WaliHubScreen(),
      ),
      GoRoute(
        path: AppRoutes.waliOnboarding,
        builder: (_, _) => const WaliOnboardingStepScreen(isStandalone: true),
      ),
      GoRoute(
        path: AppRoutes.waliPortal,
        builder: (_, _) => const WaliSmsPortalScreen(),
      ),
    ],
    errorBuilder: (_, GoRouterState state) => const _NotFoundScreen(),
  );
}

/// Shown until the session is known. Never shows member content, and offers a
/// retry when start-up fails instead of spinning forever.
class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final String? error = store.startupError;
    return Scaffold(
      backgroundColor: AppTheme.night,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const NikahLogo(size: 110),
              const SizedBox(height: 14),
              Text(AppBrand.name, style: AppTheme.ts(24, FontWeight.w800, color: Colors.white)),
              const SizedBox(height: 26),
              if (error == null)
                const CircularProgressIndicator(color: AppTheme.gold)
              else ...<Widget>[
                Text(
                  error,
                  key: const Key('startup_error'),
                  textAlign: TextAlign.center,
                  style: AppTheme.ts(14, FontWeight.w500, color: Colors.white),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('startup_retry'),
                  onPressed: store.retryStartup,
                  child: const Text('Try again'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: Text('Page not found')));
  }
}
