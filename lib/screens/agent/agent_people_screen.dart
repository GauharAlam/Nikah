import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app_router.dart';
import '../../data/backend.dart';
import '../../l10n/app_strings.dart';
import '../../models/agent_desk.dart';
import '../../providers/app_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_snacks.dart';
import '../../widgets/frames.dart';
import '../../widgets/tab_bar_inset.dart';
import '../expert/desk_parts.dart' show DeskNote, deskOutlined;
import 'agent_parts.dart';

/// Which people the list shows.
enum _Show { all, waiting, going, live }

/// The first page of an agent: their points, and everyone they added with the
/// step each is at.
class AgentPeopleScreen extends StatefulWidget {
  const AgentPeopleScreen({super.key});

  @override
  State<AgentPeopleScreen> createState() => _AgentPeopleScreenState();
}

class _AgentPeopleScreenState extends State<AgentPeopleScreen> {
  _Show _show = _Show.all;

  static const Map<_Show, Set<AgentStep>> _steps = <_Show, Set<AgentStep>>{
    _Show.waiting: <AgentStep>{AgentStep.waiting},
    _Show.going: <AgentStep>{AgentStep.filling, AgentStep.checking},
    _Show.live: <AgentStep>{AgentStep.live},
  };

  void _toggle(_Show s) => setState(() => _show = _show == s ? _Show.all : s);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AgentLoader(
        builder: (BuildContext context, AppStore store, AgentDesk desk) {
          final Set<AgentStep>? only = _steps[_show];
          final List<AgentPerson> people =
              only == null ? desk.people : desk.people.where((AgentPerson p) => only.contains(p.step)).toList();
          return SafeArea(
            bottom: false,
            child: RefreshIndicator(
              onRefresh: store.refreshAgentDesk,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + tabBarInset(context)),
                children: <Widget>[
                  _Hello(name: desk.name, unread: store.unreadNotificationCount),
                  const SizedBox(height: 16),
                  _Points(desk),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      for (final (int i, (_Show, String) c) in <(_Show, String)>[
                        (_Show.waiting, tr('Waiting')),
                        (_Show.going, tr('In progress')),
                        (_Show.live, tr('Live')),
                      ].indexed) ...<Widget>[
                        if (i > 0) const SizedBox(width: 10),
                        Expanded(
                          child: _Count(
                            key: Key('agent_count_${c.$1.name}'),
                            count: desk.count(_steps[c.$1]!),
                            label: c.$2,
                            selected: _show == c.$1,
                            onTap: () => _toggle(c.$1),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    key: const Key('agent_add'),
                    label: tr('Add a person'),
                    icon: Icons.person_add_alt_1_rounded,
                    onPressed: desk.full ? null : () => unawaited(context.push(AppRoutes.agentAdd)),
                  ),
                  if (desk.full) ...<Widget>[
                    const SizedBox(height: 10),
                    DeskNote(
                      trArgs('{n} people are still waiting to say yes. Remind them, or remove someone, and you can add more.',
                          <String, Object>{'n': desk.waiting}),
                      warn: true,
                    ),
                  ],
                  const SizedBox(height: 22),
                  if (desk.people.isEmpty) ...<Widget>[
                    Text(tr('How it works'), style: AppTheme.ts(16.5, FontWeight.w800, color: AppTheme.slate900)),
                    const SizedBox(height: 14),
                    ...agentHowItWorks(desk),
                  ] else ...<Widget>[
                    Text(tr('People you added'), style: AppTheme.ts(16.5, FontWeight.w800, color: AppTheme.slate900)),
                    if (people.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 26),
                        child: Text(tr('Nobody is at this step now.'), textAlign: TextAlign.center, style: AppTheme.bodySmall),
                      ),
                    for (final AgentPerson p in people) ...<Widget>[
                      const SizedBox(height: 10),
                      _PersonRow(p, onTap: () => unawaited(_openPerson(context, p, desk))),
                    ],
                  ],
                  if (desk.refused > 0) ...<Widget>[
                    const SizedBox(height: 18),
                    Text(
                      desk.refused == 1 ? tr('1 person said no.') : trArgs('{n} people said no.', <String, Object>{'n': desk.refused}),
                      key: const Key('agent_refused'),
                      textAlign: TextAlign.center,
                      style: AppTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openPerson(BuildContext context, AgentPerson p, AgentDesk desk) => showModalBottomSheet<void>(
        context: context,
        // Over the tab bar, not behind it.
        useRootNavigator: true,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: Colors.white,
        builder: (_) => _PersonSheet(person: p, desk: desk),
      );
}

class _Hello extends StatelessWidget {
  const _Hello({required this.name, required this.unread});

  final String name;
  final int unread;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        PersonCircle(name: name, size: 50),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(tr('Assalamu alaikum'), style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate600)),
              Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.ts(18, FontWeight.w800, color: AppTheme.slate900, height: 1.3),
              ),
              Text(tr('MyQalb agent'), style: AppTheme.ts(12.5, FontWeight.w700, color: AppTheme.brand)),
            ],
          ),
        ),
        IconButton(
          key: const Key('agent_bell'),
          tooltip: tr('Notifications'),
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: AppTheme.slate200),
            minimumSize: const Size(46, 46),
          ),
          onPressed: () => AppNav.pushOnce(GoRouter.of(context), AppRoutes.notifications),
          icon: Badge(
            isLabelVisible: unread > 0,
            backgroundColor: AppTheme.danger,
            smallSize: 9,
            child: const Icon(Icons.notifications_none_rounded, color: AppTheme.night),
          ),
        ),
      ],
    );
  }
}

/// The points so far, and how one is earned.
class _Points extends StatelessWidget {
  const _Points(this.desk);

  final AgentDesk desk;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(gradient: AppTheme.brandWash, borderRadius: BorderRadius.circular(24)),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(tr('Your points'), style: AppTheme.ts(13, FontWeight.w700, color: AppTheme.moonlight)),
                Text('${desk.points}', key: const Key('agent_points'), style: AppTheme.serif(44, color: Colors.white, height: 1.15)),
                if (desk.pointsEach > 0) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    trArgs('{points} points for each profile that is live for {days} days',
                        <String, Object>{'points': desk.pointsEach, 'days': desk.liveDays}),
                    style: AppTheme.ts(13, FontWeight.w500, color: Colors.white, height: 1.4),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          const Icon(Icons.star_rounded, size: 54, color: AppTheme.goldAccent),
        ],
      ),
    );
  }
}

/// How many are at a step. A tap shows only them, and a second tap everyone.
class _Count extends StatelessWidget {
  const _Count({super.key, required this.count, required this.label, required this.selected, required this.onTap});

  final int count;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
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
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 6),
            child: Column(
              children: <Widget>[
                Text('$count', style: AppTheme.ts(21, FontWeight.w800, color: AppTheme.night)),
                const SizedBox(height: 2),
                Text(label, textAlign: TextAlign.center, style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.slate600)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow(this.person, {required this.onTap});

  final AgentPerson person;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: Key('agent_person_${person.id}'),
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 13, 8, 13),
      child: Row(
        children: <Widget>[
          PersonCircle(name: person.name, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  person.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900),
                ),
                Text(
                  <String>[if (person.age != null) '${person.age}', if (person.city.isNotEmpty) person.city].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500),
                ),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    AgentStepPill(person.step),
                    if (person.points > 0)
                      Text(trArgs('+{n} points', <String, Object>{'n': person.points}),
                          style: AppTheme.ts(12, FontWeight.w800, color: AppTheme.goldDeep)),
                  ],
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppTheme.slate400),
        ],
      ),
    );
  }
}

/// One person: where they are, what they allow to be seen, and what the agent
/// can do to help them on.
class _PersonSheet extends StatefulWidget {
  const _PersonSheet({required this.person, required this.desk});

  final AgentPerson person;
  final AgentDesk desk;

  @override
  State<_PersonSheet> createState() => _PersonSheetState();
}

class _PersonSheetState extends State<_PersonSheet> {
  Future<AgentCounts?>? _counts;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.person.showsCounts) _counts = context.read<AppStore>().agentCounts(widget.person.id);
  }

  Future<void> _remove() async {
    final AgentPerson p = widget.person;
    final AppStore store = context.read<AppStore>();
    final bool? sure = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(trArgs('Remove {name}?', <String, Object>{'name': p.firstName})),
        content: Text(tr('What you wrote is deleted, and the link will not work for them any more. You can add them again.')),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('Keep'))),
          TextButton(key: const Key('agent_remove_yes'), onPressed: () => Navigator.of(ctx).pop(true), child: Text(tr('Remove'))),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await store.removeAgentPerson(p.id);
      if (mounted) Navigator.of(context).pop();
    } on Object catch (e) {
      if (!mounted) return;
      showAppSnack(context, e is BackendException ? e.message : 'Something went wrong. Please try again.');
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AgentPerson p = widget.person;
    final AgentDesk desk = widget.desk;
    final bool waiting = p.step == AgentStep.waiting;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                PersonCircle(name: p.name, size: 54),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(p.name, style: AppTheme.ts(18, FontWeight.w800, color: AppTheme.slate900)),
                      Text(
                        <String>[
                          if (p.age != null) '${p.age}',
                          if (p.city.isNotEmpty) p.city,
                          if (p.hint.isNotEmpty) trArgs('number ends with {hint}', <String, Object>{'hint': p.hint}),
                        ].join(' · '),
                        style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate500, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (p.step == AgentStep.private)
              DeskNote(trArgs('{name} keeps this private. You do not see more.', <String, Object>{'name': p.firstName}),
                  icon: Icons.lock_outline_rounded)
            else if (p.step == AgentStep.notLive)
              DeskNote(tr('This profile is not live now. They can ask our team about it in the app.'))
            else
              _Track(p.step),
            if (waiting) ...<Widget>[
              const SizedBox(height: 14),
              DeskNote(
                p.daysLeft(DateTime.now()) == 1
                    ? tr('1 day left to say yes. After that, what you wrote is deleted.')
                    : trArgs('{n} days left to say yes. After that, what you wrote is deleted.',
                        <String, Object>{'n': p.daysLeft(DateTime.now())}),
                icon: Icons.schedule_rounded,
              ),
            ],
            if (_counts != null) ...<Widget>[const SizedBox(height: 16), _Counts(_counts!)],
            if (p.points > 0) ...<Widget>[
              const SizedBox(height: 14),
              DeskNote(trArgs('You got {n} points for this profile.', <String, Object>{'n': p.points}), icon: Icons.star_rounded),
            ],
            if (waiting || p.step == AgentStep.filling) ...<Widget>[
              const SizedBox(height: 18),
              SendOnWhatsApp(
                label: waiting ? tr('Send the link again') : tr('Remind them on WhatsApp'),
                text: waiting
                    ? agentInvite(name: p.name, hint: p.hint, agent: desk.name)
                    : agentReminder(name: p.name, agent: desk.name),
              ),
            ],
            if (waiting)
              OutlinedButton(
                key: const Key('agent_remove'),
                style: deskOutlined,
                onPressed: _busy ? null : () => unawaited(_remove()),
                child: Text(_busy ? tr('Please wait…') : tr('Remove from my list')),
              ),
          ],
        ),
      ),
    );
  }
}

/// From added to live, as a line of steps.
class _Track extends StatelessWidget {
  const _Track(this.step);

  final AgentStep step;

  @override
  Widget build(BuildContext context) {
    final List<String> names = <String>[tr('You added them'), tr('They said yes'), tr('They fill in the form'), tr('Our team checks it'), tr('Live')];
    // How many are behind them. The next one is where they are now.
    final int done = switch (step) {
      AgentStep.filling => 2,
      AgentStep.checking => 3,
      AgentStep.live => 5,
      _ => 1,
    };
    return Column(
      children: <Widget>[
        for (final (int i, String name) in names.indexed)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Column(
                  children: <Widget>[
                    Icon(
                      i < done
                          ? Icons.check_circle_rounded
                          : i == done
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_unchecked_rounded,
                      size: 22,
                      color: i < done ? AppTheme.success : (i == done ? AppTheme.goldAccent : AppTheme.slate300),
                    ),
                    if (i < names.length - 1)
                      Expanded(
                        child: Container(
                          width: 2,
                          constraints: const BoxConstraints(minHeight: 14),
                          color: i < done - 1 ? AppTheme.success : AppTheme.slate200,
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 1, bottom: 12),
                    child: Text(
                      // Not "They said yes" before they did.
                      i == done && step == AgentStep.waiting ? tr('Waiting for a yes') : name,
                      style: AppTheme.ts(14, i == done ? FontWeight.w800 : FontWeight.w600,
                          color: i <= done ? AppTheme.slate900 : AppTheme.slate500),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Numbers only: never who, and never what was answered.
class _Counts extends StatelessWidget {
  const _Counts(this.counts);

  final Future<AgentCounts?> counts;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AgentCounts?>(
      future: counts,
      builder: (BuildContext context, AsyncSnapshot<AgentCounts?> snap) {
        final AgentCounts? c = snap.data;
        if (snap.connectionState != ConnectionState.done) return const LinearProgressIndicator();
        if (c == null) return const SizedBox.shrink();
        return Container(
          key: const Key('agent_person_counts'),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(color: AppTheme.slate100, borderRadius: BorderRadius.circular(18)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final (int n, String label) in <(int, String)>[
                (c.sent, tr('Proposals sent')),
                (c.received, tr('Proposals received')),
                (c.matches, tr('Matches')),
              ])
                Expanded(
                  child: Column(
                    children: <Widget>[
                      Text('$n', style: AppTheme.ts(19, FontWeight.w800, color: AppTheme.night)),
                      const SizedBox(height: 2),
                      Text(label, textAlign: TextAlign.center, style: AppTheme.ts(11.5, FontWeight.w600, color: AppTheme.slate600, height: 1.3)),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
