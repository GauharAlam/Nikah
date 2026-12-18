/// A guardian reads and writes in one of the member's chats. Only with the
/// member's `read_chats` permission; both people in the chat are told.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snacks.dart';
import '../widgets/empty_state.dart';
import '../widgets/family_chat_text.dart';
import '../widgets/wali_bubble.dart';

/// How often an open chat asks for new messages.
const Duration _refreshEvery = Duration(seconds: 15);

class FamilyChatScreen extends StatefulWidget {
  const FamilyChatScreen({super.key, required this.other, this.name = ''});

  /// The person the member is talking to.
  final String other;
  final String name;

  @override
  State<FamilyChatScreen> createState() => _FamilyChatScreenState();
}

class _FamilyChatScreenState extends State<FamilyChatScreen> {
  final TextEditingController _text = TextEditingController();
  final ScrollController _scroll = ScrollController();
  late final AppStore _store = context.read<AppStore>();
  List<FamilyChatMessage> _messages = const <FamilyChatMessage>[];
  bool _loading = true;
  bool _sending = false;
  bool _olderDone = false;
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh(scroll: true));
    _timer = Timer.periodic(_refreshEvery, (_) => unawaited(_refresh()));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// The newest messages. Older ones already loaded stay on screen.
  Future<void> _refresh({bool scroll = false}) async {
    try {
      final List<FamilyChatMessage> latest = await _store.familyMessages(widget.other);
      if (!mounted) return;
      final Set<String> ids = latest.map((FamilyChatMessage m) => m.id).toSet();
      final bool grew = latest.isNotEmpty && (_messages.isEmpty || latest.last.id != _messages.last.id);
      setState(() {
        _messages = <FamilyChatMessage>[
          ..._messages.where((FamilyChatMessage m) => !ids.contains(m.id) && (latest.isEmpty || m.at.isBefore(latest.first.at))),
          ...latest,
        ];
        _loading = false;
        _error = null;
        if (latest.length < 50) _olderDone = true;
      });
      if (scroll || grew) _toBottom();
    } on BackendException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
      // Access was taken back or the chat closed: stop asking.
      if (e.kind == FailureKind.notAllowed || e.kind == FailureKind.notFound) _timer?.cancel();
    }
  }

  Future<void> _older() async {
    if (_messages.isEmpty) return;
    try {
      final List<FamilyChatMessage> older = await _store.familyMessages(widget.other, before: _messages.first.at);
      if (!mounted) return;
      setState(() {
        _messages = <FamilyChatMessage>[...older, ..._messages];
        if (older.length < 50) _olderDone = true;
      });
    } on BackendException catch (e) {
      if (mounted) showAppSnack(context, e.message);
    }
  }

  Future<void> _send() async {
    final String text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await _store.familySendMessage(widget.other, text);
      _text.clear();
      await _refresh(scroll: true);
    } on BackendException catch (e) {
      if (mounted) showAppSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Widget _message(FamilyChatMessage m) {
    final String time = DateFormat.jm().format(m.at);
    switch (m.from) {
      case FamilyChatFrom.system:
        return ChatNoteLine(
          id: m.id,
          time: time,
          text: m.noteAboutMember
              ? (m.note == 'wali_on'
                  ? trArgs('A {relation} on your side can now read and write in this chat.',
                      <String, Object>{'relation': relationWord(m.relationship)})
                  : trArgs('A {relation} on your side can no longer read this chat.',
                      <String, Object>{'relation': relationWord(m.relationship)}))
              : familyNoteText(note: m.note, relationship: m.relationship, ownFamily: false, otherName: widget.name),
        );
      case FamilyChatFrom.me:
        return WaliBubble(id: m.id, text: m.text, time: time, label: tr('You'), onRight: true);
      case FamilyChatFrom.wali:
        return WaliBubble(
          id: m.id,
          text: m.text,
          time: time,
          label: '${m.senderName ?? ''} · ${relationWord(m.relationship)}',
          onRight: m.noteAboutMember,
        );
      case FamilyChatFrom.member:
      case FamilyChatFrom.other:
        final bool ours = m.from == FamilyChatFrom.member;
        return Align(
          alignment: ours ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            key: Key('family_msg_${m.id}'),
            margin: const EdgeInsets.fromLTRB(14, 4, 14, 4),
            padding: const EdgeInsets.fromLTRB(14, 9, 14, 7),
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
            decoration: BoxDecoration(
              color: ours ? AppTheme.brand.withValues(alpha: 0.12) : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.slate200),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(m.text, style: AppTheme.ts(14.5, FontWeight.w500, color: AppTheme.slate900, height: 1.4)),
                const SizedBox(height: 3),
                Text(time, style: AppTheme.ts(10.5, FontWeight.w600, color: AppTheme.slate400)),
              ],
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(
        title: Text(widget.name.isEmpty ? tr('Chat') : widget.name),
        actions: <Widget>[
          IconButton(
            key: const Key('family_chat_refresh'),
            tooltip: tr('Refresh'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => _refresh(scroll: true),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Container(
              key: const Key('family_chat_notice'),
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.gold.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                tr('Both people in this chat can see that you read and write here. Your messages always show your name. Please write with care.'),
                style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.goldDeep, height: 1.35),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null && _messages.isEmpty
                      ? EmptyState(icon: Icons.lock_outline_rounded, title: tr('You cannot open this chat'), body: _error!)
                      : ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: _messages.length + (_olderDone ? 0 : 1),
                          itemBuilder: (BuildContext context, int i) {
                            if (!_olderDone && i == 0) {
                              return Center(
                                child: TextButton.icon(
                                  key: const Key('family_chat_older'),
                                  onPressed: _older,
                                  icon: const Icon(Icons.history_rounded, size: 16),
                                  label: Text(tr('Load earlier messages')),
                                ),
                              );
                            }
                            return _message(_messages[i - (_olderDone ? 0 : 1)]);
                          },
                        ),
            ),
            if (_error == null || _messages.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 8, 10),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        key: const Key('family_chat_input'),
                        controller: _text,
                        maxLength: 2000,
                        minLines: 1,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(hintText: tr('Message'), counterText: ''),
                      ),
                    ),
                    IconButton(
                      key: const Key('family_chat_send'),
                      tooltip: tr('Send'),
                      icon: const Icon(Icons.send_rounded, color: AppTheme.brand),
                      onPressed: _sending || _text.text.trim().isEmpty ? null : _send,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
