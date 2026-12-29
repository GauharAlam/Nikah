import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app_router.dart';
import '../../l10n/app_strings.dart';
import '../../models/qa.dart';
import '../../models/team_work.dart';
import '../../providers/app_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/frames.dart';
import '../../widgets/load_states.dart';
import '../../widgets/menu_rows.dart';
import '../../widgets/qa_parts.dart';
import 'team_parts.dart';

/// "8 are waiting · 1 report", for the row that leads here.
String teamLine(TeamInbox? inbox) {
  if (inbox == null) return tr('Reports, profiles and questions');
  if (inbox.waiting == 0) return tr('Nothing is waiting');
  return <String>[
    _waiting(inbox.waiting),
    if (inbox.reports.length == 1) tr('1 report'),
    if (inbox.reports.length > 1) trArgs('{n} reports', <String, Object>{'n': inbox.reports.length}),
  ].join(' · ');
}

String _waiting(int n) => n == 1 ? tr('1 is waiting') : trArgs('{n} are waiting', <String, Object>{'n': n});

/// The row that leads to the Team page, on the pages of someone who is also a
/// member or an expert.
class TeamRow extends StatelessWidget {
  const TeamRow({super.key});

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.team, StoreArea.session});
    return MenuRow(
      key: const Key('open_team'),
      icon: Icons.fact_check_outlined,
      title: tr('Team'),
      subtitle: teamLine(store.teamInbox),
      lines: 2,
      badge: store.teamInbox?.waiting ?? 0,
      onTap: () => unawaited(context.push(AppRoutes.team)),
    );
  }
}

enum _Kind { all, reports, profiles, chats, questions }

/// One piece of work in the list.
class _Item {
  const _Item({
    required this.kind,
    required this.lead,
    required this.title,
    required this.line,
    required this.what,
    required this.link,
    this.at,
    this.tag,
    this.first = false,
  });

  final _Kind kind;
  final Widget lead;
  final String title;
  final String line;

  /// "Report", "New profile", "Chat" or "Question".
  final String what;
  final String link;
  final DateTime? at;
  final Widget? tag;

  /// Looked at before the others: someone may be in trouble, or a good member
  /// is hidden by mistake.
  final bool first;
}

/// Everything that waits for the team, in the order to do it.
class TeamHomeScreen extends StatelessWidget {
  const TeamHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final List<Widget> actions = <Widget>[
      IconButton(
        key: const Key('team_settings'),
        tooltip: tr('Team settings'),
        onPressed: () => unawaited(context.push(AppRoutes.teamSettings)),
        icon: const Icon(Icons.tune_rounded, color: AppTheme.night),
      ),
    ];
    return TeamGate(title: tr('Team'), actions: actions, builder: (_) => _TeamList(actions: actions));
  }
}

class _TeamList extends StatefulWidget {
  const _TeamList({required this.actions});

  final List<Widget> actions;

  @override
  State<_TeamList> createState() => _TeamListState();
}

class _TeamListState extends State<_TeamList> {
  _Kind _show = _Kind.all;

  @override
  void initState() {
    super.initState();
    // Others on the team work on the same list.
    unawaited(context.read<AppStore>().refreshTeam());
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.team, StoreArea.session});
    final TeamInbox? inbox = store.teamInbox;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: teamBar(context, tr('Team'), actions: widget.actions),
      body: inbox == null
          ? store.teamError == null
              ? const AppSkeleton()
              : ErrorState(message: tr(store.teamError!), onRetry: () => unawaited(store.refreshTeam()))
          : RefreshIndicator(onRefresh: store.refreshTeam, child: _list(context, inbox, admin: store.isAdmin)),
    );
  }

  Widget _list(BuildContext context, TeamInbox inbox, {required bool admin}) {
    final List<_Item> all = _items(inbox);
    final List<_Item> shown = _show == _Kind.all ? all : all.where((_Item i) => i.kind == _show).toList();
    final List<_Item> first = shown.where((_Item i) => i.first).toList();
    final List<_Item> then = shown.where((_Item i) => !i.first).toList();
    return ListView(
      key: const Key('team_list'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: <Widget>[
        _Hero(inbox: inbox, admin: admin, show: _show, onShow: (_Kind k) => setState(() => _show = k)),
        if (all.isEmpty)
          const _AllDone()
        else if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: QaEmpty(icon: Icons.done_all_rounded, text: tr('Nothing of this kind is waiting.')),
          )
        else ...<Widget>[
          if (first.isNotEmpty) _section(context, tr('Look at these first'), first),
          if (then.isNotEmpty) _section(context, first.isEmpty ? tr('Oldest first') : tr('Then these'), then),
        ],
        if (inbox.held.isNotEmpty && (_show == _Kind.all || _show == _Kind.reports)) ...<Widget>[
          const SizedBox(height: 22),
          MenuTitle(tr('Hidden now')),
          MenuGroup(
            children: <Widget>[
              for (final TeamHeld h in inbox.held)
                _Work(
                  key: Key('team_held_${h.uid}'),
                  item: _Item(
                    kind: _Kind.reports,
                    lead: PersonCircle(name: h.name, size: 44),
                    title: nameAndAge(h.name, h.age),
                    line: tr('Nobody sees them until you show them again.'),
                    what: h.city,
                    link: AppRoutes.teamProfile(h.uid),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 24),
        TeamNote(
          tr('Suspend, delete, credits, team and settings are on the admin website.'),
          icon: Icons.computer_rounded,
        ),
      ],
    );
  }

  Widget _section(BuildContext context, String title, List<_Item> items) => Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            MenuTitle(title),
            MenuGroup(children: <Widget>[for (final _Item i in items) _Work(key: ValueKey<String>(i.link), item: i)]),
          ],
        ),
      );
}

/// All the work as one list, oldest first.
List<_Item> _items(TeamInbox inbox) => <_Item>[
      for (final TeamReport r in inbox.reports)
        _Item(
          kind: _Kind.reports,
          lead: _Square(Icons.flag_outlined, red: r.high),
          title: nameAndAge(r.name, r.age),
          tag: r.high ? TeamTag.high(tr('High')) : r.held ? TeamTag.hidden(tr('Hidden')) : null,
          line: tr(r.reason),
          what: tr('Reported'),
          at: r.at,
          link: AppRoutes.teamReport(r.id),
          first: r.high,
        ),
      for (final TeamProfileRow p in inbox.profiles)
        _Item(
          kind: _Kind.profiles,
          lead: PersonCircle(name: p.name, size: 44),
          title: nameAndAge(p.name, p.age),
          tag: p.live ? null : TeamTag.hidden(tr('Hidden')),
          line: p.holdReasons.isNotEmpty
              ? tr(p.holdReasons.first)
              : p.files.isNotEmpty
              ? p.files.map(teamFileName).join(', ')
              : <String>[if (p.work.isNotEmpty) tr(p.work), if (p.city.isNotEmpty) p.city].join(', '),
          what: teamProfileKind(p.kind),
          at: p.at,
          link: p.kind == TeamProfileKind.files ? AppRoutes.teamFiles(p.uid) : AppRoutes.teamProfile(p.uid),
          first: p.holdReasons.isNotEmpty || (p.kind == TeamProfileKind.fresh && !p.live),
        ),
      for (final TeamChatRow c in inbox.chats)
        _Item(
          kind: _Kind.chats,
          lead: PersonCircle(name: c.name, size: 44),
          title: nameAndAge(c.name, c.age),
          line: c.text,
          what: tr('Chat'),
          at: c.at,
          link: AppRoutes.teamChat(c.uid),
        ),
      for (final TeamQuestion q in inbox.questions)
        _Item(
          kind: _Kind.questions,
          lead: _Square(categoryIcon(q.category)),
          title: switch (ExpertKind.of(q.madhab)) {
            ExpertKind.scholar => tr('For a scholar'),
            ExpertKind.legal => tr('For a lawyer'),
            ExpertKind.advisor => tr('For an advisor'),
          },
          line: q.text,
          what: tr('Question'),
          at: q.at,
          link: AppRoutes.teamQuestion(q.id),
        ),
    ]..sort((_Item a, _Item b) => (a.at ?? DateTime(0)).compareTo(b.at ?? DateTime(0)));

/// How much waits, and what to show of it.
class _Hero extends StatelessWidget {
  const _Hero({required this.inbox, required this.admin, required this.show, required this.onShow});

  final TeamInbox inbox;
  final bool admin;
  final _Kind show;
  final ValueChanged<_Kind> onShow;

  String get _oldest {
    final DateTime? at = inbox.oldest;
    if (at == null) return tr('New work shows here by itself.');
    final Duration d = DateTime.now().difference(at);
    return switch (d) {
      _ when d.inHours < 1 => tr('The oldest one came just now'),
      _ when d.inHours == 1 => tr('The oldest one came 1 hour ago'),
      _ when d.inDays < 1 => trArgs('The oldest one came {n} hours ago', <String, Object>{'n': d.inHours}),
      _ when d.inDays == 1 => tr('The oldest one has waited 1 day'),
      _ => trArgs('The oldest one has waited {n} days', <String, Object>{'n': d.inDays}),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 12),
      decoration: BoxDecoration(gradient: AppTheme.brandWash, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  inbox.waiting == 0 ? tr('Nothing is waiting') : _waiting(inbox.waiting),
                  style: AppTheme.serif(27, color: Colors.white, height: 1.15),
                ),
                const SizedBox(height: 3),
                Text(_oldest, style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.gold, height: 1.4)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              _cell(_Kind.all, tr('All'), inbox.waiting),
              _cell(_Kind.reports, tr('Reports'), inbox.reports.length),
              _cell(_Kind.profiles, tr('Profiles'), inbox.profiles.length),
              if (admin) _cell(_Kind.chats, tr('Chats'), inbox.chats.length),
              _cell(_Kind.questions, tr('Q&A'), inbox.questions.length),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cell(_Kind kind, String label, int n) {
    final bool on = kind == show;
    return Expanded(
      child: Semantics(
        selected: on,
        button: true,
        child: Material(
          color: on ? AppTheme.gold : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key('team_show_${kind.name}'),
            onTap: () => onShow(kind),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 3),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text('$n', style: AppTheme.ts(18, FontWeight.w800, color: on ? AppTheme.night : Colors.white, height: 1.2)),
                      Text(label, style: AppTheme.ts(11.5, FontWeight.w600, color: on ? AppTheme.night : AppTheme.gold)),
                    ],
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

class _Work extends StatelessWidget {
  const _Work({super.key, required this.item});

  final _Item item;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => AppNav.pushOnce(GoRouter.of(context), item.link),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 13, 8, 13),
        child: Row(
          children: <Widget>[
            item.lead,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900),
                        ),
                      ),
                      if (item.tag != null) ...<Widget>[const SizedBox(width: 8), item.tag!],
                    ],
                  ),
                  if (item.line.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      item.line,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate600),
                    ),
                  ],
                  const SizedBox(height: 2),
                  Text(teamKindAndTime(item.what, item.at), style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.slate500)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppTheme.slate400),
          ],
        ),
      ),
    );
  }
}

class _Square extends StatelessWidget {
  const _Square(this.icon, {this.red = false});

  final IconData icon;
  final bool red;

  @override
  Widget build(BuildContext context) => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(color: red ? AppTheme.dangerBg : AppTheme.brandSoft, borderRadius: BorderRadius.circular(13)),
        child: Icon(icon, size: 22, color: red ? AppTheme.danger : AppTheme.brand),
      );
}

class _AllDone extends StatelessWidget {
  const _AllDone();

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const Key('team_all_done'),
      padding: const EdgeInsets.symmetric(vertical: 58, horizontal: 12),
      child: Column(
        children: <Widget>[
          const TeamTick(),
          const SizedBox(height: 22),
          Text(tr('All done, alhamdulillah'), textAlign: TextAlign.center, style: AppTheme.serif(24, color: AppTheme.night)),
          const SizedBox(height: 8),
          Text(
            tr('We send you a notification when something new comes.'),
            textAlign: TextAlign.center,
            style: AppTheme.ts(14, FontWeight.w500, color: AppTheme.slate600, height: 1.5),
          ),
        ],
      ),
    );
  }
}
