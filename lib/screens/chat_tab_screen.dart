/// Chats tab: chaperoned conversation list with live unread badges.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../models/match_profile.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_banners.dart';
import '../widgets/app_card.dart';
import '../widgets/app_images.dart';
import '../widgets/chat_composer.dart';
import '../widgets/chat_ticks.dart';
import '../widgets/empty_state.dart';

/// Bottom-nav "Chats" tab. Every conversation shown here is approved by
/// both Wali and monitored under platform policy.
class ChatTabScreen extends StatelessWidget {
  const ChatTabScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{
      StoreArea.chat, StoreArea.discovery,
    });
    final List<String> threadIds = store.chatThreadIds;

    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(tr('Messages'))),
      body: threadIds.isEmpty
          ? EmptyState(
              icon: Icons.forum_outlined,
              title: tr('No conversations yet'),
              body:
                  tr('Conversations with your matches will appear here.'),
            )
          : Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                  child: InfoBanner(
                    icon: Icons.shield_outlined,
                    text:
                        tr('Keep conversations respectful and on the app.'),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                    itemCount: threadIds.length,
                    itemBuilder: (BuildContext context, int index) {
                      final String id = threadIds[index];
                      final MatchProfile match = store.profileById(id);
                      return _ConversationRow(
                        key: Key('chat_row_$id'),
                        match: match,
                        preview: tr(store.lastMessagePreview(id)),
                        at: store.lastMessageAt(id),
                        seen: store.lastMessageSeen(id),
                        unread: store.unreadCount(id),
                        openThread: () => context.push(AppRoutes.chat(id)),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

/// One conversation: who, the last words, and where they stand. Ticks for the
/// member's own message, a green number for what they have not read.
class _ConversationRow extends StatelessWidget {
  const _ConversationRow({
    super.key,
    required this.match,
    required this.preview,
    required this.at,
    required this.seen,
    required this.unread,
    required this.openThread,
  });

  final MatchProfile match;
  final String preview;
  final DateTime? at;

  /// Null when the other person wrote last.
  final bool? seen;
  final int unread;
  final VoidCallback openThread;

  /// The time today, "Yesterday", or the date.
  static String _when(DateTime? at) {
    if (at == null) return '';
    final int ago = DateUtils.dateOnly(DateTime.now()).difference(DateUtils.dateOnly(at)).inDays;
    if (ago <= 0) return DateFormat.jm().format(at);
    return ago == 1 ? tr('Yesterday') : AppStore.fmtDate(at);
  }

  @override
  Widget build(BuildContext context) {
    final bool fresh = unread > 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        onTap: openThread,
        radius: 20,
        borderColor: fresh ? AppTheme.goldAccent.withValues(alpha: 0.6) : null,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: <Widget>[
            Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                AnimatedContainer(
                  duration: calmMotion(context) ? Duration.zero : const Duration(milliseconds: 300),
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: fresh ? chatMineGradient : null,
                    color: fresh ? null : AppTheme.slate200,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                    child: AppAvatar(
                      url: match.imageUrl,
                      radius: 24,
                      initials: match.firstName.isEmpty ? '?' : match.firstName.substring(0, 1).toUpperCase(),
                    ),
                  ),
                ),
                if (match.activeNow)
                  Positioned(
                    right: 2,
                    bottom: 2,
                    child: Semantics(
                      label: tr('Active now'),
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: AppTheme.goldAccent,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2.5),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          match.firstName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.ts(15.5, FontWeight.w800, color: AppTheme.slate900),
                        ),
                      ),
                      if (match.isWaliVerified) ...<Widget>[
                        const SizedBox(width: 5),
                        const Icon(Icons.verified_rounded, size: 16, color: AppTheme.success),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: <Widget>[
                      if (seen != null) ...<Widget>[
                        ChatTicks(
                          state: seen! ? TickState.seen : TickState.sent,
                          color: AppTheme.slate400,
                          seenColor: ChatTicks.seenBlueOnLight,
                        ),
                        const SizedBox(width: 5),
                      ],
                      Expanded(
                        child: Text(
                          preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.ts(13.5, fresh ? FontWeight.w700 : FontWeight.w500,
                              color: fresh ? AppTheme.slate900 : AppTheme.slate600),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  _when(at),
                  style: AppTheme.ts(11.5, FontWeight.w600, color: fresh ? AppTheme.brand : AppTheme.slate500),
                ),
                const SizedBox(height: 6),
                AnimatedScale(
                  duration: calmMotion(context) ? Duration.zero : const Duration(milliseconds: 320),
                  curve: Curves.easeOutBack,
                  scale: fresh ? 1 : 0,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 22),
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(gradient: chatMineGradient, borderRadius: BorderRadius.circular(999)),
                    child: Text(
                      fresh ? '$unread' : '',
                      textAlign: TextAlign.center,
                      style: AppTheme.ts(11, FontWeight.w800, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
