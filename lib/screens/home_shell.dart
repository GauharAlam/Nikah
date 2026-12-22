import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snacks.dart';
import '../widgets/own_avatar.dart';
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

    final List<_Tab> tabs = <_Tab>[
      _Tab('tab_today', tr('Today'), Icons.nightlight_outlined, Icons.nightlight_round),
      _Tab('tab_proposals', tr('Proposals'), Icons.favorite_border_rounded, Icons.favorite_rounded, badge: pending),
      // Activity lives inside Journey, so new visitors show on its badge.
      _Tab('tab_journey', tr('Journey'), Icons.route_outlined, Icons.route_rounded, badge: store.newVisitorCount),
      // Questions answered by verified scholars.
      _Tab('tab_community', tr('Community'), Icons.groups_outlined, Icons.groups_rounded),
      // The chat with our team opens from Me, so its unread replies show here.
      _Tab('tab_me', tr('Me'), null, null,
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
                    child: _SlidingTabs(
                      tabs: tabs,
                      index: shell.currentIndex,
                      onTap: _openTab,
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
  const _Tab(this.key, this.label, this.icon, this.activeIcon, {this.badge = 0, this.name, this.photo});

  final String key;
  final String label;
  final IconData? icon;
  final IconData? activeIcon;
  final int badge;

  /// For the Me tab: the member's round photo, or their initials, stand in
  /// for an icon.
  final String? name;
  final String? photo;
}

/// The tabs, with one green pill behind the open tab. On a tap the pill
/// glides to the new tab instead of jumping: it stretches a little and turns
/// see-through on the way, like glass, and is solid again when it lands.
class _SlidingTabs extends StatefulWidget {
  const _SlidingTabs({required this.tabs, required this.index, required this.onTap});

  final List<_Tab> tabs;
  final int index;
  final ValueChanged<int> onTap;

  @override
  State<_SlidingTabs> createState() => _SlidingTabsState();
}

class _SlidingTabsState extends State<_SlidingTabs> with SingleTickerProviderStateMixin {
  static const Duration _glide = Duration(milliseconds: 460);

  late final AnimationController _move = AnimationController(vsync: this, duration: _glide, value: 1);
  late double _from = widget.index.toDouble();
  late double _to = widget.index.toDouble();

  /// Where the pill is now, in tabs from the left.
  double get _at => lerpDouble(_from, _to, Curves.easeInOutCubic.transform(_move.value))!;

  @override
  void didUpdateWidget(_SlidingTabs old) {
    super.didUpdateWidget(old);
    if (widget.index == old.index) return;
    // Starts from wherever it is, even halfway through another glide.
    _from = _at;
    _to = widget.index.toDouble();
    final bool still = MediaQuery.of(context).disableAnimations;
    // A longer trip takes a little longer, so the speed feels the same.
    final double tabs = (_to - _from).abs();
    _move.duration = still ? Duration.zero : _glide * (0.75 + 0.12 * tabs);
    _move.forward(from: 0);
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double slot = box.maxWidth / widget.tabs.length;
        return Stack(
          children: <Widget>[
            AnimatedBuilder(
              animation: _move,
              builder: (BuildContext context, _) {
                // 0 at rest, 1 halfway through the glide.
                final double flight = math.sin(math.pi * _move.value);
                return Positioned(
                  left: _at * slot,
                  top: 0,
                  bottom: 0,
                  width: slot,
                  child: IgnorePointer(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Container(
                          key: const Key('tab_pill'),
                          width: 44 + 14 * flight,
                          height: 30,
                          decoration: BoxDecoration(
                            color: AppTheme.goldAccent.withValues(alpha: 1 - 0.6 * flight),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.7 * flight), width: 1.2),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: AppTheme.goldAccent.withValues(alpha: 0.35 * (1 - flight)),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 3),
                        // Keeps the pill level with the icons at any text size.
                        Opacity(
                          opacity: 0,
                          child: Text(
                            widget.tabs[widget.index].label,
                            maxLines: 1,
                            softWrap: false,
                            style: AppTheme.ts(10.5, FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            Row(
              children: <Widget>[
                for (int i = 0; i < widget.tabs.length; i++)
                  Expanded(
                    child: _TabButton(
                      tab: widget.tabs[i],
                      active: i == widget.index,
                      onTap: () => widget.onTap(i),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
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
        ? OwnAvatar(
            key: const Key('tab_me_avatar'),
            name: tab.name!,
            photo: tab.photo,
            size: 26,
            ringColor: active ? AppTheme.night : AppTheme.moonlight.withValues(alpha: 0.5),
            ringWidth: 1.4,
          )
        : TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: active ? AppTheme.night : tint),
            duration: const Duration(milliseconds: 320),
            builder: (_, Color? color, _) => Icon(active ? tab.activeIcon : tab.icon, size: 22, color: color),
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
            // The green pill behind the open tab is drawn by _SlidingTabs.
            AnimatedScale(
              scale: active ? 1.08 : 1,
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutBack,
              child: SizedBox(width: 44, height: 30, child: Center(child: icon)),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 320),
              style: AppTheme.ts(
                10.5,
                active ? FontWeight.w800 : FontWeight.w600,
                color: active ? AppTheme.night : AppTheme.slate600,
              ),
              child: Text(
                tab.label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
