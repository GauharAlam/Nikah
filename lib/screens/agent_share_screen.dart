import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../models/agent_desk.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snacks.dart';

/// A member who was brought by an agent chooses what that agent sees.
class AgentShareScreen extends StatefulWidget {
  const AgentShareScreen({super.key});

  @override
  State<AgentShareScreen> createState() => _AgentShareScreenState();
}

class _AgentShareScreenState extends State<AgentShareScreen> {
  /// Chosen now, until the account says so too.
  AgentShare? _chosen;
  bool _busy = false;

  Future<void> _choose(AgentShare share) async {
    if (_busy) return;
    final AgentShare? before = _chosen;
    setState(() {
      _chosen = share;
      _busy = true;
    });
    try {
      await context.read<AppStore>().setAgentShare(share);
      if (mounted) showSuccessSnack(context, tr('Saved'));
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _chosen = before);
      showAppSnack(context, e is BackendException ? e.message : 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AgentLink? link = context.watchStore(const <StoreArea>{StoreArea.session}).agentLink;
    final AgentShare now = _chosen ?? link?.share ?? AgentShare.status;
    return Scaffold(
      appBar: AppBar(title: Text(tr('What my agent sees'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: <Widget>[
          if (link != null)
            Text(
              trArgs('{agent} added you to MyQalb. They never see your chats, photos, number, ID, or whom you like.',
                  <String, Object>{'agent': link.name}),
              style: AppTheme.body,
            ),
          const SizedBox(height: 18),
          for (final (AgentShare share, String title, String body) in <(AgentShare, String, String)>[
            (AgentShare.status, tr('Only my step'), tr('If my profile is being filled in, checked or live.')),
            (AgentShare.counts, tr('My step and my numbers'), tr('Also how many proposals and matches I have. Never with whom.')),
            (AgentShare.none, tr('Nothing'), tr('Only the name and city they wrote stay on their list.')),
          ]) ...<Widget>[
            _Choice(
              key: Key('agent_share_${share.name}'),
              title: title,
              body: body,
              selected: share == now,
              onTap: () => unawaited(_choose(share)),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.title, required this.body, required this.selected, required this.onTap});

  final String title;
  final String body;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: Material(
        color: selected ? AppTheme.brandSoft : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: selected ? AppTheme.brand : AppTheme.slate200, width: selected ? 1.6 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: <Widget>[
                Icon(
                  selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                  color: selected ? AppTheme.brand : AppTheme.slate400,
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title, style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900)),
                      const SizedBox(height: 2),
                      Text(body, style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate600, height: 1.4)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
