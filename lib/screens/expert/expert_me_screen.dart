import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../app_router.dart';
import '../../l10n/app_strings.dart';
import '../../models/expert_desk.dart';
import '../../models/qa.dart';
import '../../providers/app_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/expert_parts.dart';
import '../../widgets/menu_rows.dart';
import '../../widgets/picker_sheets.dart';
import '../../widgets/tab_bar_inset.dart';
import '../settings_screen.dart';
import '../team/team_home_screen.dart' show TeamRow;
import 'desk_parts.dart';

/// The expert's own page, as the team wrote it, and the few things they can
/// set. They do not change the page themselves: the team checked it, so a
/// change goes through the team.
class ExpertMeScreen extends StatelessWidget {
  const ExpertMeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppTheme.paper,
        body: DeskLoader(
          builder: (BuildContext context, AppStore store, ExpertDesk desk) {
            final QaExpert me = desk.me;
            final bool legal = me.kind == ExpertKind.legal;
            final bool places = me.work.isNotEmpty || me.studies.isNotEmpty;
            return ListView(
              padding: EdgeInsets.only(bottom: 28 + tabBarInset(context)),
              children: <Widget>[
                _Header(me),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      ExpertSection(
                        title: tr('About me'),
                        child: Text(
                          me.about.isEmpty ? tr('Nothing is written here yet. Tell our team what members should know about you.') : me.about,
                          style: AppTheme.ts(14, FontWeight.w500, color: AppTheme.slate700, height: 1.55),
                        ),
                      ),
                      if (legal)
                        ExpertSection(
                          title: tr('Bar council'),
                          child: Text(<String>[me.barCouncil, me.enrolment].where((String s) => s.isNotEmpty).join(' · '),
                              style: AppTheme.ts(14, FontWeight.w600, color: AppTheme.slate700, height: 1.5)),
                        ),
                      if (places)
                        ExpertSection(
                          title: me.work.isEmpty ? tr('Education') : tr('Work and studies'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              ExpertWorkSteps(me.work),
                              if (me.work.isNotEmpty && me.studies.isNotEmpty) const SizedBox(height: 18),
                              ExpertStudySteps(me.studies),
                              if (!desk.showsPlaces) ...<Widget>[
                                const SizedBox(height: 14),
                                DeskNote(tr('Members do not see this part. Tell our team if you want to show it.'),
                                    icon: Icons.visibility_off_outlined),
                              ],
                            ],
                          ),
                        ),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        key: const Key('desk_ask_change'),
                        style: deskOutlined,
                        onPressed: () => unawaited(
                          context.push(AppRoutes.support, extra: tr('Please change this on my page: ')),
                        ),
                        icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                        label: Text(tr('Write to our team for a change'), textAlign: TextAlign.center),
                      ),
                      if (store.hasMemberProfile) ...<Widget>[
                        const SizedBox(height: 14),
                        MenuGroup(children: <Widget>[
                          MenuRow(
                            key: const Key('open_member_app'),
                            icon: Icons.favorite_border_rounded,
                            title: tr('Open the matchmaking app'),
                            subtitle: tr('Your own profile, proposals and chats'),
                            onTap: () => context.go(AppRoutes.homeDiscovery),
                          ),
                        ]),
                      ],
                      if (store.isReviewer) ...<Widget>[
                        const SizedBox(height: 14),
                        const MenuGroup(children: <Widget>[TeamRow()]),
                      ],
                      const SizedBox(height: 22),
                      MenuGroup(children: <Widget>[
                        MenuRow(
                          key: const Key('desk_support'),
                          icon: Icons.support_agent_rounded,
                          title: tr('Chat with our team'),
                          subtitle: tr('Ask for help or tell us about a problem'),
                          lines: 3,
                          badge: store.supportUnread,
                          onTap: () => unawaited(context.push(AppRoutes.support)),
                        ),
                        MenuSwitchRow(
                          key: const Key('desk_notify'),
                          icon: Icons.notifications_none_rounded,
                          title: tr('Notifications'),
                          subtitle: tr('When a question comes, and news about your answers'),
                          value: store.wantsNotification('questions'),
                          onChanged: (bool v) => store.setWantsNotification('questions', v),
                        ),
                        MenuRow(
                          key: const Key('desk_how'),
                          icon: Icons.lightbulb_outline_rounded,
                          title: tr('How this works'),
                          subtitle: tr('Your work, in three steps'),
                          onTap: () => unawaited(context.push(AppRoutes.expertWelcome)),
                        ),
                        if (store.isGuardian)
                          MenuRow(
                            icon: Icons.family_restroom_rounded,
                            title: tr('The family member I help'),
                            subtitle: tr('Their profile, proposals and chats'),
                            onTap: () => unawaited(context.push(AppRoutes.familyView)),
                          ),
                      ]),
                      const SizedBox(height: 14),
                      MenuGroup(children: <Widget>[
                        MenuRow(
                          key: const Key('desk_language'),
                          icon: Icons.translate_rounded,
                          title: tr('Language'),
                          subtitle: store.language.label,
                          onTap: () => unawaited(pickLanguage(context)),
                        ),
                        MenuRow(
                          key: const Key('desk_login'),
                          icon: Icons.key_outlined,
                          title: tr('Email and password'),
                          subtitle: store.loginEmail.isEmpty ? tr('Not set yet') : store.loginEmail,
                          onTap: () => unawaited(context.push(AppRoutes.settingsLogin)),
                        ),
                        MenuRow(
                          icon: Icons.download_outlined,
                          title: tr('Download my data'),
                          subtitle: tr('A copy of what we hold about you'),
                          lines: 3,
                          onTap: () => unawaited(SettingsScreen.export(context, store)),
                        ),
                        MenuRow(
                          key: const Key('desk_delete'),
                          icon: Icons.delete_outline_rounded,
                          title: tr('Delete Account'),
                          subtitle: tr('Your page goes. Answers already given stay.'),
                          lines: 3,
                          onTap: () => unawaited(context.push(AppRoutes.deleteAccount)),
                        ),
                      ]),
                      const SizedBox(height: 18),
                      Center(
                        child: TextButton.icon(
                          key: const Key('desk_sign_out'),
                          style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
                          onPressed: () => unawaited(_signOut(context, store)),
                          icon: const Icon(Icons.logout_rounded, size: 18),
                          label: Text(tr('Sign out')),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  static Future<void> _signOut(BuildContext context, AppStore store) async {
    final bool? sure = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr('Sign out?')),
        content: Text(tr('Until you sign in again, new questions will not reach you on this phone.')),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('Stay'))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(tr('Sign out'))),
        ],
      ),
    );
    if (sure == true) store.signOut();
  }
}

class _Header extends StatelessWidget {
  const _Header(this.me);

  final QaExpert me;

  @override
  Widget build(BuildContext context) {
    final List<String> lines = <String>[
      <String>[deskRole(me), if (me.city.isNotEmpty) me.city].join(' · '),
      if (me.languages.isNotEmpty) me.languages.map((String l) => tr(l)).join(', '),
    ];
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppTheme.slate200)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Under the clock and battery too, so the cover reaches the top.
          ColoredBox(color: AppTheme.night, child: SizedBox(height: MediaQuery.paddingOf(context).top)),
          ExpertCover(name: me.name),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(child: Text(me.fullName, style: AppTheme.serif(26, color: AppTheme.night, height: 1.2))),
                    const SizedBox(width: 6),
                    const Icon(Icons.verified_rounded, size: 21, color: AppTheme.brand),
                  ],
                ),
                const SizedBox(height: 4),
                Text(lines.first, style: AppTheme.ts(14.5, FontWeight.w700, color: AppTheme.brand, height: 1.4)),
                if (lines.length > 1)
                  Text(lines.last, style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate500, height: 1.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
