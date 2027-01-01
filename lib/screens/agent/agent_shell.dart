import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_strings.dart';
import '../../providers/app_store.dart';
import '../../widgets/app_snacks.dart';
import '../../widgets/glass_tab_bar.dart';

/// The app of someone who arranges marriages: People · My page. Nothing here
/// shows a profile, a proposal or a chat.
class AgentShell extends StatefulWidget {
  const AgentShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  State<AgentShell> createState() => _AgentShellState();
}

class _AgentShellState extends State<AgentShell> {
  static const Duration _exitWindow = Duration(seconds: 2);
  DateTime? _lastBack;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Someone may have gone a step further while the app was away.
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(context.read<AppStore>().refreshAgentDesk()));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// Back on the second tab returns to the people. Back there asks for a
  /// second press before leaving.
  void _onBack() {
    if (widget.shell.currentIndex != 0) {
      widget.shell.goBranch(0);
      return;
    }
    final DateTime now = DateTime.now();
    if (_lastBack != null && now.difference(_lastBack!) < _exitWindow) {
      SystemNavigator.pop();
      return;
    }
    _lastBack = now;
    showAppSnack(context, tr('Press back again to exit'));
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.inbox, StoreArea.session});
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        extendBody: true,
        body: widget.shell,
        bottomNavigationBar: GlassTabBar(
          tabs: <GlassTab>[
            GlassTab('agent_tab_people', tr('People'), Icons.groups_outlined, Icons.groups_rounded),
            // The team answers their messages, so an unread reply shows here.
            GlassTab('agent_tab_me', tr('My page'), Icons.person_outline_rounded, Icons.person_rounded, badge: store.supportUnread),
          ],
          index: widget.shell.currentIndex,
          onTap: (int i) => widget.shell.goBranch(i, initialLocation: true),
        ),
      ),
    );
  }
}
