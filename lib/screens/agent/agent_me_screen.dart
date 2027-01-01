import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app_router.dart';
import '../../l10n/app_strings.dart';
import '../../models/agent_desk.dart';
import '../../providers/app_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/frames.dart';
import '../../widgets/menu_rows.dart';
import '../../widgets/picker_sheets.dart';
import '../../widgets/tab_bar_inset.dart';
import '../expert/desk_parts.dart' show DeskNote;
import '../settings_screen.dart';
import '../team/team_home_screen.dart' show TeamRow;
import 'agent_parts.dart';

/// The agent's own details, as the team wrote them, how the work goes, and the
/// few things they can set.
class AgentMeScreen extends StatelessWidget {
  const AgentMeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AgentLoader(
        builder: (BuildContext context, AppStore store, AgentDesk desk) => SafeArea(
          bottom: false,
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, 20, 16, 28 + tabBarInset(context)),
            children: <Widget>[
              Center(child: PersonCircle(name: desk.name, size: 84, ring: AppTheme.goldAccent)),
              const SizedBox(height: 12),
              Text(desk.name, textAlign: TextAlign.center, style: AppTheme.serif(25, color: AppTheme.night, height: 1.2)),
              const SizedBox(height: 3),
              Text(
                <String>[tr('MyQalb agent'), if (desk.city.isNotEmpty) desk.city].join(' · '),
                textAlign: TextAlign.center,
                style: AppTheme.ts(14, FontWeight.w700, color: AppTheme.brand),
              ),
              if (desk.phone.isNotEmpty)
                Text(desk.phone, textAlign: TextAlign.center, style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate500, height: 1.5)),
              const SizedBox(height: 24),
              MenuTitle(tr('How it works')),
              const SizedBox(height: 6),
              ...agentHowItWorks(desk),
              DeskNote(
                tr('You see only the step someone is at, and numbers if they allow it. Proposals and chats are theirs: you cannot see or answer them.'),
                icon: Icons.lock_outline_rounded,
              ),
              if (store.isReviewer) ...<Widget>[
                const SizedBox(height: 18),
                const MenuGroup(children: <Widget>[TeamRow()]),
              ],
              const SizedBox(height: 22),
              MenuGroup(children: <Widget>[
                MenuRow(
                  key: const Key('agent_support'),
                  icon: Icons.support_agent_rounded,
                  title: tr('Chat with our team'),
                  subtitle: tr('Ask for help, or to change your name, city or number'),
                  lines: 3,
                  badge: store.supportUnread,
                  onTap: () => unawaited(context.push(AppRoutes.support)),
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
                  key: const Key('agent_language'),
                  icon: Icons.translate_rounded,
                  title: tr('Language'),
                  subtitle: store.language.label,
                  onTap: () => unawaited(pickLanguage(context)),
                ),
                MenuRow(
                  key: const Key('agent_login'),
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
                  key: const Key('agent_delete'),
                  icon: Icons.delete_outline_rounded,
                  title: tr('Delete Account'),
                  subtitle: tr('Your page and points go. The people you brought keep their profiles.'),
                  lines: 3,
                  onTap: () => unawaited(context.push(AppRoutes.deleteAccount)),
                ),
              ]),
              const SizedBox(height: 18),
              Center(
                child: TextButton.icon(
                  key: const Key('agent_sign_out'),
                  style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
                  onPressed: store.signOut,
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: Text(tr('Sign out')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
