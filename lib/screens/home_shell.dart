import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snacks.dart';
import '../widgets/glass_tab_bar.dart';
import '../widgets/tab_page.dart';

/// The five tabs, on a floating bar: Today · Proposals · Journey · Community · Me.
///
/// Proposals carries a badge with the proposals waiting for an answer, and
/// Journey one with the visitors since the member last looked (Activity is
/// inside Journey). Me carries one with unread replies from the Nikah team.
/// Membership lives inside Me.
///
/// A profile shared by link opens here, on top of the tabs, once the member
/// is approved; before that they are told it will.
///
/// Tapping a tab opens its main page, never the page left open inside it. The
/// one exception is a question being written in Community, which is kept.
///
/// Back on another tab returns to Today. Back on Today asks for a second press
/// before leaving, so the app never closes by accident.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  /// How long a second back press on Today has to close the app.
  static const Duration exitWindow = Duration(seconds: 2);
  DateTime? _lastBack;

  StatefulNavigationShell get shell => widget.shell;

  static const int _communityTab = 3;

  /// The shared profile is being handled, and the not-yet note was shown.
  bool _sharedBusy = false;
  bool _sharedNoted = false;

  /// Community was left on the page for writing a question.
  bool _asking = false;
  late final GoRouter _router;

  void _notePage() {
    final String path = _router.state.uri.path;
    // Pages outside Community leave the answer as it was.
    if (path.startsWith(AppRoutes.qa)) _asking = path == AppRoutes.qaAsk;
  }

  void _openTab(int index) {
    final bool keepQuestion = index == _communityTab && index != shell.currentIndex && _asking;
    shell.goBranch(index, initialLocation: !keepQuestion);
  }

  void _openShared() {
    if (!mounted) return;
    final AppStore store = _store;
    if (_sharedBusy || store.pendingSharedProfile == null) return;
    if (!store.isLoggedIn) {
      if (_sharedNoted) return;
      _sharedNoted = true;
      showAppSnack(context, tr('Someone shared a profile with you. It opens here once your profile is approved.'));
      return;
    }
    _sharedBusy = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sharedBusy = false;
      if (!mounted) return;
      final ({String id, bool later})? link = store.takeSharedProfile();
      if (link == null) return;
      // Shared before they could open it: keep it in Saved as well.
      if (link.later) unawaited(store.setBookmark(link.id, saved: true).catchError((Object _) {}));
      unawaited(context.push(AppRoutes.matchDetail(link.id)));
    });
  }

  /// While the app is open the member shows as live: it checks in now, every
  /// two minutes, and whenever the app comes back to the front.
  static const Duration heartbeat = Duration(minutes: 2);
  Timer? _beat;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _startBeat, onHide: _stopBeat);
    _startBeat();
    _router = GoRouter.of(context)..routerDelegate.addListener(_notePage);
    _notePage();
    // A link can arrive while home is open, or approval can come later: check on every change.
    _store = context.read<AppStore>()..addListener(_openShared);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openShared();
    });
  }

  late final AppStore _store;

  void _startBeat() {
    _beat?.cancel();
    final AppStore store = context.read<AppStore>();
    unawaited(store.markActive());
    _beat = Timer.periodic(heartbeat, (_) => unawaited(store.markActive()));
  }

  void _stopBeat() {
    _beat?.cancel();
    _beat = null;
  }

  @override
  void didUpdateWidget(HomeShell old) {
    super.didUpdateWidget(old);
    if (old.shell.currentIndex == shell.currentIndex) return;
    TabPage.switchingTab = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => TabPage.switchingTab = false);
  }

  @override
  void dispose() {
    _store.removeListener(_openShared);
    _router.routerDelegate.removeListener(_notePage);
    _stopBeat();
    _lifecycle.dispose();
    super.dispose();
  }

  void _onBack() {
    if (shell.currentIndex != 0) {
      shell.goBranch(0);
      return;
    }
    final DateTime now = DateTime.now();
    if (_lastBack != null && now.difference(_lastBack!) < exitWindow) {
      SystemNavigator.pop();
      return;
    }
    _lastBack = now;
    showAppSnack(context, tr('Press back again to exit'));
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{
      StoreArea.connections, StoreArea.inbox, StoreArea.profile, StoreArea.session, StoreArea.visitors,
    });
    final int pending = store.pendingRequestCount;
    final String name = store.profile?.displayName ?? tr('Member');

    final List<GlassTab> tabs = <GlassTab>[
      GlassTab('tab_today', tr('Today'), Icons.nightlight_outlined, Icons.nightlight_round),
      GlassTab('tab_proposals', tr('Proposals'), Icons.favorite_border_rounded, Icons.favorite_rounded, badge: pending),
      // Activity lives inside Journey, so new visitors show on its badge.
      GlassTab('tab_journey', tr('Journey'), Icons.route_outlined, Icons.route_rounded, badge: store.newVisitorCount),
      // Questions answered by verified scholars.
      GlassTab('tab_community', tr('Community'), Icons.groups_outlined, Icons.groups_rounded),
      // The chat with our team opens from Me, so its unread replies show here.
      GlassTab('tab_me', tr('Me'), null, null,
          badge: store.supportUnread, name: name, photo: store.profile?.photos.firstOrNull),
    ];
    // Only reached when the open tab is on its first page: screens opened from
    // a tab are popped by their own navigator first.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        // Pages run behind the bar, a pane of frosted glass; tab pages pad
        // their lists with tabBarInset() so nothing ends up stuck under it.
        extendBody: true,
        backgroundColor: AppTheme.paper,
        body: shell,
        bottomNavigationBar: GlassTabBar(tabs: tabs, index: shell.currentIndex, onTap: _openTab),
      ),
    );
  }
}
