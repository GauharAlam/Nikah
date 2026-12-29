import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app_router.dart';
import '../../l10n/app_strings.dart';
import '../../providers/app_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/menu_rows.dart';
import '../../widgets/picker_sheets.dart';
import 'team_parts.dart';

/// What to be told about. For someone who is here only for the team, also
/// their sign-in, language and a way to become a member: they have no Me tab.
/// No member is named here, so it opens without the lock.
class TeamSettingsScreen extends StatelessWidget {
  const TeamSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.inbox, StoreArea.session, StoreArea.settings});
    Widget choice(String key, IconData icon, String title, String line) => MenuSwitchRow(
          key: Key('team_tell_$key'),
          icon: icon,
          title: title,
          subtitle: line,
          value: store.wantsNotification(key),
          onChanged: (bool v) => store.setWantsNotification(key, v),
        );
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: teamBar(context, tr('Team settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: <Widget>[
          Text(tr('Tell me about'), style: AppTheme.serif(27, color: AppTheme.night)),
          Text(
            tr('Only for you. Others on the team choose their own.'),
            style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate600, height: 1.45),
          ),
          const SizedBox(height: 16),
          MenuGroup(
            children: <Widget>[
              const _Always(),
              choice('teamProfiles', Icons.person_add_alt_1_outlined, tr('New profiles'), tr('And new IDs and live photos')),
              if (store.isAdmin) choice('teamChats', Icons.chat_bubble_outline_rounded, tr('Chats'), tr('When a member writes to the team')),
              choice('teamQuestions', Icons.question_answer_outlined, tr('Community questions'), tr('New questions to read')),
            ],
          ),
          const SizedBox(height: 14),
          TeamNote(
            tr("A notification never shows a member's name, photo or words. Others may see your phone."),
            icon: Icons.lock_outline_rounded,
          ),
          if (!store.hasMemberProfile && !store.isExpert) ..._account(context, store),
        ],
      ),
    );
  }

  List<Widget> _account(BuildContext context, AppStore store) => <Widget>[
        const SizedBox(height: 24),
        MenuTitle(tr('Your account')),
        MenuGroup(
          children: <Widget>[
            MenuRow(
              key: const Key('team_make_profile'),
              icon: Icons.favorite_border_rounded,
              title: tr('Make my own profile'),
              subtitle: tr('Only if you are looking for a match yourself'),
              lines: 2,
              onTap: () => unawaited(context.push(AppRoutes.quickStart)),
            ),
            if (store.isGuardian)
              MenuRow(
                icon: Icons.family_restroom_rounded,
                title: tr('The family member I help'),
                subtitle: tr('Their profile, proposals and chats'),
                lines: 2,
                onTap: () => unawaited(context.push(AppRoutes.familyView)),
              ),
            MenuRow(
              key: const Key('team_language'),
              icon: Icons.translate_rounded,
              title: tr('Language'),
              subtitle: store.language.label,
              onTap: () => unawaited(pickLanguage(context)),
            ),
            MenuRow(
              key: const Key('team_login'),
              icon: Icons.key_outlined,
              title: tr('Email and password'),
              subtitle: store.loginEmail.isEmpty ? tr('Not set yet') : store.loginEmail,
              onTap: () => unawaited(context.push(AppRoutes.settingsLogin)),
            ),
            MenuRow(
              icon: Icons.delete_outline_rounded,
              title: tr('Delete Account'),
              subtitle: tr('Your role on the team goes too.'),
              lines: 2,
              onTap: () => unawaited(context.push(AppRoutes.deleteAccount)),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Center(
          child: TextButton.icon(
            key: const Key('team_sign_out'),
            style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
            onPressed: store.signOut,
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: Text(tr('Sign out')),
          ),
        ),
      ];
}

/// Reports cannot be switched off.
class _Always extends StatelessWidget {
  const _Always();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(color: AppTheme.brandSoft, borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.flag_outlined, size: 18, color: AppTheme.brand),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(tr('Reports'), style: AppTheme.ts(14, FontWeight.w700, color: AppTheme.slate900)),
                  const SizedBox(height: 1),
                  Text(tr('Someone may be in trouble'), style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(tr('Always on'), style: AppTheme.ts(12.5, FontWeight.w700, color: AppTheme.goldDeep)),
          ],
        ),
      );
}
