import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snacks.dart';

/// The five tabs, on a floating bar: Today · Proposals · Journey · Scholars · Me.
///
/// Proposals carries a badge with the proposals waiting for an answer, and
/// Journey one with the visitors since the member last looked (Activity is
/// inside Journey). Membership lives inside Me.
///
/// A profile shared by link opens here, on top of the tabs, once the member
/// is approved; before that they are told it will.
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

  /// The shared profile is being handled, and the not-yet note was shown.
  bool _sharedBusy = false;
  bool _sharedNoted = false;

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
  void dispose() {
    _store.removeListener(_openShared);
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
      StoreArea.connections, StoreArea.profile, StoreArea.session, StoreArea.visitors,
    });
    final int pending = store.pendingRequestCount;
    final String name = store.profile?.displayName ?? tr('Member');

    final List<_Tab> tabs = <_Tab>[
      _Tab('tab_today', tr('Today'), Icons.nightlight_outlined, Icons.nightlight_round),
      _Tab('tab_proposals', tr('Proposals'), Icons.favorite_border_rounded, Icons.favorite_rounded, badge: pending),
      // Activity lives inside Journey, so new visitors show on its badge.
      _Tab('tab_journey', tr('Journey'), Icons.route_outlined, Icons.route_rounded, badge: store.newVisitorCount),
      // Ask a scholar. The short name fits a fifth of a small phone.
      _Tab('tab_scholars', tr('Scholars'), Icons.mosque_outlined, Icons.mosque_rounded),
      _Tab('tab_me', tr('Me'), null, null, name: name),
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
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
            child: DecoratedBox(
              key: const Key('tab_bar_glass'),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                boxShadow: <BoxShadow>[
                  BoxShadow(color: AppTheme.night.withValues(alpha: 0.10), blurRadius: 24, offset: const Offset(0, 8)),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                // A light, softly blurred pane: what runs under it shows
                // through as colour, never as detail that fights the icons.
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Container(
                    height: 66,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          Colors.white.withValues(alpha: 0.72),
                          AppTheme.paper.withValues(alpha: 0.62),
                        ],
                      ),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.8)),
                    ),
                    child: Row(
                      children: <Widget>[
                        for (int i = 0; i < tabs.length; i++)
                          Expanded(
                            child: _TabButton(
                              tab: tabs[i],
                              active: i == shell.currentIndex,
                              onTap: () => shell.goBranch(i, initialLocation: i == shell.currentIndex),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab {
  const _Tab(this.key, this.label, this.icon, this.activeIcon, {this.badge = 0, this.name});

  final String key;
  final String label;
  final IconData? icon;
  final IconData? activeIcon;
  final int badge;

  /// For the Me tab: the member's initials stand in for an icon.
  final String? name;
}

class _TabButton extends StatelessWidget {
  const _TabButton({required this.tab, required this.active, required this.onTap});

  final _Tab tab;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color tint = active ? AppTheme.goldAccent : AppTheme.slate600;
    Widget icon = tab.name != null
        ? _Initials(name: tab.name!, active: active)
        : Icon(
            active ? tab.activeIcon : tab.icon,
            size: 22,
            color: active ? AppTheme.night : tint,
          );
    if (tab.badge > 0) {
      icon = Badge(
        label: Text('${tab.badge}'),
        backgroundColor: AppTheme.rose,
        textColor: Colors.white,
        child: icon,
      );
    }
    return Semantics(
      selected: active,
      button: true,
      label: tab.label,
      excludeSemantics: true,
      child: InkResponse(
        key: Key(tab.key),
        onTap: onTap,
        radius: 34,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: active ? 44 : 34,
              height: 30,
              decoration: BoxDecoration(
                color: active ? AppTheme.goldAccent : Colors.transparent,
                borderRadius: BorderRadius.circular(15),
              ),
              alignment: Alignment.center,
              child: icon,
            ),
            const SizedBox(height: 3),
            Text(
              tab.label,
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: AppTheme.ts(
                10.5,
                active ? FontWeight.w800 : FontWeight.w600,
                color: active ? AppTheme.night : AppTheme.slate600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The member's initials, in place of an icon on the Me tab.
class _Initials extends StatelessWidget {
  const _Initials({required this.name, required this.active});

  final String name;
  final bool active;

  String get _initials {
    final List<String> parts = name.trim().split(RegExp(r'\s+')).where((String p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'A';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: active ? AppTheme.night : AppTheme.midnight,
        shape: BoxShape.circle,
        border: Border.all(color: active ? AppTheme.night : AppTheme.moonlight.withValues(alpha: 0.5), width: 1.4),
      ),
      alignment: Alignment.center,
      child: Text(
        _initials,
        style: AppTheme.ts(9, FontWeight.w800, color: active ? AppTheme.gold : AppTheme.moonlight),
      ),
    );
  }
}
