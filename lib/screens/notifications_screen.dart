import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../models/notification_item.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_brand.dart';
import '../widgets/app_card.dart';
import '../widgets/empty_state.dart';

/// Full notification feed with deep links. Opening it counts as seeing every
/// notification: the count drops at once, the new ones keep their dot while
/// the list is open, and a seen notification leaves the list a day later.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  Set<String> _fresh = <String>{};

  @override
  void initState() {
    super.initState();
    final AppStore store = context.read<AppStore>();
    _fresh = <String>{for (final NotificationItem n in store.notifications) if (!n.isRead) n.id};
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) store.markAllNotificationsRead();
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.inbox});
    final List<NotificationItem> items = store.notifications;
    // One that arrives while the list is open is new too.
    bool isNew(NotificationItem n) => !n.isRead || _fresh.contains(n.id);
    final List<NotificationItem> fresh = items.where(isNew).toList();
    final List<NotificationItem> earlier = items.where((NotificationItem n) => !isNew(n)).toList();
    return Scaffold(
      appBar: AppBar(title: Text(tr('Notifications'))),
      body: items.isEmpty
          ? EmptyState(
              logo: true,
              title: tr('No notifications yet'),
              body: store.isExpert && !store.hasMemberProfile
                  ? tr('New questions and news about your answers will appear here, in sha Allah.')
                  : store.isAgent
                  ? tr('News about the people you add will appear here, in sha Allah.')
                  : store.isReviewer && !store.hasMemberProfile
                  ? tr('New work for the team will appear here, in sha Allah.')
                  : tr('Proposals, matches and review updates will '
                      'appear here, in sha Allah.'),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              children: <Widget>[
                _Header(newCount: fresh.length),
                for (final (String title, List<NotificationItem> group) in <(String, List<NotificationItem>)>[
                  (tr('New'), fresh),
                  (tr('Earlier'), earlier),
                ])
                  if (group.isNotEmpty) ...<Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
                      child: Text(title, style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900)),
                    ),
                    for (final NotificationItem item in group)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _NotificationCard(
                          key: ValueKey<String>(item.id),
                          item: item,
                          fresh: identical(group, fresh),
                          onTap: () => _open(store, item),
                        ),
                      ),
                  ],
              ],
            ),
    );
  }

  void _open(AppStore store, NotificationItem item) {
    store.markNotificationRead(item.id);
    // A main tab is switched to. Any other page opens once on top of this
    // list, so one Back returns here.
    if (item.opensPage) AppNav.openLink(GoRouter.of(context), item.deepLink!);
  }
}

/// How each kind of notification looks: its label, icon and colours. One from
/// the team has no icon, and wears the MyQalb logo.
({String label, IconData? icon, Color bg, Color fg}) _look(NotificationType type) => switch (type) {
      NotificationType.match =>
        (label: 'Match', icon: Icons.people_alt_outlined, bg: AppTheme.brandSoft, fg: AppTheme.brand),
      NotificationType.intro =>
        (label: 'Proposal', icon: Icons.favorite_rounded, bg: AppTheme.midnight, fg: AppTheme.moonlight),
      NotificationType.wali =>
        (label: 'Family', icon: Icons.family_restroom_rounded, bg: AppTheme.gold, fg: AppTheme.goldDeep),
      NotificationType.chat =>
        (label: 'Message', icon: Icons.chat_bubble_outline_rounded, bg: AppTheme.infoBg, fg: AppTheme.info),
      NotificationType.milestone =>
        (label: 'Meeting', icon: Icons.event_available_outlined, bg: AppTheme.warningBg, fg: AppTheme.warning),
      NotificationType.visit =>
        (label: 'Visitor', icon: Icons.visibility_outlined, bg: AppTheme.slate100, fg: AppTheme.slate700),
      NotificationType.contact =>
        (label: 'Contact', icon: Icons.phone_outlined, bg: AppTheme.infoBg, fg: AppTheme.info),
      NotificationType.payment =>
        (label: 'Payment', icon: Icons.workspace_premium_outlined, bg: AppTheme.warningBg, fg: AppTheme.warning),
      NotificationType.review =>
        (label: 'Review', icon: Icons.verified_user_outlined, bg: AppTheme.brandSoft, fg: AppTheme.brand),
      NotificationType.scholar =>
        (label: 'Scholar', icon: Icons.menu_book_rounded, bg: AppTheme.gold, fg: AppTheme.goldDeep),
      NotificationType.expert =>
        (label: 'Question', icon: Icons.question_answer_rounded, bg: AppTheme.brandSoft, fg: AppTheme.brand),
      NotificationType.agent =>
        (label: 'Agent', icon: Icons.diversity_1_rounded, bg: AppTheme.brandSoft, fg: AppTheme.brand),
      NotificationType.team =>
        (label: 'Team', icon: Icons.fact_check_outlined, bg: AppTheme.midnight, fg: AppTheme.moonlight),
      NotificationType.system => (label: 'From MyQalb', icon: null, bg: AppTheme.night, fg: AppTheme.brand),
    };

/// The logo, and how many are new.
class _Header extends StatelessWidget {
  const _Header({required this.newCount});

  final int newCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('notifications_header'),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(gradient: AppTheme.brandWash, borderRadius: BorderRadius.circular(22)),
      child: Row(
        children: <Widget>[
          const NikahWordmark(size: 52),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  switch (newCount) {
                    0 => tr('You are all caught up'),
                    1 => tr('1 new notification'),
                    _ => trArgs('{n} new notifications', <String, Object>{'n': newCount}),
                  },
                  style: AppTheme.ts(17, FontWeight.w800, color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  tr('Each one leaves this list a day after you see it.'),
                  style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.moonlight, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What it is about.
class _Badge extends StatelessWidget {
  const _Badge(this.type);

  final NotificationType type;

  @override
  Widget build(BuildContext context) {
    final look = _look(type);
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: look.bg, borderRadius: BorderRadius.circular(13)),
      child: look.icon == null ? const NikahWordmark(size: 28) : Icon(look.icon, size: 22, color: look.fg),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({super.key, required this.item, required this.fresh, required this.onTap});

  final NotificationItem item;

  /// Unread when the list was opened, so it keeps its dot until the member leaves.
  final bool fresh;
  final VoidCallback onTap;

  String get _timeAgo {
    final Duration d = DateTime.now().difference(item.createdAt);
    if (d.inMinutes < 1) return tr('Just now');
    if (d.inHours < 1) return trArgs('{n}m ago', <String, Object>{'n': d.inMinutes});
    if (d.inDays < 1) return trArgs('{n}h ago', <String, Object>{'n': d.inHours});
    return trArgs('{n}d ago', <String, Object>{'n': d.inDays});
  }

  @override
  Widget build(BuildContext context) {
    final look = _look(item.type);
    return AppCard(
      onTap: onTap,
      radius: 18,
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      borderColor: fresh ? AppTheme.mist : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _Badge(item.type),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        '${tr(look.label)} · $_timeAgo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.ts(11.5, FontWeight.w600, color: AppTheme.slate500),
                      ),
                    ),
                    if (fresh) ...<Widget>[
                      const SizedBox(width: 7),
                      Container(
                        key: const Key('notification_new'),
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(color: AppTheme.brand, shape: BoxShape.circle),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  tr(item.title),
                  style: AppTheme.ts(14.5, fresh ? FontWeight.w800 : FontWeight.w700, color: AppTheme.slate900, height: 1.3),
                ),
                if (item.body.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    tr(item.body),
                    style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate600, height: 1.45),
                  ),
                ],
              ],
            ),
          ),
          if (item.opensPage)
            const Padding(
              padding: EdgeInsets.only(left: 6, top: 16),
              child: Icon(Icons.chevron_right_rounded, size: 20, color: AppTheme.slate400),
            ),
        ],
      ),
    );
  }
}
