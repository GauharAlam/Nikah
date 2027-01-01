/// One-to-one conversation with a match.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../config/app_config.dart';
import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../services/chat_text.dart';
import '../services/reply_suggestions.dart';
import '../services/scam_detector.dart';
import '../models/chat_message.dart';
import '../models/match_profile.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_card.dart';
import '../widgets/app_images.dart';
import '../widgets/chat_composer.dart';
import '../widgets/chat_limit_sheet.dart';
import '../widgets/chat_ticks.dart';
import '../widgets/wali_sheet.dart';
import '../models/personality.dart';
import '../widgets/personality_fit.dart';
import '../widgets/premium_badge.dart';
import '../widgets/family_chat_text.dart';
import '../widgets/report_sheet.dart';
import '../widgets/wali_bubble.dart';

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

  /// The member is reading older messages, so a new one must not pull them down.
  bool _away = false;

  /// Messages that came while [_away].
  int _fresh = 0;

  /// The quiz invitation was closed for this visit.
  bool _quizPromptClosed = false;

  /// Family members on either side who can read this chat. Asked again
  /// whenever a line about family access arrives.
  ChatReaders _readers = const ChatReaders();
  int _notesSeen = -1;
  late final AppStore _store = context.read<AppStore>();

  /// Messages from before this moment are already on screen when it opens,
  /// so only newer ones slide in.
  final DateTime _openedAt = DateTime.now().subtract(const Duration(seconds: 2));

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onTextChanged);
    _scrollController.addListener(_onScroll);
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

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final bool away = _scrollController.position.extentAfter > 260;
    if (away == _away) return;
    setState(() {
      _away = away;
      if (!away) _fresh = 0;
    });
  }

  // Rebuilds on any store change cause this to run. When the thread grows, go
  // to the newest message, unless the member is reading older ones; then the
  // button at the bottom counts them.
  void _listenForNewMessages(List<ChatMessage> messages) {
    if (messages.length == _seenCount) return;
    final int added = messages.length - _seenCount;
    final bool first = _seenCount == 0;
    _seenCount = messages.length;
    final bool mine = messages.isNotEmpty && messages.last.sender == MessageSender.user;
    // Older messages loaded at the top are no reason to move.
    final bool newest = first || (messages.isNotEmpty && messages.last.id != _lastId);
    _lastId = messages.isEmpty ? null : messages.last.id;
    if (!newest) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (first) {
        _jumpToBottomNow();
      } else if (!_away || mine) {
        _glideToBottom();
      } else if (added > 0) {
        setState(() => _fresh += added);
      }
      context.read<AppStore>().markThreadRead(widget.matchId);
    });
  }

  String? _lastId;

  void _loadReadersWhenNotesChange(List<ChatMessage> messages, bool open) {
    final int notes = messages.where((ChatMessage m) => m.note != null).length;
    if (!open || notes == _notesSeen) return;
    _notesSeen = notes;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final ChatReaders readers = await _store.chatReaders(widget.matchId);
        if (mounted) setState(() => _readers = readers);
      } on BackendException {
        // The notice is extra: the lines in the chat already say who can read it.
      }
    });
  }

  void _showReaders(MatchProfile match) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (BuildContext sheet) => SafeArea(
        child: Padding(
          key: const Key('chat_wali_sheet'),
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(tr('Family in this chat'), style: AppTheme.serif(22, color: AppTheme.night)),
              const SizedBox(height: 10),
              Text(
                tr('A family member can read and write here only because one of you allowed it in Family Circle. Their messages always show their name. Either of you can end the chat at any time.'),
                style: AppTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              if (_readers.mine.isNotEmpty)
                TextButton.icon(
                  key: const Key('chat_wali_manage'),
                  onPressed: () {
                    Navigator.of(sheet).pop();
                    context.push(AppRoutes.familyCircle);
                  },
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: Text(tr('Change in Family Circle')),
                ),
              TextButton.icon(
                key: const Key('chat_wali_end'),
                onPressed: () async {
                  Navigator.of(sheet).pop();
                  await confirmEndChat(context, match);
                },
                icon: const Icon(Icons.logout_rounded, size: 18, color: AppTheme.danger),
                label: Text(tr('End conversation'), style: const TextStyle(color: AppTheme.danger)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Their family members, who may be let into the chats, or a new invitation.
  /// Either one answers the question this chat asks at the start.
  Future<void> _openWali() async {
    final bool chosen = await showWaliSheet(context, _store, needed: _store.waliWait(widget.matchId) == WaliWait.mine);
    if (chosen && mounted) _store.rememberWaliChoice(widget.matchId);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _jumpToBottomNow();
    });
  }

  /// A short glide to the newest message, or a jump when motion is reduced.
  void _glideToBottom() {
    if (!_scrollController.hasClients) return;
    if (MediaQuery.of(context).disableAnimations) return _jumpToBottomNow();
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  /// Whether two messages sit together in one group of bubbles.
  static bool _together(ChatMessage a, ChatMessage b) =>
      a.sender == b.sender &&
      a.ownFamily == b.ownFamily &&
      _sameDay(a.createdAt, b.createdAt) &&
      b.createdAt.difference(a.createdAt).inMinutes.abs() < 5;

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  Widget _messageAt(AppStore store, List<ChatMessage> messages, int i) {
    final ChatMessage message = messages[i];
    final ChatMessage? before = i > 0 ? messages[i - 1] : null;
    final ChatMessage? after = i + 1 < messages.length ? messages[i + 1] : null;
    final bool newDay = before == null || !_sameDay(before.createdAt, message.createdAt);
    final Widget bubble = _MessageBubble(
      message: message,
      showSeen: store.isSeen(widget.matchId, message),
      onRetry: () => store.retryMessage(widget.matchId, message.id),
      firstInGroup: before == null || newDay || !_together(before, message),
      lastInGroup: after == null || !_together(message, after),
      animate: message.createdAt.isAfter(_openedAt),
      matchName: store.profileById(widget.matchId).firstName,
    );
    if (!newDay) return bubble;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[_DayChip(day: message.createdAt), bubble],
    );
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
        ChatEnd.team => tr('Our team closed this conversation to keep MyQalb safe.'),
        ChatEnd.lapsed => tr('This match could not start in time.'),
        _ => tr('This conversation has ended.'),
      };

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{
      StoreArea.chat, StoreArea.discovery, StoreArea.session, StoreArea.profile, StoreArea.family,
    });
    final MatchProfile match = store.profileById(widget.matchId);
    final List<ChatMessage> messages = store.messages(widget.matchId);
    final bool open = store.isThreadOpen(widget.matchId);
    final bool canLoadOlder = messages.length >= 50 && !store.reachedChatStart;
    _listenForNewMessages(messages);
    _loadReadersWhenNotesChange(messages, open);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 0,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: Border(bottom: BorderSide(color: AppTheme.slate200.withValues(alpha: 0.7))),
        title: _ChatTitle(
          match: match,
          onTap: () => context.push(AppRoutes.matchDetail(widget.matchId)),
        ),
        actions: <Widget>[
          IconButton(
            key: const Key('open_journey'),
            tooltip: tr('Nikah Journey'),
            icon: const Icon(Icons.route_outlined, size: 22),
            onPressed: () => context.push(AppRoutes.journey(widget.matchId)),
          ),
          if (open)
            IconButton(
              key: const Key('chat_wali_open'),
              tooltip: tr('Your wali in this chat'),
              icon: Icon(
                Icons.family_restroom_rounded,
                size: 22,
                color: store.chatWalis.isEmpty ? null : AppTheme.brand,
              ),
              onPressed: _openWali,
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
            if (open && !_readers.isEmpty)
              _FamilyReadersNotice(
                readers: _readers,
                name: match.firstName,
                onTap: () => _showReaders(match),
              ),
            if (open && !_quizPromptClosed)
              _PersonalityStrip(
                mine: store.personality,
                theirs: match.personality,
                name: match.firstName,
                onTakeQuiz: () => context.push(AppRoutes.personality),
                onClose: () => setState(() => _quizPromptClosed = true),
              ),
            Expanded(
              child: _ChatBackdrop(
                child: messages.isEmpty && open
                    ? _ChatWelcome(match: match)
                    : Stack(
                        children: <Widget>[
                          ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.fromLTRB(0, 8, 0, 12),
                        itemCount: messages.length + (canLoadOlder ? 1 : 0),
                        itemBuilder: (BuildContext context, int index) {
                          if (canLoadOlder && index == 0) {
                            return Center(
                              child: TextButton.icon(
                                key: const Key('load_older'),
                                onPressed: store.loadOlderMessages,
                                icon: const Icon(Icons.history_rounded, size: 16),
                                label: Text(tr('Load earlier messages')),
                              ),
                            );
                          }
                          return _messageAt(store, messages, index - (canLoadOlder ? 1 : 0));
                        },
                          ),
                          Positioned(
                            right: 14,
                            bottom: 12,
                            child: _JumpButton(shown: _away, fresh: _fresh, onTap: _glideToBottom),
                          ),
                        ],
                      ),
              ),
            ),
            if (ScamDetector.threadIsRisky(messages))
              const _ScamWarning()
            else if (messages.length <= _seedMessageCount)
              const _HadithQuoteStrip(),
            if (open && store.waliWait(widget.matchId) == WaliWait.mine)
              _WaliNeeded(invited: store.invitedWali, onAdd: _openWali)
            else if (open && store.waliWait(widget.matchId) == WaliWait.theirs)
              _ChatClosedCard(
                text: trArgs("The chat opens once {name}'s wali joins. We will tell you.",
                    <String, Object>{'name': match.firstName}),
              )
            else if (open && !store.waliChoiceMade(widget.matchId))
              _WaliChoice(
                onAdd: _openWali,
                onWithout: () => store.rememberWaliChoice(widget.matchId),
              )
            else if (open) ...<Widget>[
              _IcebreakerChips(ideas: _ideas(messages, match), onPick: _insertIcebreaker),
              ChatComposer(
                controller: _textController,
                focusNode: _focusNode,
                hint: tr('Write with ihsan…'),
                check: chatTextProblem,
                onSend: _sendMessage,
              ),
            ] else
              _ChatClosedCard(
                text: _closedText(store, match),
                action: store.waitingForMyRoom.any((MatchProfile p) => p.id == match.id)
                    ? TextButton(
                        key: const Key('chat_make_room'),
                        onPressed: () => showChatLimitSheet(context),
                        child: Text(tr('Make room')),
                      )
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}
