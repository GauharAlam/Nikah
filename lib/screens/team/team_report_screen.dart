import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app_router.dart';
import '../../data/backend.dart';
import '../../l10n/app_strings.dart';
import '../../models/team_work.dart';
import '../../providers/app_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_snacks.dart';
import '../../widgets/frames.dart';
import '../../widgets/load_states.dart';
import '../../widgets/menu_rows.dart';
import 'team_parts.dart';

/// One report: what was said, hiding the member while the team looks, and how
/// it ends. Who made it is not known here either.
class TeamReportScreen extends StatelessWidget {
  const TeamReportScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) => TeamGate(title: tr('Reported member'), builder: (_) => _Report(id: id));
}

class _Report extends StatefulWidget {
  const _Report({required this.id});

  final String id;

  @override
  State<_Report> createState() => _ReportState();
}

class _ReportState extends State<_Report> with TeamBusy<_Report> {
  /// Stays on screen while the page closes, when the list has it no more.
  TeamReport? _last;

  Future<void> _hide(TeamReport r) async {
    // The reason is for the audit log, in English like the rest of it.
    if (await run((Backend b) => b.holdProfile(r.uid, 'Checking a report: ${r.reason}')) && mounted) {
      showSuccessSnack(context, tr('Hidden. Nobody sees this profile now.'));
    }
  }

  Future<void> _show(TeamReport r) async {
    if (await run((Backend b) => b.releaseHold(r.uid)) && mounted) {
      showSuccessSnack(context, tr('The profile can be seen again.'));
    }
  }

  Future<void> _close(TeamReport r, String decision) async {
    // Closing a report never shows a hidden profile by itself, so it is asked.
    final bool? show = r.held && decision == 'dismiss' ? await _askShow(r) : false;
    if (show == null || !mounted) return;
    final bool closed = await run((Backend b) async {
      await b.resolveReport(r.id, decision: decision);
      if (show) await b.releaseHold(r.uid);
    });
    if (closed && mounted) await leave(tr('The report is closed.'));
  }

  Future<bool?> _askShow(TeamReport r) => showDialog<bool>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          title: Text(tr('Show the profile again?')),
          content: Text(trArgs('{name} is hidden now. If nothing is wrong, members should see them again.',
              <String, Object>{'name': r.name.isEmpty ? tr('This member') : r.name})),
          actions: <Widget>[
            TextButton(key: const Key('team_keep_hidden'), onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('Keep hidden'))),
            TextButton(key: const Key('team_show_too'), onPressed: () => Navigator.of(ctx).pop(true), child: Text(tr('Show again'))),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.team});
    final TeamInbox? inbox = store.teamInbox;
    if (inbox == null) {
      return Scaffold(
        backgroundColor: AppTheme.paper,
        appBar: teamBar(context, tr('Reported member')),
        body: store.teamError == null
            ? const AppSkeleton(rows: 3)
            : ErrorState(message: tr(store.teamError!), onRetry: () => unawaited(store.refreshTeam())),
      );
    }
    final TeamReport? r = inbox.report(widget.id) ?? (busy ? _last : null);
    if (r == null) return TeamGone(title: tr('Reported member'));
    _last = r;
    final String name = r.name.isEmpty ? tr('This member') : r.name;
    final TextStyle small = AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate600, height: 1.45);
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: teamBar(context, tr('Reported member')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
        children: <Widget>[
          Row(
            children: <Widget>[
              PersonCircle(name: r.name, size: 54),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(nameAndAge(r.name, r.age), style: AppTheme.ts(18, FontWeight.w800, color: AppTheme.slate900)),
                    Text(
                      <String>[
                        if (r.city.isNotEmpty) r.city,
                        r.held ? tr('hidden now') : r.live ? tr('live now') : tr('not live'),
                      ].join(' · '),
                      style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate600),
                    ),
                  ],
                ),
              ),
              TextButton(
                key: const Key('team_report_profile'),
                onPressed: () => AppNav.pushOnce(GoRouter.of(context), AppRoutes.teamProfile(r.uid)),
                child: Text(tr('See profile')),
              ),
            ],
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(child: Text(tr(r.reason), style: AppTheme.serif(22, color: AppTheme.night, height: 1.25))),
                    if (r.high) ...<Widget>[const SizedBox(width: 10), TeamTag.high(tr('High'))],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  teamKindAndTime(r.context == 'conversation' ? tr('From a chat') : tr('From the profile'), r.at),
                  style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate500),
                ),
                const SizedBox(height: 12),
                if (r.details.isEmpty)
                  Text(tr('They did not write anything more.'), style: AppTheme.ts(14, FontWeight.w500, color: AppTheme.slate500, height: 1.5))
                else
                  SelectableText('“${r.details}”', style: AppTheme.ts(15, FontWeight.w500, color: AppTheme.slate900, height: 1.5)),
              ],
            ),
          ),
          if (r.reports > 1 || (!r.held && inbox.reportsToHide > 1)) ...<Widget>[
            const SizedBox(height: 12),
            TeamNote(
              <String>[
                if (r.reports > 1) trArgs('{n} different members reported {name}.', <String, Object>{'n': r.reports, 'name': name}),
                if (!r.held && inbox.reportsToHide > 1)
                  trArgs('A profile hides by itself after {n} reports.', <String, Object>{'n': inbox.reportsToHide}),
              ].join(' '),
              icon: Icons.groups_outlined,
            ),
          ],
          const SizedBox(height: 18),
          if (r.held)
            OutlinedButton.icon(
              key: const Key('team_show_again'),
              style: teamOutlined,
              onPressed: busy ? null : () => unawaited(_show(r)),
              icon: const Icon(Icons.visibility_outlined, size: 19),
              label: Text(tr('Show the profile again'), textAlign: TextAlign.center),
            )
          else if (r.live)
            ElevatedButton.icon(
              key: const Key('team_hide'),
              onPressed: busy ? null : () => unawaited(_hide(r)),
              icon: const Icon(Icons.visibility_off_outlined, size: 19),
              label: Text(tr('Hide the profile now'), textAlign: TextAlign.center),
            ),
          if (r.held || r.live) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              r.held
                  ? trArgs('Nobody sees {name} until you show the profile again.', <String, Object>{'name': name})
                  : trArgs('Nobody sees {name} while you check. You can show the profile again.', <String, Object>{'name': name}),
              textAlign: TextAlign.center,
              style: small,
            ),
            const SizedBox(height: 22),
          ],
          MenuTitle(tr('Close the report')),
          MenuGroup(
            children: <Widget>[
              _End(
                key: const Key('team_uphold'),
                icon: Icons.gpp_maybe_outlined,
                title: tr('The report is right'),
                line: tr('It counts in the risk score.'),
                onTap: busy ? null : () => unawaited(_close(r, 'uphold')),
              ),
              _End(
                key: const Key('team_dismiss'),
                icon: Icons.check_circle_outline_rounded,
                title: tr('Nothing is wrong'),
                line: trArgs('{name} is not told about the report.', <String, Object>{'name': name}),
                onTap: busy ? null : () => unawaited(_close(r, 'dismiss')),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            tr('You never see who reported. Suspend and ban are on the admin website.'),
            textAlign: TextAlign.center,
            style: small,
          ),
        ],
      ),
    );
  }
}

class _End extends StatelessWidget {
  const _End({super.key, required this.icon, required this.title, required this.line, required this.onTap});

  final IconData icon;
  final String title;
  final String line;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 23, color: AppTheme.brand),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.slate900)),
                    const SizedBox(height: 1),
                    Text(line, style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate600, height: 1.4)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppTheme.slate400),
            ],
          ),
        ),
      );
}
