import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../app_router.dart';
import '../../data/backend.dart';
import '../../l10n/app_strings.dart';
import '../../models/support.dart';
import '../../models/team_work.dart';
import '../../providers/app_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snacks.dart';
import '../../widgets/chat_composer.dart';
import '../../widgets/frames.dart';
import '../../widgets/load_states.dart';
import '../../widgets/qa_parts.dart' show qaFailure;
import 'team_parts.dart';

/// What members ask most, each with an answer to start from. It is put in the
/// box in the language of this phone, to read and change before it goes.
const List<(String, String)> _ready = <(String, String)>[
  ('Add a wali', 'Open Me, then Family Circle, then Invite family. Send the code to your wali.'),
  ('When is my ID checked?', 'A person from our team checks every ID. You get a notification when yours is done.'),
  ('Change my photo', 'Open Me, then Edit Biodata. Your photos are there, to add, remove or move.'),
];

/// A member's chat with the team, for an admin. The member sees "Nikah team",
/// never who wrote.
class TeamChatScreen extends StatelessWidget {
  const TeamChatScreen({super.key, required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context) => TeamGate(title: tr('Chat'), builder: (_) => _Chat(uid: uid));
}

class _Chat extends StatefulWidget {
  const _Chat({required this.uid});

  final String uid;

  @override
  State<_Chat> createState() => _ChatState();
}

class _ChatState extends State<_Chat> with TeamBusy<_Chat> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode();
  late final AppStore _store = context.read<AppStore>();
  TeamThread? _thread;
  String? _error;
  DateTime? _seen;

  @override
  void initState() {
    super.initState();
    _seen = _store.teamInbox?.chat(widget.uid)?.at;
    _store.addListener(_news);
    _text.addListener(_typing);
    unawaited(_load());
  }

  @override
  void dispose() {
    _store.removeListener(_news);
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// The ready answers go away once there are words, so a tap never takes them.
  bool _empty = true;
  void _typing() {
    if (_text.text.isEmpty != _empty) setState(() => _empty = _text.text.isEmpty);
  }

  /// They wrote again after an answer: the list says so first.
  void _news() {
    final DateTime? at = _store.teamInbox?.chat(widget.uid)?.at;
    if (at == _seen) return;
    _seen = at;
    if (at != null) unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final TeamThread thread = await _store.backend!.getTeamThread(widget.uid);
      if (mounted) {
        setState(() {
          _thread = thread;
          _error = null;
        });
      }
    } on Object catch (e) {
      if (!mounted) return;
      if (_thread != null) return showAppSnack(context, qaFailure(e));
      setState(() => _error = qaFailure(e));
    }
  }

  Future<void> _send() async {
    final String text = _text.text.trim();
    if (text.isEmpty || busy) return;
    _text.clear();
    final bool sent = await run((Backend b) => b.replyAsTeam(widget.uid, text));
    if (!mounted) return;
    if (!sent) {
      // Their words come back, unless they already began to write new ones.
      if (_text.text.isEmpty) _text.text = text;
      return;
    }
    final TeamThread t = _thread!;
    setState(() => _thread = TeamThread(uid: t.uid, name: t.name, messages: <TeamMessage>[
          ...t.messages,
          TeamMessage(id: 'sent-${t.messages.length}', fromTeam: true, text: text, at: DateTime.now()),
        ]));
  }

  Future<void> _done() async {
    if (await run((Backend b) => b.closeTeamThread(widget.uid)) && mounted) await leave(tr('This chat is done.'));
  }

  void _use(String answer) {
    _text.value = TextEditingValue(text: answer, selection: TextSelection.collapsed(offset: answer.length));
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final TeamThread? t = _thread;
    if (t == null) {
      return Scaffold(
        backgroundColor: AppTheme.paper,
        appBar: teamBar(context, tr('Chat')),
        body: _error == null
            ? const AppSkeleton(rows: 3)
            : ErrorState(
                message: _error!,
                onRetry: () {
                  setState(() => _error = null);
                  unawaited(_load());
                },
              ),
      );
    }
    final String name = t.name.isEmpty ? tr('Member') : t.name;
    final String first = name.split(' ').first;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(
        titleSpacing: 0,
        centerTitle: false,
        leading: IconButton(
          key: const Key('team_back'),
          tooltip: tr('Back'),
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.team),
        ),
        title: InkWell(
          key: const Key('team_chat_profile'),
          onTap: () => AppNav.pushOnce(GoRouter.of(context), AppRoutes.teamProfile(widget.uid)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: <Widget>[
                PersonCircle(name: name, size: 38),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900)),
                      Text(tr('See profile'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: <Widget>[
          if (t.waiting)
            TextButton(key: const Key('team_chat_done'), onPressed: busy ? null : () => unawaited(_done()), child: Text(tr('Done'))),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Expanded(
              child: ListView.builder(
                key: const Key('team_messages'),
                reverse: true,
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                itemCount: t.messages.length + 1,
                itemBuilder: (_, int i) {
                  if (i == t.messages.length) {
                    return TeamNote(
                      trArgs('{name} sees "Nikah team", never your name.', <String, Object>{'name': first}),
                      icon: Icons.visibility_off_outlined,
                    );
                  }
                  final int at = t.messages.length - 1 - i;
                  final TeamMessage m = t.messages[at];
                  return _Bubble(message: m, newDay: at == 0 || !DateUtils.isSameDay(t.messages[at - 1].at, m.at));
                },
              ),
            ),
            if (t.waiting && _empty)
              SizedBox(
                height: 56,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                  itemCount: _ready.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, int i) => ActionChip(
                    key: Key('team_ready_$i'),
                    label: Text(tr(_ready[i].$1)),
                    onPressed: () => _use(tr(_ready[i].$2)),
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: AppTheme.slate300),
                    shape: const StadiumBorder(),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                  ),
                ),
              ),
            ChatComposer(
              controller: _text,
              focusNode: _focus,
              busy: busy,
              maxLength: supportTextMax,
              hint: trArgs('Write to {name}', <String, Object>{'name': first}),
              inputKey: const Key('team_input'),
              sendKey: const Key('team_send'),
              onSend: () => unawaited(_send()),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.newDay});

  final TeamMessage message;
  final bool newDay;

  @override
  Widget build(BuildContext context) {
    final bool team = message.fromTeam;
    const Radius round = Radius.circular(20);
    const Radius tail = Radius.circular(6);
    final int ago = DateUtils.dateOnly(DateTime.now()).difference(DateUtils.dateOnly(message.at)).inDays;
    return Column(
      children: <Widget>[
        if (newDay)
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 2),
            child: Text(
              ago == 0 ? tr('Today') : ago == 1 ? tr('Yesterday') : AppStore.fmtDate(message.at),
              style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.slate500),
            ),
          ),
        Align(
          alignment: team ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.only(top: 9),
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            decoration: BoxDecoration(
              color: team ? null : Colors.white,
              gradient: team ? chatMineGradient : null,
              border: team ? null : Border.all(color: AppTheme.slate200),
              borderRadius: BorderRadius.only(
                topLeft: round,
                topRight: round,
                bottomLeft: team ? round : tail,
                bottomRight: team ? tail : round,
              ),
            ),
            child: Column(
              crossAxisAlignment: team ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: <Widget>[
                SelectableText(
                  message.text,
                  style: AppTheme.ts(14.5, FontWeight.w500, color: team ? Colors.white : AppTheme.slate900, height: 1.4),
                ),
                const SizedBox(height: 3),
                Text(
                  DateFormat.jm().format(message.at),
                  style: AppTheme.ts(11, FontWeight.w500, color: team ? Colors.white.withValues(alpha: 0.8) : AppTheme.slate500),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
