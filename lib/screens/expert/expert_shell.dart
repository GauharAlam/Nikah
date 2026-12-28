import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_strings.dart';
import '../../models/expert_desk.dart';
import '../../providers/app_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snacks.dart';
import '../../widgets/glass_tab_bar.dart';

/// The app of a scholar, legal expert or relationship advisor: Questions ·
/// My answers · My page. Nothing here shows a member or a match.
class ExpertShell extends StatefulWidget {
  const ExpertShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  State<ExpertShell> createState() => _ExpertShellState();
}

class _ExpertShellState extends State<ExpertShell> {
  static const Duration _exitWindow = Duration(seconds: 2);
  DateTime? _lastBack;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Questions may have come, or gone to someone else, while the app was away.
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(context.read<AppStore>().refreshExpertDesk()));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// Back on another tab returns to the questions. Back there asks for a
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
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.expert, StoreArea.inbox, StoreArea.session});
    final ExpertDesk? desk = store.expertDesk;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        extendBody: true,
        backgroundColor: AppTheme.paper,
        body: widget.shell,
        bottomNavigationBar: GlassTabBar(
          tabs: <GlassTab>[
            GlassTab('desk_tab_questions', tr('Questions'), Icons.inbox_outlined, Icons.inbox_rounded, badge: desk?.open.length ?? 0),
            GlassTab('desk_tab_answers', tr('My answers'), Icons.check_circle_outline_rounded, Icons.check_circle_rounded),
            // The team answers their messages, so an unread reply shows here.
            GlassTab('desk_tab_me', tr('My page'), Icons.person_outline_rounded, Icons.person_rounded, badge: store.supportUnread),
          ],
          index: widget.shell.currentIndex,
          onTap: (int i) => widget.shell.goBranch(i, initialLocation: true),
        ),
      ),
    );
  }
}
