import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// A page opened inside a tab, such as Activity in Journey.
///
/// It opens and closes like any other page. When the member comes back to the
/// tab from another one and it is closed for them, it goes at once: it must not
/// be seen sliding away over the tab's main page.
class TabPage<T> extends MaterialPage<T> {
  TabPage(GoRouterState state, Widget child)
      : super(
          key: state.pageKey,
          name: state.name ?? state.path,
          restorationId: state.pageKey.value,
          child: child,
        );

  /// True only for the frame in which the open tab changes. Set by HomeShell.
  static bool switchingTab = false;

  @override
  Route<T> createRoute(BuildContext context) => _TabPageRoute<T>(this);
}

class _TabPageRoute<T> extends PageRoute<T> with MaterialRouteTransitionMixin<T> {
  _TabPageRoute(TabPage<T> page) : super(settings: page);

  @override
  Widget buildContent(BuildContext context) => (settings as TabPage<T>).child;

  @override
  bool get maintainState => true;

  // Read by MaterialRouteTransitionMixin at the moment the page closes.
  @override
  Duration get reverseTransitionDuration =>
      TabPage.switchingTab ? Duration.zero : super.reverseTransitionDuration;
}
