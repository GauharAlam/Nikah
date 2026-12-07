/// One-to-one conversation with a match.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../config/app_config.dart';
import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../services/reply_suggestions.dart';
import '../services/scam_detector.dart';
import '../models/chat_message.dart';
import '../models/match_profile.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_card.dart';
import '../widgets/app_images.dart';
import '../widgets/chat_limit_sheet.dart';
import '../widgets/report_sheet.dart';

part 'chat_screen_parts.dart';

/// The hadith quote strip shows only while a conversation is new.
const int _seedMessageCount = 4;

/// Full chat screen for one [MatchProfile], showing messages from
/// [AppStore.messages], reply ideas and a supervised input bar.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.matchId});

  final String matchId;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();

  int _seenCount = 0;
  late final AppStore _store = context.read<AppStore>();

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onTextChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _store.openThread(widget.matchId);
      _store.markThreadRead(widget.matchId);
      _scrollToBottom();
    });
  }

  @override
  void dispose() {
    _store.closeThread();
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  bool get _canSend => _textController.text.trim().isNotEmpty;

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  // Rebuilds on any store change cause this to run; when the thread grows,
  // jump to the bottom and clear the unread badge.
  void _listenForNewMessages(List<ChatMessage> messages) {
    if (messages.length == _seenCount) return;
    _seenCount = messages.length;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _jumpToBottomNow();
      context.read<AppStore>().markThreadRead(widget.matchId);
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _jumpToBottomNow();
    });
  }

  void _jumpToBottomNow() {
    if (!_scrollController.hasClients) return;
    _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
  }

  void _insertIcebreaker(String phrase) {
    final String base = _textController.text;
    _textController.text = base.isEmpty ? '$phrase ' : '$base $phrase';
    _textController.selection = TextSelection.fromPosition(
      TextPosition(offset: _textController.text.length),
    );
    _focusNode.requestFocus();
  }

  /// Reply ideas while the box is empty; short phrases once they are typing.
  List<String> _ideas(List<ChatMessage> messages, MatchProfile match) {
    if (_canSend) return ReplySuggestions.phrases;
    final List<String> ideas = ReplySuggestions.forThread(messages, match);
    return ideas.isEmpty ? ReplySuggestions.phrases : ideas;
  }

  Future<void> _reportConversation() =>
      showReportSheet(context, _store, widget.matchId, reportContext: 'conversation');

  void _sendMessage() {
    final String text = _textController.text.trim();
    if (text.isEmpty) return;
    context.read<AppStore>().sendMessage(widget.matchId, text);
    _textController.clear();
    _focusNode.unfocus();
    _scrollToBottom();
  }

  /// Why the chat is closed, said kindly. Never who else the other chose.
  String _closedText(AppStore store, MatchProfile match) => switch (store.chatEnd(match.id)) {
        ChatEnd.waiting => store.isWaitingForTheirRoom(match.id)
            ? trArgs('You both said yes. The chat opens once {name} makes room.', <String, Object>{'name': match.firstName})
            : tr('You both said yes. End one of your conversations to start this one.'),
        ChatEnd.theirs => tr('This conversation was closed with respect. May Allah write what is best for you.'),
        ChatEnd.mine => tr('You ended this conversation.'),
        ChatEnd.idle => tr('This conversation closed after a long quiet, to make room.'),
        ChatEnd.team => tr('Our team closed this conversation to keep Nikah safe.'),
        ChatEnd.lapsed => tr('This match could not start in time.'),
        _ => tr('This conversation has ended.'),
      };

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{
      StoreArea.chat, StoreArea.discovery, StoreArea.session, StoreArea.profile,
    });
    final MatchProfile match = store.profileById(widget.matchId);
    final List<ChatMessage> messages = store.messages(widget.matchId);
    final bool open = store.isThreadOpen(widget.matchId);
    final bool canLoadOlder = messages.length >= 50 && !store.reachedChatStart;
    _listenForNewMessages(messages);

    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 8,
        title: Row(
          children: <Widget>[
            AppAvatar(
              url: match.imageUrl,
              radius: 16,
              initials: match.firstName.isEmpty
                  ? '?'
                  : match.firstName.substring(0, 1).toUpperCase(),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          match.firstName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.ts(
                            15.5,
                            FontWeight.w800,
                            color: AppTheme.slate900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            key: const Key('open_journey'),
            tooltip: tr('Nikah Journey'),
            icon: const Icon(Icons.route_outlined, size: 22),
            onPressed: () => context.push(AppRoutes.journey(widget.matchId)),
          ),
          IconButton(
            tooltip: trArgs('View {name}\'s profile', <String, Object>{'name': match.firstName}),
            icon: const Icon(Icons.info_outline_rounded, size: 22),
            onPressed: () =>
                context.push(AppRoutes.matchDetail(widget.matchId)),
          ),
          IconButton(
            key: const Key('report_conversation'),
            tooltip: tr('Report this conversation'),
            icon: const Icon(Icons.flag_outlined, size: 22),
            onPressed: _reportConversation,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            if (AppConfig.guardianFeatures)
              _ChaperoneHeader(
                text: 'Supervised by ${store.guardian.name} & ${match.waliName}',
              ),
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(vertical: 10),
                itemCount: messages.length + (canLoadOlder ? 1 : 0),
                itemBuilder: (BuildContext context, int index) {
                  if (canLoadOlder && index == 0) {
                    return TextButton(
                      key: const Key('load_older'),
                      onPressed: store.loadOlderMessages,
                      child: Text(tr('Load earlier messages')),
                    );
                  }
                  final ChatMessage message = messages[index - (canLoadOlder ? 1 : 0)];
                  return _MessageBubble(
                    message: message,
                    showSeen: store.isSeen(widget.matchId, message),
                    onRetry: () => store.retryMessage(widget.matchId, message.id),
                  );
                },
              ),
            ),
            if (ScamDetector.threadIsRisky(messages))
              const _ScamWarning()
            else if (messages.length <= _seedMessageCount)
              const _HadithQuoteStrip(),
            if (open) ...<Widget>[
              _IcebreakerChips(ideas: _ideas(messages, match), onPick: _insertIcebreaker),
              _ChatInputBar(
                controller: _textController,
                focusNode: _focusNode,
                canSend: _canSend,
                onSend: _sendMessage,
              ),
            ] else
              Padding(
                key: const Key('chat_closed'),
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      _closedText(store, match),
                      textAlign: TextAlign.center,
                      style: AppTheme.bodySmall,
                    ),
                    if (store.waitingForMyRoom.any((MatchProfile p) => p.id == match.id))
                      TextButton(
                        key: const Key('chat_make_room'),
                        onPressed: () => showChatLimitSheet(context),
                        child: Text(tr('Make room')),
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
