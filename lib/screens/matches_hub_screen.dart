// Journey tab, a dashboard of every match: how many there are, what needs the
// member now, and where each pair is on the way to nikah. Talking matches and
// shared numbers are two lists; chats are one tap away in the header.
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../models/match_profile.dart';
import '../models/nikah_journey.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_images.dart';
import '../widgets/arch.dart';
import '../widgets/chat_limit_sheet.dart';
import '../widgets/create_profile_gate.dart';
import '../widgets/empty_state.dart';
import '../widgets/tab_bar_inset.dart';
import '../widgets/icon_facts.dart';

/// Which list the Journey tab is showing.
enum _MatchMode { chats, contacts }

/// Journey tab of the home shell.
class MatchesHubScreen extends StatefulWidget {
  const MatchesHubScreen({super.key});

  @override
  State<MatchesHubScreen> createState() => _MatchesHubScreenState();
}

class _MatchesHubScreenState extends State<MatchesHubScreen> {
  _MatchMode _mode = _MatchMode.chats;

  Future<void> _unmatch(MatchProfile profile) => confirmEndChat(context, profile);

  Future<void> _showList(String title, List<MatchProfile> people, String empty) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(title, style: AppTheme.serif(22, color: AppTheme.night)),
            ),
            if (people.isEmpty)
              Padding(padding: const EdgeInsets.all(20), child: Text(empty, style: AppTheme.bodySmall)),
            for (final MatchProfile p in people)
              ListTile(
                title: Text(p.firstName),
                subtitle: IconFacts(<(IconData, String)>[(Icons.place_outlined, p.location)]),
                onTap: () {
                  Navigator.of(ctx).pop();
                  context.push(AppRoutes.matchDetail(p.id));
                },
              ),
          ],
        ),
      ),
    );
  }

  /// What needs the member now, most pressing first: someone asking for their
  /// number, unread messages, and a match who has gone a step ahead.
  List<_Nudge> _nudgesFor(AppStore store, List<MatchProfile> chats) {
    return <_Nudge>[
      // A yes that lapses unless the member makes room comes first.
      for (final MatchProfile p in store.waitingForMyRoom)
        _Nudge(
          key: Key('nudge_room_${p.id}'),
          icon: Icons.hourglass_top_rounded,
          text: trArgs('{name} accepted your proposal. End one conversation to start this one.',
              <String, Object>{'name': p.firstName}),
          action: tr('Make room'),
          onTap: () => showChatLimitSheet(context),
        ),
      for (final MatchProfile p in store.incomingContactRequests)
        _Nudge(
          key: Key('nudge_contact_${p.id}'),
          icon: Icons.phone_in_talk_outlined,
          text: trArgs('{name} asked to share numbers.', <String, Object>{'name': p.firstName}),
          action: tr('Answer'),
          onTap: () => context.go(AppRoutes.homeProposals),
        ),
      for (final MatchProfile p in chats)
        if (store.unreadCount(p.id) > 0)
          _Nudge(
            key: Key('nudge_unread_${p.id}'),
            icon: Icons.mark_chat_unread_outlined,
            text: store.unreadCount(p.id) == 1
                ? trArgs('{name} sent you a message.', <String, Object>{'name': p.firstName})
                : trArgs('{name} sent you {count} messages.',
                    <String, Object>{'name': p.firstName, 'count': store.unreadCount(p.id)}),
            action: tr('Reply'),
            onTap: () => context.push(AppRoutes.chat(p.id)),
          ),
      for (final MatchProfile p in chats)
        if ((store.theirJourneyStep(p.id)?.index ?? -1) > store.journeyStep(p.id).index)
          _Nudge(
            key: Key('nudge_step_${p.id}'),
            icon: Icons.directions_walk_rounded,
            text: trArgs('{name} has moved on to "{step}".', <String, Object>{
              'name': p.firstName,
              'step': tr(store.theirJourneyStep(p.id)!.title),
            }),
            action: tr('Catch up'),
            onTap: () => context.push(AppRoutes.journey(p.id)),
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{
      StoreArea.chat, StoreArea.connections, StoreArea.discovery, StoreArea.session, StoreArea.visitors,
    });
    final List<MatchProfile> chats = store.chatMatches;
    final List<MatchProfile> contacts = store.sharedContactProfiles;
    final bool isChats = _mode == _MatchMode.chats;
    final List<MatchProfile> list = isChats ? chats : contacts;
    final List<_Nudge> nudges = _nudgesFor(store, chats);

    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 24 + tabBarInset(context)),
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(tr('Journey'), style: AppTheme.serif(32, color: AppTheme.night, height: 1.15)),
                ),
                _HeaderButton(
                  key: const Key('journey_chats'),
                  tooltip: tr('Chats'),
                  icon: Icons.chat_bubble_outline_rounded,
                  onTap: () => context.push(AppRoutes.homeChats),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              tr('Every match, step by step toward nikah. Your families can join at any step.'),
              style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate500, height: 1.4),
            ),
            if (store.isExplorer) ...<Widget>[
              const SizedBox(height: 16),
              CreateProfileBanner(
                title: tr('Your journeys start here'),
                body: tr('When a proposal is accepted on both sides, you talk, involve your families and decide, step by step.'),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                // These two also choose which list shows below.
                _Stat(
                  key: const Key('matches_mode_chats'),
                  icon: Icons.forum_outlined,
                  value: chats.length,
                  label: tr('Talking'),
                  selected: isChats,
                  onTap: () => setState(() => _mode = _MatchMode.chats),
                ),
                const SizedBox(width: 10),
                _Stat(
                  key: const Key('matches_mode_contacts'),
                  icon: Icons.phone_in_talk_outlined,
                  value: contacts.length,
                  label: tr('Numbers shared'),
                  selected: !isChats,
                  onTap: () => setState(() => _mode = _MatchMode.contacts),
                ),
                const SizedBox(width: 10),
                _Stat(
                  key: const Key('journey_stat_needs_you'),
                  icon: Icons.notifications_active_outlined,
                  value: nudges.length,
                  label: tr('Need you'),
                  highlight: nudges.isNotEmpty,
                ),
              ],
            ),
            if (!store.isExplorer) ...<Widget>[
              const SizedBox(height: 12),
              _ChatRoom(
                used: store.chatRoomUsed,
                limit: store.chatLimit,
                onTap: () => showChatLimitSheet(context),
              ),
            ],
            if (nudges.isNotEmpty) ...<Widget>[
              const SizedBox(height: 14),
              _NeedsYou(nudges: nudges),
            ],
            const SizedBox(height: 12),
            _ActivityEntry(newVisitors: store.newVisitorCount, onTap: () => context.go(AppRoutes.journeyActivity)),
            if (!store.isExplorer) ...<Widget>[
              const SizedBox(height: 10),
              _AskScholarEntry(onTap: () => context.go(AppRoutes.qa)),
            ],
            const SizedBox(height: 6),
            Wrap(
              children: <Widget>[
                TextButton.icon(
                  key: const Key('pending_contacts'),
                  icon: const Icon(Icons.hourglass_empty_rounded, size: 16),
                  onPressed: () => _showList(
                    tr('Pending contact requests'),
                    store.pendingContacts,
                    tr('Nothing is waiting.'),
                  ),
                  label: Text('${tr('Pending')} (${store.pendingContacts.length})'),
                ),
                TextButton.icon(
                  key: const Key('closed_matches'),
                  icon: const Icon(Icons.archive_outlined, size: 16),
                  onPressed: () => _showList(
                    tr('Closed matches'),
                    store.closedMatches,
                    tr('No closed matches.'),
                  ),
                  label: Text('${tr('Closed')} (${store.closedMatches.length})'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (list.isEmpty)
              isChats
                  ? EmptyState(
                      icon: Icons.route_outlined,
                      title: tr('No matches yet'),
                      body: tr('When a proposal is accepted on both sides, your journey together starts here.'),
                      actionLabel: tr('See today\'s introductions'),
                      onAction: () => context.go(AppRoutes.homeDiscovery),
                    )
                  : EmptyState(
                      icon: Icons.phone_disabled_outlined,
                      title: tr('No shared contacts yet'),
                      body: tr('Contact details appear here once the other '
                          'person accepts a request.'),
                      actionLabel: tr('Review Requests'),
                      onAction: () => context.go(AppRoutes.homeProposals),
                    )
            else
              for (final MatchProfile p in list) ...<Widget>[
                _JourneyCard(
                  key: Key('match_deck_${p.id}'),
                  profile: p,
                  step: store.journeyStep(p.id),
                  theirStep: store.theirJourneyStep(p.id),
                  unread: store.unreadCount(p.id),
                  onMessage: () => context.push(AppRoutes.chat(p.id)),
                  onJourney: () => context.push(AppRoutes.journey(p.id)),
                  onUnmatch: () => _unmatch(p),
                  onOpen: () => context.push(AppRoutes.matchDetail(p.id)),
                ),
                const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({super.key, required this.tooltip, required this.icon, required this.onTap});

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(side: BorderSide(color: AppTheme.slate200)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 40, height: 40, child: Icon(icon, size: 20, color: AppTheme.night)),
        ),
      ),
    );
  }
}

/// One match: who, which step of the journey, and what to do next.
class _JourneyCard extends StatelessWidget {
  const _JourneyCard({
    super.key,
    required this.profile,
    required this.step,
    this.theirStep,
    required this.unread,
    required this.onMessage,
    required this.onJourney,
    required this.onUnmatch,
    required this.onOpen,
  });

  final MatchProfile profile;
  final JourneyStep step;

  /// Where the other person says they are, when they have said.
  final JourneyStep? theirStep;
  final int unread;
  final VoidCallback onMessage;
  final VoidCallback onJourney;
  final VoidCallback onUnmatch;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    const List<JourneyStep> steps = JourneyStep.values;
    final int at = steps.indexOf(step);
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppTheme.slate200),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: 64,
                    height: 80,
                    child: ArchFrame(
                      bottomRadius: 12,
                      borderColor: AppTheme.goldAccent,
                      borderWidth: 1.5,
                      child: profile.photosHidden || profile.imageUrl.trim().isEmpty
                          ? Container(
                              color: AppTheme.midnight,
                              alignment: const Alignment(0, 0.35),
                              child: Text(
                                profile.name.isEmpty ? '?' : profile.name.characters.first.toUpperCase(),
                                style: AppTheme.serif(30, color: AppTheme.gold),
                              ),
                            )
                          : AppNetworkImage(url: profile.imageUrl),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                '${profile.name}, ${profile.age}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.serif(20, color: AppTheme.night),
                              ),
                            ),
                            SizedBox(
                              width: 28,
                              height: 28,
                              child: PopupMenuButton<String>(
                                key: Key('match_more_${profile.id}'),
                                tooltip: tr('More'),
                                padding: EdgeInsets.zero,
                                iconSize: 20,
                                icon: const Icon(Icons.more_horiz_rounded, color: AppTheme.slate500),
                                onSelected: (_) => onUnmatch(),
                                itemBuilder: (_) => <PopupMenuEntry<String>>[
                                  PopupMenuItem<String>(
                                    key: Key('match_unmatch_${profile.id}'),
                                    value: 'unmatch',
                                    child: Text(tr('Unmatch')),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (unread > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 2, bottom: 2),
                            child: Container(
                                key: Key('unread_chip_${profile.id}'),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppTheme.rose,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  trArgs('{count} new', <String, Object>{'count': unread}),
                                  style: AppTheme.ts(10, FontWeight.w800, color: Colors.white),
                                ),
                              ),
                          ),
                        const SizedBox(height: 2),
                        IconFacts(
                          <(IconData, String)>[(Icons.work_outline_rounded, profile.profession), (Icons.place_outlined, profile.location)],
                          style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _Steps(key: Key('journey_steps_${profile.id}'), at: at, theirs: theirStep?.index),
              const SizedBox(height: 10),
              Text(
                trArgs('Step {n} of {total}: {title}', <String, Object>{
                  'n': at + 1,
                  'total': steps.length,
                  'title': tr(step.title),
                }),
                style: AppTheme.ts(13, FontWeight.w800, color: AppTheme.night),
              ),
              const SizedBox(height: 2),
              Text(
                at + 1 < steps.length
                    ? trArgs('Next: {title}', <String, Object>{'title': tr(steps[at + 1].title)})
                    : tr('The last step: decide together, with your families.'),
                style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500),
              ),
              if (theirStep != null && theirStep != step)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    trArgs('{name} is on step {n}.', <String, Object>{'name': profile.firstName, 'n': theirStep!.index + 1}),
                    key: Key('their_step_${profile.id}'),
                    style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.brand),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton.icon(
                      key: Key('match_msg_${profile.id}'),
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                      onPressed: onMessage,
                      icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17),
                      label: Text(tr('Message')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: Key('match_journey_${profile.id}'),
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                      onPressed: onJourney,
                      icon: const Icon(Icons.route_outlined, size: 17),
                      label: Text(tr('Journey')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A number on the dashboard, with what it counts.
class _Stat extends StatelessWidget {
  const _Stat({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.onTap,
    this.highlight = false,
    this.selected = false,
  });

  final IconData icon;
  final int value;
  final String label;
  final VoidCallback? onTap;
  final bool highlight;

  /// The list below is this one's.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final Color ink = highlight ? Colors.white : AppTheme.night;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: onTap != null,
        child: Material(
          color: highlight ? AppTheme.brand : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: highlight ? AppTheme.brand : (selected ? AppTheme.night : AppTheme.slate200),
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(icon, size: 20, color: highlight ? AppTheme.moonlight : AppTheme.brand),
                  const SizedBox(height: 8),
                  Text('$value', style: AppTheme.ts(24, FontWeight.w800, color: ink, height: 1)),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: AppTheme.ts(11.5, selected ? FontWeight.w800 : FontWeight.w600,
                          color: highlight
                              ? Colors.white.withValues(alpha: 0.85)
                              : (selected ? AppTheme.night : AppTheme.slate500)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How many of the member's conversation places are in use.
/// The way into Activity: who visited, the timeline and alerts.
class _ActivityEntry extends StatelessWidget {
  const _ActivityEntry({required this.newVisitors, required this.onTap});

  final int newVisitors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const Key('journey_activity'),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppTheme.slate200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: <Widget>[
              const Icon(Icons.visibility_outlined, size: 22, color: AppTheme.night),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(tr('Activity'), style: AppTheme.ts(15, FontWeight.w700, color: AppTheme.night)),
                    const SizedBox(height: 2),
                    Text(
                      tr('Who visited you, your timeline and alerts'),
                      style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500, height: 1.3),
                    ),
                  ],
                ),
              ),
              if (newVisitors > 0)
                Container(
                  key: const Key('journey_activity_new'),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: AppTheme.brand, borderRadius: BorderRadius.circular(99)),
                  child: Text(
                    newVisitors == 1
                        ? tr('1 new visitor')
                        : trArgs('{count} new visitors', <String, Object>{'count': newVisitors}),
                    style: AppTheme.ts(11, FontWeight.w800, color: Colors.white),
                  ),
                ),
              const Icon(Icons.chevron_right_rounded, color: AppTheme.slate400),
            ],
          ),
        ),
      ),
    );
  }
}

class _AskScholarEntry extends StatelessWidget {
  const _AskScholarEntry({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const Key('journey_qa'),
      color: AppTheme.brandSoft,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppTheme.mist),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: <Widget>[
              const Icon(Icons.mosque_outlined, size: 22, color: AppTheme.night),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(tr('Ask a scholar'), style: AppTheme.ts(15, FontWeight.w700, color: AppTheme.night)),
                    const SizedBox(height: 2),
                    Text(
                      tr('Questions on nikah and deen, answered with references'),
                      style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate600, height: 1.3),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppTheme.slate400),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChatRoom extends StatelessWidget {
  const _ChatRoom({required this.used, required this.limit, required this.onTap});

  final int used;
  final int limit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool full = used >= limit;
    return Material(
      key: const Key('chat_room'),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: full ? AppTheme.warning.withValues(alpha: 0.5) : AppTheme.slate200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: <Widget>[
              for (int i = 0; i < limit; i++)
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.only(right: 5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < used ? (full ? AppTheme.warning : AppTheme.brand) : AppTheme.slate200,
                  ),
                ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  full
                      ? tr('All your conversations are in use. End one to start another.')
                      : trArgs('Talking to {count} of {limit}', <String, Object>{'count': used, 'limit': limit}),
                  style: AppTheme.ts(13, FontWeight.w600, color: full ? AppTheme.warning : AppTheme.slate700, height: 1.3),
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppTheme.slate400),
            ],
          ),
        ),
      ),
    );
  }
}

class _Nudge {
  const _Nudge({required this.key, required this.icon, required this.text, required this.action, required this.onTap});

  final Key key;
  final IconData icon;
  final String text;
  final String action;
  final VoidCallback onTap;
}

/// What is waiting for the member, each with the one thing to do about it.
class _NeedsYou extends StatelessWidget {
  const _NeedsYou({required this.nudges});

  final List<_Nudge> nudges;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('journey_needs_you'),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
      decoration: BoxDecoration(
        color: AppTheme.brandSoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.brand.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(tr('Needs your attention'), style: AppTheme.ts(14, FontWeight.w800, color: AppTheme.night)),
          const SizedBox(height: 4),
          for (final _Nudge n in nudges)
            Row(
              key: n.key,
              children: <Widget>[
                Icon(n.icon, size: 18, color: AppTheme.brand),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(n.text, style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.slate800, height: 1.3)),
                ),
                TextButton(onPressed: n.onTap, child: Text(n.action)),
              ],
            ),
        ],
      ),
    );
  }
}

/// The five steps as a line of dots: done, where you are, still ahead. A
/// small mark shows where the other person is, when they are elsewhere.
class _Steps extends StatelessWidget {
  const _Steps({super.key, required this.at, this.theirs});

  final int at;
  final int? theirs;

  @override
  Widget build(BuildContext context) {
    const List<JourneyStep> steps = JourneyStep.values;
    const List<IconData> icons = <IconData>[
      Icons.forum_outlined,
      Icons.quiz_outlined,
      Icons.family_restroom_rounded,
      Icons.nights_stay_outlined,
      Icons.favorite_rounded,
    ];
    return Row(
      children: <Widget>[
        for (int i = 0; i < steps.length; i++) ...<Widget>[
          if (i > 0)
            Expanded(
              child: Container(
                height: 3,
                decoration: BoxDecoration(
                  color: i <= at ? AppTheme.goldAccent : AppTheme.slate200,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Container(
                width: i == at ? 34 : 28,
                height: i == at ? 34 : 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < at
                      ? AppTheme.goldAccent
                      : i == at
                          ? AppTheme.night
                          : Colors.white,
                  border: Border.all(color: i <= at ? Colors.transparent : AppTheme.slate300, width: 1.5),
                ),
                child: Icon(
                  i < at ? Icons.check_rounded : icons[i],
                  size: i == at ? 17 : 14,
                  color: i < at
                      ? Colors.white
                      : i == at
                          ? AppTheme.moonlight
                          : AppTheme.slate400,
                ),
              ),
              if (theirs == i && theirs != at)
                Positioned(
                  right: -3,
                  top: -3,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: AppTheme.brand,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
