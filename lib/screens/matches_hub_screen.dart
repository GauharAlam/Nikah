// Journey tab: every match, with where the two of you are on the way to
// nikah. Talking matches and shared numbers are two lists; activity and chats
// are one tap away in the header.
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../models/match_profile.dart';
import '../models/nikah_journey.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_images.dart';
import '../widgets/app_snacks.dart';
import '../widgets/arch.dart';
import '../widgets/create_profile_gate.dart';
import '../widgets/empty_state.dart';
import '../widgets/tab_bar_inset.dart';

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

  Future<void> _unmatch(MatchProfile profile) async {
    final bool? sure = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(trArgs('End the journey with {name}?', <String, Object>{'name': profile.firstName})),
        content: Text(tr('The chat closes for both of you. This cannot be undone.')),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('Cancel'))),
          TextButton(
            key: const Key('confirm_unmatch'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('Unmatch'), style: const TextStyle(color: AppTheme.danger)),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    context.read<AppStore>().unmatch(profile.id);
    showAppSnack(
      context,
      trArgs('{name} was removed from your matches.', <String, Object>{'name': profile.firstName}),
      icon: Icons.heart_broken_outlined,
    );
  }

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
                subtitle: Text(p.location),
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

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{
      StoreArea.chat, StoreArea.connections, StoreArea.discovery, StoreArea.session,
    });
    final List<MatchProfile> chats = store.chatMatches;
    final List<MatchProfile> contacts = store.sharedContactProfiles;
    final bool isChats = _mode == _MatchMode.chats;
    final List<MatchProfile> list = isChats ? chats : contacts;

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
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _ModeTab(
                  key: const Key('matches_mode_chats'),
                  label: tr('Talking'),
                  count: chats.length,
                  selected: isChats,
                  onTap: () => setState(() => _mode = _MatchMode.chats),
                ),
                _ModeTab(
                  key: const Key('matches_mode_contacts'),
                  label: tr('Numbers shared'),
                  count: contacts.length,
                  selected: !isChats,
                  onTap: () => setState(() => _mode = _MatchMode.contacts),
                ),
              ],
            ),
            const SizedBox(height: 4),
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

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppTheme.night : Colors.white,
      shape: StadiumBorder(side: BorderSide(color: selected ? AppTheme.night : AppTheme.slate200)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                label,
                style: AppTheme.ts(13.5, FontWeight.w700, color: selected ? AppTheme.gold : AppTheme.slate700),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  color: selected ? AppTheme.goldAccent : AppTheme.slate100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: AppTheme.ts(11, FontWeight.w800, color: selected ? AppTheme.night : AppTheme.slate600),
                ),
              ),
            ],
          ),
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
    required this.unread,
    required this.onMessage,
    required this.onJourney,
    required this.onUnmatch,
    required this.onOpen,
  });

  final MatchProfile profile;
  final JourneyStep step;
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
                        Text(
                          <String>[profile.profession, profile.location].where((String s) => s.isNotEmpty).join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: <Widget>[
                            for (int i = 0; i < steps.length; i++)
                              Padding(
                                padding: const EdgeInsets.only(right: 4),
                                child: ArchFrame(
                                  point: 0.3,
                                  child: Container(
                                    width: 12,
                                    height: 16,
                                    color: i < at
                                        ? AppTheme.goldAccent
                                        : i == at
                                            ? AppTheme.night
                                            : AppTheme.slate200,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          trArgs('Step {n} of {total}: {title}', <String, Object>{
                            'n': at + 1,
                            'total': steps.length,
                            'title': tr(step.title),
                          }),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.ts(12, FontWeight.w700, color: AppTheme.slate700),
                        ),
                      ],
                    ),
                  ),
                ],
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
