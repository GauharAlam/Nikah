/// Pieces the pages of an agent share.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_config.dart';
import '../../l10n/app_strings.dart';
import '../../models/agent_desk.dart';
import '../../providers/app_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/app_snacks.dart';
import '../../widgets/load_states.dart';

/// Builds [builder] once the agent's page is loaded. Until then a placeholder,
/// or what went wrong with a way to try again.
class AgentLoader extends StatelessWidget {
  const AgentLoader({super.key, required this.builder});

  final Widget Function(BuildContext context, AppStore store, AgentDesk desk) builder;

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.agent, StoreArea.inbox, StoreArea.session});
    final AgentDesk? desk = store.agentDesk;
    if (desk != null) return builder(context, store, desk);
    final String? error = store.agentDeskError;
    return SafeArea(
      child: error == null
          ? const AppSkeleton(rows: 4)
          : Column(
              children: <Widget>[
                Expanded(child: ErrorState(message: tr(error), onRetry: store.refreshAgentDesk)),
                TextButton(key: const Key('agent_sign_out'), onPressed: store.signOut, child: Text(tr('Sign out'))),
                const SizedBox(height: 90),
              ],
            ),
    );
  }
}

/// The step in a word, with its colours.
({String label, IconData icon, Color bg, Color fg}) agentStepLook(AgentStep step) => switch (step) {
      AgentStep.waiting => (label: tr('Waiting for a yes'), icon: Icons.hourglass_empty_rounded, bg: AppTheme.warningBg, fg: AppTheme.warningInk),
      AgentStep.filling => (label: tr('Filling the form'), icon: Icons.edit_note_rounded, bg: AppTheme.infoBg, fg: AppTheme.info),
      AgentStep.checking => (label: tr('Our team is checking'), icon: Icons.verified_user_outlined, bg: AppTheme.brandSoft, fg: AppTheme.goldDeep),
      AgentStep.live => (label: tr('Live'), icon: Icons.check_circle_rounded, bg: AppTheme.successBg, fg: AppTheme.success),
      AgentStep.notLive => (label: tr('Not live now'), icon: Icons.pause_circle_outline_rounded, bg: AppTheme.slate100, fg: AppTheme.slate700),
      AgentStep.private => (label: tr('Private'), icon: Icons.lock_outline_rounded, bg: AppTheme.slate100, fg: AppTheme.slate700),
    };

class AgentStepPill extends StatelessWidget {
  const AgentStepPill(this.step, {super.key});

  final AgentStep step;

  @override
  Widget build(BuildContext context) {
    final ({String label, IconData icon, Color bg, Color fg}) look = agentStepLook(step);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: look.bg, borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(look.icon, size: 14, color: look.fg),
          const SizedBox(width: 5),
          Flexible(child: Text(look.label, style: AppTheme.ts(12, FontWeight.w700, color: look.fg))),
        ],
      ),
    );
  }
}

/// A number in a circle, a title and a line under it.
class AgentStepRow extends StatelessWidget {
  const AgentStepRow(this.number, this.title, this.body, {super.key});

  final int number;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: AppTheme.night, shape: BoxShape.circle),
            child: Text('$number', style: AppTheme.ts(14, FontWeight.w800, color: AppTheme.gold)),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900)),
                const SizedBox(height: 2),
                Text(body, style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.slate600, height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The work of an agent, from adding someone to their points.
List<Widget> agentHowItWorks(AgentDesk desk) => <Widget>[
      AgentStepRow(1, tr('Add a person'), tr('Ask them first. Then write their name, age, city and mobile number.')),
      AgentStepRow(2, tr('Send them the link'), tr('They sign in with their own number, say yes, and fill in the rest themselves.')),
      if (desk.pointsEach > 0)
        AgentStepRow(
          3,
          tr('Get your points'),
          trArgs('You get {points} points when a profile has been live for {days} days.',
              <String, Object>{'points': desk.pointsEach, 'days': desk.liveDays}),
        )
      else
        AgentStepRow(3, tr('See how it goes'), tr('You see here when their profile is live.')),
    ];

/// What an agent sends to someone they added. Signing in with any other number
/// or with Google would not find what the agent wrote, so it says so plainly.
String agentInvite({required String name, required String hint, required String agent}) => <String>[
      trArgs('Assalamu alaikum {name}', <String, Object>{'name': name}),
      tr('I have added your basic details on MyQalb, a marriage app for Muslims. Please open this link and install the app:'),
      AppConfig.shareSite,
      trArgs('In the app, choose "Continue with phone number" and use your number that ends with {hint}. Then say yes and fill in the rest yourself.',
          <String, Object>{'hint': hint}),
      agent,
    ].join('\n\n');

/// Said to someone who already said yes, and has not finished.
String agentReminder({required String name, required String agent}) => <String>[
      trArgs('Assalamu alaikum {name}', <String, Object>{'name': name}),
      tr('Your MyQalb profile is not finished yet. Please open the app and fill in what is left, so families can see it.'),
      AppConfig.shareSite,
      agent,
    ].join('\n\n');

/// WhatsApp with [text] ready. Without a number WhatsApp asks whom to send it to.
Uri whatsAppLink(String text, {String phone = ''}) =>
    Uri.parse('https://wa.me/${phone.isEmpty ? '' : '91$phone'}?text=${Uri.encodeComponent(text)}');

/// Sends [text] on WhatsApp, or in any other way.
class SendOnWhatsApp extends StatelessWidget {
  const SendOnWhatsApp({super.key, required this.text, required this.label, this.phone = ''});

  final String text;
  final String label;

  /// Ten digits, known only right after the agent typed them.
  final String phone;

  Future<void> _share() => SharePlus.instance.share(ShareParams(text: text));

  Future<void> _whatsApp(BuildContext context) async {
    bool opened = false;
    try {
      opened = await launchUrl(whatsAppLink(text, phone: phone), mode: LaunchMode.externalApplication);
    } on Object {
      // No WhatsApp and no browser. The other button still works.
    }
    if (!opened && context.mounted) showAppSnack(context, tr('WhatsApp did not open. Send it another way.'));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PrimaryButton(
          key: const Key('agent_whatsapp'),
          label: label,
          icon: Icons.chat_rounded,
          onPressed: () => unawaited(_whatsApp(context)),
        ),
        TextButton(key: const Key('agent_share'), onPressed: () => unawaited(_share()), child: Text(tr('Send it another way'))),
      ],
    );
  }
}
