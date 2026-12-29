import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/backend.dart';
import '../../l10n/app_strings.dart';
import '../../models/qa.dart';
import '../../models/team_work.dart';
import '../../providers/app_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/load_states.dart';
import '../../widgets/menu_rows.dart';
import '../../widgets/qa_parts.dart';
import 'team_parts.dart';

/// The same sentences as on the admin website (`DECLINE_TEMPLATES` in `admin/src/qa.ts`).
const List<String> teamDeclineReasons = <String>[
  'This is about your own case. Please meet a local mufti or Darul Qaza, who can hear all the details.',
  'This needs your own lawyer or the free Legal Services Authority in your district, who can see your papers.',
  'This is outside what our scholars answer here: marriage, family and the basics of deen.',
  "This needs someone who can meet you in person. If you feel unsafe at home, call the women's helpline 181 or the police at 112.",
  'This question is already answered. Please search the answers first.',
  'Please ask it without names or details that could identify someone.',
];

const List<String> _desks = <String>[...qaMadhabs, qaLegal, qaAdvisor];

/// A community question before an expert sees it: is it clean, and does it go
/// to the right people? The team never writes the answer.
class TeamQuestionScreen extends StatelessWidget {
  const TeamQuestionScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) => TeamGate(title: tr('Question'), builder: (_) => _Question(id: id));
}

class _Question extends StatefulWidget {
  const _Question({required this.id});

  final String id;

  @override
  State<_Question> createState() => _QuestionState();
}

class _QuestionState extends State<_Question> with TeamBusy<_Question> {
  /// What the team chose instead of what the member chose.
  String? _madhab;
  String? _category;

  /// Stays on screen while the page closes, when the list has it no more.
  TeamQuestion? _last;

  Future<void> _accept(TeamQuestion q, String madhab, String category) async {
    final bool ok = await run((Backend b) => b.decideQuestion(q.id, action: 'accept', madhab: madhab, category: category));
    if (ok && mounted) await leave(tr('Sent. They get a notification now.'));
  }

  Future<void> _decline(TeamQuestion q) async {
    final String? reason = await askTeamReason(
      context,
      title: tr('Why can it not be taken?'),
      line: tr('The person who asked reads this. You do not see who they are.'),
      ready: teamDeclineReasons,
      send: tr('Decline this question'),
    );
    if (reason == null || !mounted) return;
    final bool ok = await run((Backend b) => b.decideQuestion(q.id, action: 'decline', reason: reason));
    if (ok && mounted) await leave(tr('Declined.'));
  }

  Future<String?> _pick(String title, List<String> keys, String now, String Function(String) name) => showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.white,
        builder: (BuildContext context) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Text(title, style: AppTheme.serif(22, color: AppTheme.night)),
                ),
                for (final String k in keys)
                  ListTile(
                    key: Key('team_pick_$k'),
                    title: Text(name(k), style: AppTheme.ts(15, k == now ? FontWeight.w800 : FontWeight.w600, color: AppTheme.slate900)),
                    trailing: k == now ? const Icon(Icons.check_rounded, color: AppTheme.brand) : null,
                    selected: k == now,
                    onTap: () => Navigator.of(context).pop(k),
                  ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.team});
    final TeamInbox? inbox = store.teamInbox;
    if (inbox == null) {
      return Scaffold(
        backgroundColor: AppTheme.paper,
        appBar: teamBar(context, tr('Question')),
        body: store.teamError == null
            ? const AppSkeleton(rows: 3)
            : ErrorState(message: tr(store.teamError!), onRetry: () => unawaited(store.refreshTeam())),
      );
    }
    final TeamQuestion? q = inbox.question(widget.id) ?? (busy ? _last : null);
    if (q == null) return TeamGone(title: tr('Question'));
    _last = q;
    final String madhab = _madhab ?? q.madhab;
    final ExpertKind kind = ExpertKind.of(madhab);
    // A topic belongs to one kind of expert, so a change of who answers may need another.
    final String asked = _category ?? q.category;
    final String category = kind.topics.contains(asked) ? asked : kind.topics.first;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: teamBar(context, tr('Question')),
      bottomNavigationBar: TeamActions(
        children: <Widget>[
          OutlinedButton(
            key: const Key('team_decline'),
            style: teamOutlined,
            onPressed: busy ? null : () => unawaited(_decline(q)),
            child: Text(tr('Decline'), textAlign: TextAlign.center),
          ),
          ElevatedButton(
            key: const Key('team_accept'),
            onPressed: busy ? null : () => unawaited(_accept(q, madhab, category)),
            child: Text(
              switch (kind) {
                ExpertKind.scholar => tr('Send to scholars'),
                ExpertKind.legal => tr('Send to lawyers'),
                ExpertKind.advisor => tr('Send to advisors'),
              },
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        children: <Widget>[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 6,
            children: <Widget>[
              q.public
                  ? QaPill(tr('Everyone can read it'), icon: Icons.public_rounded)
                  : QaPill(tr('Only the asker reads it'), icon: Icons.lock_outline_rounded),
              Text(qaAgo(q.at), style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate500)),
            ],
          ),
          const SizedBox(height: 16),
          SelectableText.rich(
            teamMarked(q.text, AppTheme.serif(q.text.length > 220 ? 19 : 24, color: AppTheme.night, height: 1.35)),
          ),
          const SizedBox(height: 22),
          MenuGroup(
            children: <Widget>[
              _Choice(
                key: const Key('team_who'),
                icon: expertKindIcon(kind),
                label: tr('Who answers'),
                value: expertRole(madhab),
                onTap: () async {
                  final String? next = await _pick(tr('Who answers'), _desks, madhab, expertRole);
                  if (next != null && mounted) setState(() => _madhab = next);
                },
              ),
              _Choice(
                key: const Key('team_topic'),
                icon: categoryIcon(category),
                label: tr('Topic'),
                value: categoryName(category),
                onTap: () async {
                  final String? next = await _pick(tr('Topic'), kind.topics, category, categoryName);
                  if (next != null && mounted) setState(() => _category = next);
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          TeamNote(tr('Check that no name, number or address is in the question. You cannot see who asked.')),
          const SizedBox(height: 12),
          TeamNote(tr('You only pass the question on. An expert writes the answer.'), icon: Icons.menu_book_rounded),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.icon, required this.label, required this.value, required this.onTap});

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 21, color: AppTheme.brand),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(label, style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.slate500)),
                    Text(value, style: AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.slate900)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(tr('Change'), style: AppTheme.ts(13, FontWeight.w700, color: AppTheme.goldDeep)),
            ],
          ),
        ),
      );
}
