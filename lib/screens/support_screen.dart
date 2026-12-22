// The member's chat with the Nikah team. Open to everyone signed in, also
// before their profile is live.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../models/support.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_brand.dart';
import '../widgets/app_snacks.dart';
import '../widgets/chat_composer.dart';
import '../widgets/load_states.dart';
import '../widgets/qa_parts.dart' show qaFailure;

/// What people write about most, each with words to start from.
const List<(IconData, String, String)> _topics = <(IconData, String, String)>[
  (Icons.badge_outlined, 'My profile', 'I need help with my profile: '),
  (Icons.workspace_premium_outlined, 'Payment or Premium', 'I have a question about a payment: '),
  (Icons.family_restroom_rounded, 'Adding my wali', 'I need help adding my wali: '),
  (Icons.flag_outlined, 'Report someone', 'I want to report a member: '),
  (Icons.build_outlined, 'Something is not working', 'Something is not working: '),
];

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key, this.draft = ''});

  /// Words already written in the box, ready to send or change.
  final String draft;

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  late final AppStore _store = context.read<AppStore>();
  late Stream<List<SupportMessage>> _messages = _store.supportMessages();
  late final TextEditingController _text = TextEditingController(text: widget.draft);
  final FocusNode _focus = FocusNode();
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final String text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    _text.clear();
    try {
      await _store.supportSend(text);
    } on Object catch (e) {
      if (!mounted) return;
      // Their words come back, unless they already began to write new ones.
      if (_text.text.isEmpty) _text.text = text;
      showAppSnack(context, qaFailure(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _start(String words) {
    _text.value = TextEditingValue(text: words, selection: TextSelection.collapsed(offset: words.length));
    _focus.requestFocus();
  }

  /// A reply shown on this page is read.
  void _markRead() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _store.supportUnread > 0) _store.markSupportRead();
      });

  @override
  Widget build(BuildContext context) {
    context.watchStore(const <StoreArea>{StoreArea.inbox});
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(
        titleSpacing: 0,
        // Opened from a notification there is no page behind this one.
        leading: context.canPop()
            ? null
            : IconButton(
                key: const Key('support_home'),
                tooltip: tr('Back'),
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.go(AppRoutes.homeDiscovery),
              ),
        title: Row(
          children: <Widget>[
            const NikahLogoMark(size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(tr('Nikah team'), style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900)),
                  Text(
                    tr('We answer as soon as we can'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Expanded(
              child: StreamBuilder<List<SupportMessage>>(
                stream: _messages,
                builder: (BuildContext context, AsyncSnapshot<List<SupportMessage>> snap) {
                  if (snap.hasError) {
                    return ErrorState(
                      message: qaFailure(snap.error!),
                      onRetry: () => setState(() => _messages = _store.supportMessages()),
                    );
                  }
                  if (!snap.hasData) return const AppSkeleton(rows: 3);
                  final List<SupportMessage> messages = snap.data!;
                  if (messages.isEmpty) return _Welcome(onTopic: _start);
                  _markRead();
                  // Newest at the bottom, where the list starts.
                  return ListView.builder(
                    key: const Key('support_messages'),
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                    itemCount: messages.length,
                    itemBuilder: (_, int i) {
                      final int at = messages.length - 1 - i;
                      final SupportMessage m = messages[at];
                      final SupportMessage? before = at == 0 ? null : messages[at - 1];
                      return _Bubble(
                        key: ValueKey<String>(m.id),
                        message: m,
                        newDay: before == null || !DateUtils.isSameDay(before.at, m.at),
                        follows: before?.fromTeam == m.fromTeam,
                      );
                    },
                  );
                },
              ),
            ),
            ChatComposer(
              controller: _text,
              focusNode: _focus,
              busy: _sending,
              maxLength: supportTextMax,
              hint: tr('Write to our team'),
              inputKey: const Key('support_input'),
              sendKey: const Key('support_send'),
              onSend: _send,
            ),
          ],
        ),
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.onTopic});

  final ValueChanged<String> onTopic;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        key: const Key('support_welcome'),
        padding: const EdgeInsets.all(22),
        child: Column(
          children: <Widget>[
            const NikahLogoMark(size: 68),
            const SizedBox(height: 18),
            Text(tr('How can we help?'), textAlign: TextAlign.center, style: AppTheme.serif(25, color: AppTheme.night)),
            const SizedBox(height: 6),
            Text(
              tr('Write to us here. A real person from our team reads it and answers, and you get a notification.'),
              textAlign: TextAlign.center,
              style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.slate600, height: 1.5),
            ),
            const SizedBox(height: 22),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: <Widget>[
                for (int i = 0; i < _topics.length; i++)
                  ActionChip(
                    key: Key('support_topic_$i'),
                    avatar: Icon(_topics[i].$1, size: 18, color: AppTheme.brand),
                    label: Text(tr(_topics[i].$2)),
                    onPressed: () => onTopic(tr(_topics[i].$3)),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            Text(
              tr('We never ask for a password, an OTP or a UPI PIN.'),
              textAlign: TextAlign.center,
              style: AppTheme.ts(12.5, FontWeight.w700, color: AppTheme.goldDeep, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({super.key, required this.message, required this.newDay, required this.follows});

  final SupportMessage message;
  final bool newDay;

  /// The message above is from the same side.
  final bool follows;

  @override
  Widget build(BuildContext context) {
    final bool team = message.fromTeam;
    const Radius round = Radius.circular(20);
    const Radius tail = Radius.circular(6);
    final Widget bubble = Container(
      margin: EdgeInsets.only(top: follows && !newDay ? 3 : 10),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
      decoration: BoxDecoration(
        color: team ? Colors.white : null,
        gradient: team ? null : chatMineGradient,
        borderRadius: BorderRadius.only(
          topLeft: round,
          topRight: round,
          bottomLeft: team ? tail : round,
          bottomRight: team ? round : tail,
        ),
        border: team ? Border.all(color: AppTheme.slate200) : null,
      ),
      child: Column(
        crossAxisAlignment: team ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: <Widget>[
          SelectableText(
            message.text,
            style: AppTheme.ts(14.5, FontWeight.w500, color: team ? AppTheme.slate900 : Colors.white, height: 1.4),
          ),
          const SizedBox(height: 3),
          Text(
            DateFormat.jm().format(message.at),
            style: AppTheme.ts(11, FontWeight.w500, color: team ? AppTheme.slate500 : Colors.white.withValues(alpha: 0.8)),
          ),
        ],
      ),
    );
    final Widget row = Align(alignment: team ? Alignment.centerLeft : Alignment.centerRight, child: bubble);
    if (!newDay) return row;
    final int ago = DateUtils.dateOnly(DateTime.now()).difference(DateUtils.dateOnly(message.at)).inDays;
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 2),
          child: Text(
            ago == 0 ? tr('Today') : ago == 1 ? tr('Yesterday') : AppStore.fmtDate(message.at),
            style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.slate500),
          ),
        ),
        row,
      ],
    );
  }
}
