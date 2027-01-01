import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/match_profile.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import 'app_snacks.dart';

/// Asks before ending a conversation, and ends it. True once ended.
///
/// The other member gets a kind note from the server, never a reason, and is
/// never told that someone else took the place.
Future<bool> confirmEndChat(BuildContext context, MatchProfile profile) async {
  final bool? sure = await showDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: Text(trArgs('End the conversation with {name}?', <String, Object>{'name': profile.firstName})),
      content: Text(trArgs(
        'The chat closes for both of you. {name} gets a kind note, never a reason. This cannot be undone.',
        <String, Object>{'name': profile.firstName},
      )),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('Cancel'))),
        TextButton(
          key: const Key('confirm_unmatch'),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(tr('End conversation'), style: const TextStyle(color: AppTheme.danger)),
        ),
      ],
    ),
  );
  if (sure != true || !context.mounted) return false;
  context.read<AppStore>().unmatch(profile.id);
  showAppSnack(
    context,
    trArgs('Your conversation with {name} has ended.', <String, Object>{'name': profile.firstName}),
    icon: Icons.check_circle_outline_rounded,
  );
  return true;
}

/// Who holds the member's conversation places, with a way to end one.
/// Shown when the limit stops a proposal or an accept, and from Journey.
Future<void> showChatLimitSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (BuildContext ctx) => const _ChatLimitSheet(),
  );
}

class _ChatLimitSheet extends StatelessWidget {
  const _ChatLimitSheet();

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final List<MatchProfile> holders = store.chatRoomHolders;
    final List<MatchProfile> waiting = store.waitingForMyRoom;
    final bool full = store.chatLimitReached;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: SingleChildScrollView(
          key: const Key('chat_limit_sheet'),
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 60,
                  height: 60,
                  decoration: const BoxDecoration(color: AppTheme.brandSoft, shape: BoxShape.circle),
                  child: const Icon(Icons.forum_outlined, color: AppTheme.brand, size: 30),
                ),
              ),
              const SizedBox(height: 14),
              Center(
                child: Text(
                  full
                      ? trArgs('You are talking to {count} people', <String, Object>{'count': holders.length})
                      : trArgs('{count} of {limit} conversations', <String, Object>{
                          'count': store.chatRoomUsed,
                          'limit': store.chatLimit,
                        }),
                  textAlign: TextAlign.center,
                  style: AppTheme.serif(22, color: AppTheme.night),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                trArgs(
                  'To keep MyQalb serious, you can talk to {limit} people at a time. End one to make room for someone new.',
                  <String, Object>{'limit': store.chatLimit},
                ),
                textAlign: TextAlign.center,
                style: AppTheme.ts(14, FontWeight.w500, color: AppTheme.slate600, height: 1.4),
              ),
              for (final MatchProfile p in waiting) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  key: Key('waiting_for_room_${p.id}'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppTheme.warningBg, borderRadius: BorderRadius.circular(14)),
                  child: Row(
                    children: <Widget>[
                      const Icon(Icons.hourglass_top_rounded, size: 18, color: AppTheme.warning),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          trArgs('{name} accepted your proposal and is waiting for room.',
                              <String, Object>{'name': p.firstName}),
                          style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.slate800),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              for (final MatchProfile p in holders)
                _Holder(
                  profile: p,
                  waiting: store.isWaitingForTheirRoom(p.id),
                  onEnd: () async {
                    if (await confirmEndChat(context, p) && context.mounted) Navigator.of(context).pop();
                  },
                ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  key: const Key('chat_limit_close'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(tr('Not now')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Holder extends StatelessWidget {
  const _Holder({required this.profile, required this.waiting, required this.onEnd});

  final MatchProfile profile;
  final bool waiting;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: Key('room_holder_${profile.id}'),
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 20,
            backgroundColor: AppTheme.brandSoft,
            child: Text(
              profile.firstName.isEmpty ? '?' : profile.firstName.characters.first,
              style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.brand),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(profile.firstName, style: AppTheme.ts(15, FontWeight.w700, color: AppTheme.night)),
                Text(
                  waiting ? tr('Accepted, waiting for them to make room') : tr('Talking'),
                  style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500),
                ),
              ],
            ),
          ),
          OutlinedButton(
            key: Key('end_chat_${profile.id}'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.danger,
              side: BorderSide(color: AppTheme.danger.withValues(alpha: 0.4)),
              shape: const StadiumBorder(),
            ),
            onPressed: onEnd,
            child: Text(tr('End')),
          ),
        ],
      ),
    );
  }
}
