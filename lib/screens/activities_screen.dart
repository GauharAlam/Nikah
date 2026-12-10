// Activity tab: who visited your profile, the timeline of everything that
// happened on the account, and alerts.
import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../models/match_profile.dart';
import '../models/notification_item.dart';
import '../models/wali.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_banners.dart';
import '../widgets/app_card.dart';
import '../widgets/app_images.dart';
import '../widgets/arch.dart';
import '../widgets/create_profile_gate.dart';
import '../widgets/empty_state.dart';
import '../widgets/tab_bar_inset.dart';

enum _ActivityTab { visitors, timeline, notifications }

/// Activity tab of the home shell.
class ActivitiesScreen extends StatefulWidget {
  const ActivitiesScreen({super.key});

  @override
  State<ActivitiesScreen> createState() => _ActivitiesScreenState();
}

class _ActivitiesScreenState extends State<ActivitiesScreen> {
  _ActivityTab _tab = _ActivityTab.visitors;

  /// Alerts that were unread when the member opened them: they keep their dot
  /// while the screen is open, though they now count as seen.
  Set<String> _freshAlerts = <String>{};

  void _open(_ActivityTab tab) {
    if (tab == _ActivityTab.notifications && _tab != tab) {
      final AppStore store = context.read<AppStore>();
      _freshAlerts = <String>{
        ..._freshAlerts,
        for (final NotificationItem n in store.notifications) if (!n.isRead) n.id,
      };
      store.markAllNotificationsRead();
    }
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watch<AppStore>();
    final List<ActivityLogEntry> log = store.activityLog;
    final List<NotificationItem> notifications = store.notifications;

    Widget pill(_ActivityTab tab, String label, Key key) {
      final bool on = _tab == tab;
      return Material(
        key: key,
        color: on ? AppTheme.night : Colors.transparent,
        shape: StadiumBorder(side: BorderSide(color: on ? AppTheme.night : AppTheme.slate300)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => _open(tab),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Text(label, style: AppTheme.ts(13, FontWeight.w700, color: on ? AppTheme.gold : AppTheme.slate600)),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Row(
                children: <Widget>[
                  if (Navigator.of(context).canPop())
                    IconButton(
                      tooltip: tr('Back'),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.night),
                    ),
                  Text(tr('Activity'), style: AppTheme.serif(32, color: AppTheme.night, height: 1.15)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  pill(_ActivityTab.visitors, tr('Visitors'), const Key('activity_tab_visitors')),
                  pill(_ActivityTab.timeline, trArgs('Timeline ({count})', <String, Object>{'count': log.length}),
                      const Key('activity_tab_timeline')),
                  pill(
                      _ActivityTab.notifications,
                      store.unreadNotificationCount > 0
                          ? trArgs('Alerts ({count})', <String, Object>{'count': store.unreadNotificationCount})
                          : tr('Alerts'),
                      const Key('activity_tab_alerts')),
                ],
              ),
            ),
            Expanded(
              child: switch (_tab) {
                _ActivityTab.visitors => const _VisitorsView(),
                _ActivityTab.timeline => log.isEmpty
                    ? EmptyState(
                        icon: Icons.timeline_rounded,
                        title: tr('Nothing yet'),
                        body: tr('Proposals, chats and verifications will appear '
                            'here as your search progresses.'),
                      )
                    : ListView.separated(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + tabBarInset(context)),
                        itemCount: log.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, int index) => _TimelineTile(entry: log[index]),
                      ),
                _ActivityTab.notifications => ListView.separated(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + tabBarInset(context)),
                    itemCount: notifications.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, int index) =>
                        _AlertTile(item: notifications[index], fresh: _freshAlerts.contains(notifications[index].id)),
                  ),
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// "2h ago", "3d ago", for a visit.
String _ago(DateTime at) {
  final Duration d = DateTime.now().difference(at);
  if (d.inMinutes < 1) return tr('Just now');
  if (d.inHours < 1) return trArgs('{n}m ago', <String, Object>{'n': d.inMinutes});
  if (d.inDays < 1) return trArgs('{n}h ago', <String, Object>{'n': d.inHours});
  return trArgs('{n}d ago', <String, Object>{'n': d.inDays});
}

/// Who visited the member's profile. Premium shows who; free shows when.
class _VisitorsView extends StatefulWidget {
  const _VisitorsView();

  @override
  State<_VisitorsView> createState() => _VisitorsViewState();
}

class _VisitorsViewState extends State<_VisitorsView> {
  /// How many were new when the member opened the list, so they stay marked.
  int _newOnOpen = 0;

  @override
  void initState() {
    super.initState();
    final AppStore store = context.read<AppStore>();
    // After the first frame: a refresh notifies the store, which must not happen mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await store.refreshVisitors();
      if (!mounted) return;
      setState(() => _newOnOpen = store.newVisitorCount);
      await store.markVisitorsSeen();
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.visitors, StoreArea.session});
    final VisitorsPage page = store.visitors;

    if (store.isExplorer) {
      return ListView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + tabBarInset(context)),
        children: <Widget>[
          CreateProfileBanner(
            title: tr('See who visits your profile'),
            body: tr('Once your profile is made, members can find you, and you will see who opened it.'),
          ),
        ],
      );
    }
    if (page.private) return _PrivateNote(onTurnOff: () => store.setBrowsePrivately(false));
    if (!store.visitorsLoaded) {
      if (store.visitorsError != null) {
        return EmptyState(
          icon: Icons.wifi_off_rounded,
          title: tr('Could not load your visitors'),
          body: store.visitorsError!,
          actionLabel: tr('Try again'),
          onAction: store.refreshVisitors,
        );
      }
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      color: AppTheme.brand,
      onRefresh: store.refreshVisitors,
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + tabBarInset(context)),
        children: <Widget>[
          _VisitorSummary(week: page.week, total: page.total, fresh: _newOnOpen),
          const SizedBox(height: 16),
          if (page.visits.isEmpty)
            EmptyState(
              icon: Icons.visibility_outlined,
              title: tr('No visitors yet'),
              body: tr('When someone opens your full profile, you will see it here. A complete profile with a photo is visited more.'),
            )
          else if (page.premium)
            for (int i = 0; i < page.visits.length; i++)
              if (page.visits[i].profile != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _VisitorRow(visit: page.visits[i], isNew: i < _newOnOpen),
                ),
          if (page.visits.isNotEmpty && !page.premium) ...<Widget>[
            for (int i = 0; i < page.visits.length && i < 4; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _HiddenVisitorRow(visit: page.visits[i], isNew: i < _newOnOpen),
              ),
            const SizedBox(height: 4),
            const _SeeWhoCard(),
          ],
          const SizedBox(height: 16),
          Text(
            tr('A visit is counted when someone opens your full profile. To visit others without being counted, turn on Browse privately in Privacy settings.'),
            textAlign: TextAlign.center,
            style: AppTheme.ts(11.5, FontWeight.w500, color: AppTheme.slate500, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _VisitorSummary extends StatelessWidget {
  const _VisitorSummary({required this.week, required this.total, required this.fresh});

  final int week;
  final int total;
  final int fresh;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('visitors_summary'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(gradient: AppTheme.brandWash, borderRadius: BorderRadius.circular(24)),
      child: Row(
        children: <Widget>[
          ArchFrame(
            point: 0.3,
            borderColor: AppTheme.goldAccent,
            child: Container(
              width: 46,
              height: 58,
              color: AppTheme.midnight,
              alignment: const Alignment(0, 0.4),
              child: const Icon(Icons.visibility_outlined, color: AppTheme.goldAccent, size: 22),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text('$week', style: AppTheme.serif(38, color: Colors.white, height: 1)),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(week == 1 ? tr('visit this week') : tr('visits this week'),
                            style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.moonlight)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  fresh > 0
                      ? trArgs('{total} in all · {fresh} new', <String, Object>{'total': total, 'fresh': fresh})
                      : trArgs('{total} in all', <String, Object>{'total': total}),
                  style: AppTheme.ts(12, FontWeight.w700, color: AppTheme.gold),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VisitorRow extends StatelessWidget {
  const _VisitorRow({required this.visit, required this.isNew});

  final ProfileVisit visit;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final MatchProfile p = visit.profile!;
    return Material(
      key: Key('visitor_${p.id}'),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: isNew ? AppTheme.goldAccent : AppTheme.slate200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => context.push(AppRoutes.matchDetail(p.id)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 46,
                height: 58,
                child: ArchFrame(
                  bottomRadius: 10,
                  child: p.photosHidden || p.imageUrl.trim().isEmpty
                      ? Container(
                          color: AppTheme.midnight,
                          alignment: const Alignment(0, 0.35),
                          child: Text(p.name.isEmpty ? '?' : p.name.characters.first.toUpperCase(),
                              style: AppTheme.serif(22, color: AppTheme.gold)),
                        )
                      : AppNetworkImage(url: p.imageUrl),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('${p.name}, ${p.age}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.serif(18, color: AppTheme.night)),
                    Text(
                      <String>[p.profession, p.location].where((String s) => s.isNotEmpty).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      visit.count > 1
                          ? trArgs('Visited {count} times · last {ago}', <String, Object>{'count': visit.count, 'ago': _ago(visit.at)})
                          : trArgs('Visited {ago}', <String, Object>{'ago': _ago(visit.at)}),
                      style: AppTheme.ts(11.5, FontWeight.w700, color: AppTheme.rose),
                    ),
                  ],
                ),
              ),
              if (isNew)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: AppTheme.gold, borderRadius: BorderRadius.circular(10)),
                  child: Text(tr('New'), style: AppTheme.ts(10, FontWeight.w800, color: AppTheme.goldInk)),
                ),
              const Icon(Icons.chevron_right_rounded, color: AppTheme.slate400),
            ],
          ),
        ),
      ),
    );
  }
}

/// A visit a free member may not see the face of: blurred, with only the time.
class _HiddenVisitorRow extends StatelessWidget {
  const _HiddenVisitorRow({required this.visit, required this.isNew});

  final ProfileVisit visit;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('visitor_hidden'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isNew ? AppTheme.goldAccent : AppTheme.slate200),
      ),
      child: Row(
        children: <Widget>[
          ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
            child: ArchFrame(
              bottomRadius: 10,
              child: Container(width: 46, height: 58, color: AppTheme.mist),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                  child: Container(
                    width: 120,
                    height: 14,
                    decoration: BoxDecoration(color: AppTheme.slate300, borderRadius: BorderRadius.circular(6)),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  trArgs('Someone visited {ago}', <String, Object>{'ago': _ago(visit.at)}),
                  style: AppTheme.ts(12, FontWeight.w700, color: AppTheme.rose),
                ),
              ],
            ),
          ),
          if (isNew)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: AppTheme.gold, borderRadius: BorderRadius.circular(10)),
              child: Text(tr('New'), style: AppTheme.ts(10, FontWeight.w800, color: AppTheme.goldInk)),
            ),
          const SizedBox(width: 4),
          const Icon(Icons.lock_outline_rounded, size: 18, color: AppTheme.slate400),
        ],
      ),
    );
  }
}

class _SeeWhoCard extends StatelessWidget {
  const _SeeWhoCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.ivoryWarm,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.gold),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(tr('See who visited you'), style: AppTheme.serif(20, color: AppTheme.night)),
          const SizedBox(height: 4),
          Text(
            tr('Premium shows each visitor\'s name and profile, so you can send a proposal to someone already interested.'),
            style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate600, height: 1.45),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('visitors_upgrade'),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.goldAccent, foregroundColor: AppTheme.night),
            onPressed: () => context.push(AppRoutes.plans),
            icon: const Icon(Icons.workspace_premium_rounded, size: 18),
            label: Text(tr('See who with Premium')),
          ),
        ],
      ),
    );
  }
}

class _PrivateNote extends StatelessWidget {
  const _PrivateNote({required this.onTurnOff});

  final Future<void> Function() onTurnOff;

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: const Key('visitors_private'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: <Widget>[
        EmptyState(
          icon: Icons.visibility_off_outlined,
          title: tr('You are browsing privately'),
          body: tr('Your visits are not shown to anyone, so your own visitors are hidden too.'),
          actionLabel: tr('Turn off browse privately'),
          onAction: () => unawaited(onTurnOff()),
        ),
      ],
    );
  }
}

IconData _kindIcon(ActivityKind kind) => switch (kind) {
  ActivityKind.intro => Icons.favorite_rounded,
  ActivityKind.chat => Icons.chat_bubble_rounded,
  ActivityKind.meeting => Icons.event_available_rounded,
  ActivityKind.verification => Icons.verified_user_rounded,
  ActivityKind.general => Icons.bolt_rounded,
};

Color _kindBg(ActivityKind kind) => switch (kind) {
  ActivityKind.intro => AppTheme.roseSoft,
  ActivityKind.chat => AppTheme.brandSoft,
  ActivityKind.meeting => AppTheme.ivoryWarm,
  ActivityKind.verification => AppTheme.successBg,
  ActivityKind.general => AppTheme.slate100,
};

Color _kindFg(ActivityKind kind) => switch (kind) {
  ActivityKind.intro => AppTheme.rose,
  ActivityKind.chat => AppTheme.brand,
  ActivityKind.meeting => AppTheme.goldDeep,
  ActivityKind.verification => AppTheme.success,
  ActivityKind.general => AppTheme.slate600,
};

class _TimelineTile extends StatelessWidget {
  const _TimelineTile({required this.entry});

  final ActivityLogEntry entry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _kindBg(entry.kind),
              shape: BoxShape.circle,
            ),
            child: Icon(_kindIcon(entry.kind), size: 18, color: _kindFg(entry.kind)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        tr(entry.title),
                        style: AppTheme.ts(
                          13.5,
                          FontWeight.w800,
                          color: AppTheme.slate900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _relative(entry.createdAt),
                      style: AppTheme.ts(10.5, FontWeight.w600, color: AppTheme.slate400),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  entry.detail,
                  style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AlertTile extends StatelessWidget {
  const _AlertTile({required this.item, required this.fresh});

  final NotificationItem item;

  /// Unread when Alerts was opened.
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: notificationColor(item.type),
              shape: BoxShape.circle,
            ),
            child: Icon(
              notificationIcon(item.type),
              size: 18,
              color: notificationForegroundColor(item.type),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        tr(item.title),
                        style: AppTheme.ts(
                          13.5,
                          !fresh ? FontWeight.w700 : FontWeight.w800,
                          color: AppTheme.slate900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (fresh)
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(top: 4),
                        decoration: const BoxDecoration(
                          color: AppTheme.brand,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  tr(item.body),
                  style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500, height: 1.4),
                ),
                const SizedBox(height: 5),
                Text(
                  _relative(item.createdAt),
                  style: AppTheme.ts(10.5, FontWeight.w600, color: AppTheme.slate400),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _relative(DateTime time) {
  final Duration diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return 'now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  return '${diff.inDays}d ago';
}
