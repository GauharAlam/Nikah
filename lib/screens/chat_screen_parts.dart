// Private widgets backing the chat screen: the backdrop, bubbles, day
// separators, reply ideas and the composer.

part of 'chat_screen.dart';

// ─── Backdrop ─────────────────────────────────────────────────────────────────

/// A soft wash with a faint pattern of eight-point stars behind the messages.
class _ChatBackdrop extends StatelessWidget {
  const _ChatBackdrop({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFFF6FFF8), Color(0xFFEAF7E4)],
        ),
      ),
      child: CustomPaint(
        painter: const _StarPattern(),
        child: child,
      ),
    );
  }
}

class _StarPattern extends CustomPainter {
  const _StarPattern();

  static const double _gap = 72;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = AppTheme.brand.withValues(alpha: 0.045)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    int row = 0;
    for (double y = _gap / 2; y < size.height + _gap; y += _gap * 0.8, row++) {
      final double shift = row.isEven ? 0 : _gap / 2;
      for (double x = shift; x < size.width + _gap; x += _gap) {
        _star(canvas, Offset(x, y), 9, paint);
      }
    }
  }

  // Two squares, one turned 45°, make the eight-point star.
  void _star(Canvas canvas, Offset c, double r, Paint paint) {
    final Rect square = Rect.fromCenter(center: c, width: r * 1.5, height: r * 1.5);
    canvas.drawRect(square, paint);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(0.785398);
    canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: r * 1.5, height: r * 1.5), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StarPattern oldDelegate) => false;
}

// ─── Header ───────────────────────────────────────────────────────────────────

/// The match's photo in a green ring, their name, and a quiet status line.
class _ChatTitle extends StatelessWidget {
  const _ChatTitle({required this.match, required this.onTap});

  final MatchProfile match;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Only what the server says: never an invented "online".
    final (String activity, bool live) = match.activeNow
        ? (tr('Active now'), true)
        : match.activeDaysAgo == 0
            ? (tr('Active today'), false)
            : (tr('Your match on Nikah'), false);
    final Personality? personality = match.personality;
    final String status = personality == null ? activity : '$activity · ${personality.type.label}';
    return InkWell(
      key: const Key('chat_title'),
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: chatMineGradient),
              child: Container(
                padding: const EdgeInsets.all(1.5),
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                child: AppAvatar(
                  url: match.imageUrl,
                  radius: 18,
                  initials: match.firstName.isEmpty ? '?' : match.firstName.substring(0, 1).toUpperCase(),
                ),
              ),
            ),
            const SizedBox(width: 10),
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
                          style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900),
                        ),
                      ),
                      if (match.isPremium) ...<Widget>[
                        const SizedBox(width: 6),
                        const PremiumBadge(key: Key('chat_premium'), compact: true),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: <Widget>[
                      if (live) ...<Widget>[
                        const _PulseDot(),
                        const SizedBox(width: 5),
                      ] else ...<Widget>[
                        const Icon(Icons.verified_user_outlined, size: 12, color: AppTheme.goldAccent),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: Text(
                          status,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.ts(11.5, FontWeight.w600,
                              color: live ? AppTheme.brand : AppTheme.slate500),
                        ),
                      ),
                    ],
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

/// A small green dot that breathes while the match is active.
class _PulseDot extends StatefulWidget {
  const _PulseDot();

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (calmMotion(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppTheme.brand,
          boxShadow: <BoxShadow>[
            BoxShadow(color: AppTheme.brand.withValues(alpha: 0.45 * (1 - _c.value)), blurRadius: 2 + 6 * _c.value, spreadRadius: 3 * _c.value),
          ],
        ),
      ),
    );
  }
}

// ─── Notices ──────────────────────────────────────────────────────────────────

/// Shown when a message looks like a known scam. It never blocks the chat.
class _ScamWarning extends StatelessWidget {
  const _ScamWarning();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
      child: Material(
        color: AppTheme.dangerBg,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: const Key('scam_warning'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push(AppRoutes.safety),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: <Widget>[
                const Icon(Icons.shield_outlined, size: 18, color: AppTheme.danger),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr('Be careful. Never send money or share codes with someone you '
                    'have not met with your family. Tap to learn more.'),
                    style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.slate800, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Emerald supervision strip rendered directly under the app bar.
class _ChaperoneHeader extends StatelessWidget {
  const _ChaperoneHeader({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
      decoration: const BoxDecoration(gradient: AppTheme.brandWash),
      child: Row(
        children: <Widget>[
          Expanded(child: ChaperoneBadge(text: text)),
          const SizedBox(width: 10),
          const Icon(Icons.shield_outlined, size: 13, color: AppTheme.gold),
        ],
      ),
    );
  }
}

/// A hadith card shown while the conversation is new.
class _HadithQuoteStrip extends StatelessWidget {
  const _HadithQuoteStrip();

  @override
  Widget build(BuildContext context) {
    return _Appear(
      animate: true,
      from: const Offset(0, 0.3),
      child: Container(
        key: const Key('chat_hadith'),
        margin: const EdgeInsets.fromLTRB(14, 6, 14, 2),
        padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: <Color>[AppTheme.gold.withValues(alpha: 0.55), Colors.white],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.goldAccent.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 28,
              height: 28,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: chatMineGradient),
              child: const Icon(Icons.format_quote_rounded, size: 16, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '"A good word is charity." — The Prophet Muhammad ﷺ '
                '(Bukhari & Muslim)',
                style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.goldInk, height: 1.4)
                    .copyWith(fontStyle: FontStyle.italic),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Before the first message: a warm card that invites a salam.
class _ChatWelcome extends StatelessWidget {
  const _ChatWelcome({required this.match});

  final MatchProfile match;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: _Appear(
          animate: true,
          from: const Offset(0, 0.15),
          child: Container(
            key: const Key('chat_welcome'),
            padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: AppTheme.slate200),
              boxShadow: <BoxShadow>[
                BoxShadow(color: AppTheme.night.withValues(alpha: 0.06), blurRadius: 24, offset: const Offset(0, 10)),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: chatMineGradient),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                    child: AppAvatar(
                      url: match.imageUrl,
                      radius: 34,
                      initials: match.firstName.isEmpty ? '?' : match.firstName.substring(0, 1).toUpperCase(),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  trArgs('Say salam to {name}', <String, Object>{'name': match.firstName}),
                  textAlign: TextAlign.center,
                  style: AppTheme.serif(22, color: AppTheme.night, height: 1.2),
                ),
                const SizedBox(height: 6),
                Text(
                  tr('You both said yes. Begin with kindness; this conversation is private and kept safe.'),
                  textAlign: TextAlign.center,
                  style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate600, height: 1.45),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    const Icon(Icons.shield_outlined, size: 15, color: AppTheme.brand),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        tr('Only text here: no photos, numbers or links.'),
                        textAlign: TextAlign.center,
                        style: AppTheme.ts(12, FontWeight.w700, color: AppTheme.goldDeep, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Messages ─────────────────────────────────────────────────────────────────

/// "Today", "Yesterday" or the date, between days of messages.
class _DayChip extends StatelessWidget {
  const _DayChip({required this.day});

  final DateTime day;

  String _label() {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final int ago = today.difference(DateTime(day.year, day.month, day.day)).inDays;
    if (ago == 0) return tr('Today');
    if (ago == 1) return tr('Yesterday');
    return AppStore.fmtDate(day);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppTheme.slate200),
          ),
          child: Text(
            _label(),
            style: AppTheme.ts(11, FontWeight.w700, color: AppTheme.slate500),
          ),
        ),
      ),
    );
  }
}

/// Slides and fades a child in once, the first time it is built.
class _Appear extends StatefulWidget {
  const _Appear({super.key, required this.child, required this.animate, this.from = const Offset(0, 0.25), this.delay = Duration.zero, this.popFrom});

  final Widget child;
  final bool animate;
  final Offset from;
  final Duration delay;

  /// The corner a bubble grows out of, with a small spring. Null only fades in.
  final Alignment? popFrom;

  @override
  State<_Appear> createState() => _AppearState();
}

class _AppearState extends State<_Appear> with SingleTickerProviderStateMixin {
  static const int _ms = 320;

  // The delay is the first part of the animation, so no timer is left behind.
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _ms + widget.delay.inMilliseconds),
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _c,
    curve: Interval(
      widget.delay.inMilliseconds / (_ms + widget.delay.inMilliseconds),
      1,
      curve: Curves.easeOutCubic,
    ),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!widget.animate || calmMotion(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curve,
      child: SlideTransition(
        position: Tween<Offset>(begin: widget.from, end: Offset.zero).animate(_curve),
        child: ScaleTransition(
          alignment: widget.popFrom ?? Alignment.center,
          scale: Tween<double>(begin: widget.popFrom == null ? 0.94 : 0.6, end: 1)
              .chain(CurveTween(curve: widget.popFrom == null ? Curves.linear : Curves.easeOutBack))
              .animate(_c),
          child: widget.child,
        ),
      ),
    );
  }
}

/// One message. Bubbles from the same person close together form a group;
/// only the last in a group has a tail.
class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.showSeen,
    required this.onRetry,
    this.firstInGroup = true,
    this.lastInGroup = true,
    this.animate = false,
    this.matchName = '',
  });

  final ChatMessage message;

  /// The other member's first name, for lines about their family.
  final String matchName;

  /// True only once the other member has really read this message.
  final bool showSeen;
  final VoidCallback onRetry;
  final bool firstInGroup;
  final bool lastInGroup;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    return switch (message.sender) {
      MessageSender.user => _Appear(
          animate: animate,
          from: const Offset(0.1, 0.35),
          popFrom: Alignment.bottomRight,
          child: isOnlyEmoji(message.text) ? _emoji(context, mine: true) : _userBubble(context),
        ),
      MessageSender.match => _Appear(
          animate: animate,
          from: const Offset(-0.1, 0.35),
          popFrom: Alignment.bottomLeft,
          child: isOnlyEmoji(message.text) ? _emoji(context, mine: false) : _matchBubble(context),
        ),
      MessageSender.chaperone when message.relationship != null => WaliBubble(
          id: message.id,
          text: message.text,
          time: message.time,
          onRight: message.ownFamily,
          label: message.ownFamily
              ? '${message.senderName ?? ''} · ${trArgs('your {relation}', <String, Object>{'relation': relationWord(message.relationship)})}'
              : '${message.senderName ?? ''} · ${trArgs("{name}'s {relation}", <String, Object>{'name': matchName, 'relation': relationWord(message.relationship)})}',
        ),
      MessageSender.chaperone => _chaperoneShell(context),
      MessageSender.system when message.note != null => ChatNoteLine(
          id: message.id,
          time: message.time,
          text: familyNoteText(
            note: message.note,
            relationship: message.relationship,
            ownFamily: message.ownFamily,
            otherName: matchName,
          ),
        ),
      MessageSender.system => _systemPill(context),
    };
  }

  BorderRadius _radius({required bool mine}) {
    const Radius round = Radius.circular(20);
    const Radius tight = Radius.circular(6);
    return BorderRadius.only(
      topLeft: !mine && !firstInGroup ? tight : round,
      bottomLeft: !mine ? (lastInGroup ? const Radius.circular(4) : tight) : round,
      topRight: mine && !firstInGroup ? tight : round,
      bottomRight: mine ? (lastInGroup ? const Radius.circular(4) : tight) : round,
    );
  }

  TickState get _ticks => switch (message.state) {
        MessageState.sending => TickState.sending,
        MessageState.failed => TickState.failed,
        MessageState.sent => showSeen ? TickState.seen : TickState.sent,
      };

  /// The time, or what is happening to the message until it has one.
  String get _when => message.state == MessageState.sent ? message.time : ChatTicks.label(_ticks);

  /// Emoji alone: large, with no bubble behind.
  Widget _emoji(BuildContext context, {required bool mine}) {
    final bool failed = message.state == MessageState.failed;
    final Widget body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: <Widget>[
        Text(message.text, style: const TextStyle(fontSize: 44, height: 1.2)),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(_when, style: AppTheme.ts(10.5, FontWeight.w600, color: failed ? AppTheme.danger : AppTheme.slate500)),
            if (mine) ...<Widget>[
              const SizedBox(width: 5),
              ChatTicks(
                key: ValueKey<String>('ticks_${message.id}'),
                state: _ticks,
                color: failed ? AppTheme.danger : AppTheme.slate500,
                seenColor: ChatTicks.seenBlueOnLight,
              ),
            ],
          ],
        ),
      ],
    );
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        key: Key('chat_bubble_${message.id}'),
        padding: _margin,
        child: failed
            ? GestureDetector(key: Key('retry_${message.id}'), behavior: HitTestBehavior.opaque, onTap: onRetry, child: body)
            : body,
      ),
    );
  }

  EdgeInsets get _margin => EdgeInsets.fromLTRB(14, firstInGroup ? 6 : 1.5, 14, lastInGroup ? 6 : 1.5);

  Widget _userBubble(BuildContext context) {
    final bool failed = message.state == MessageState.failed;
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        key: Key('chat_bubble_${message.id}'),
        margin: _margin,
        padding: const EdgeInsets.fromLTRB(14, 10, 12, 7),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        decoration: BoxDecoration(
          gradient: failed ? null : chatMineGradient,
          color: failed ? AppTheme.danger : null,
          borderRadius: _radius(mine: true),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: (failed ? AppTheme.danger : AppTheme.midnight).withValues(alpha: 0.22),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Text(
              message.text,
              style: AppTheme.ts(14.5, FontWeight.w500, color: Colors.white, height: 1.4),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  _when,
                  style: AppTheme.ts(10.5, FontWeight.w600, color: Colors.white.withValues(alpha: 0.78)),
                ),
                const SizedBox(width: 5),
                ChatTicks(key: ValueKey<String>('ticks_${message.id}'), state: _ticks),
              ],
            ),
            if (failed) ...<Widget>[
              const SizedBox(height: 6),
              GestureDetector(
                key: Key('retry_${message.id}'),
                onTap: onRetry,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(Icons.refresh_rounded, size: 14, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(tr('Tap to retry'), style: AppTheme.ts(11.5, FontWeight.w800, color: Colors.white)),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _matchBubble(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        key: Key('chat_bubble_${message.id}'),
        margin: _margin,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 7),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: _radius(mine: false),
          border: Border.all(color: AppTheme.slate200.withValues(alpha: 0.8)),
          boxShadow: <BoxShadow>[
            BoxShadow(color: AppTheme.night.withValues(alpha: 0.06), blurRadius: 12, offset: const Offset(0, 4)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Text(
              message.text,
              style: AppTheme.ts(14.5, FontWeight.w500, color: AppTheme.slate900, height: 1.4),
            ),
            const SizedBox(height: 4),
            Text(
              message.time,
              style: AppTheme.ts(10.5, FontWeight.w600, color: AppTheme.slate400),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chaperoneShell(BuildContext context) {
    return Container(
      key: Key('chat_bubble_${message.id}'),
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.lock_outline_rounded, size: 13, color: AppTheme.slate500),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message.text,
              style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500, height: 1.4)
                  .copyWith(fontStyle: FontStyle.italic),
            ),
          ),
          const SizedBox(width: 10),
          Text(message.time, style: AppTheme.ts(9.5, FontWeight.w500, color: AppTheme.slate400)),
        ],
      ),
    );
  }

  Widget _systemPill(BuildContext context) {
    return Align(
      alignment: Alignment.center,
      child: Container(
        key: Key('chat_bubble_${message.id}'),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: AppTheme.gold.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppTheme.goldAccent.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.auto_awesome_rounded, size: 13, color: AppTheme.goldDeep),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                message.text,
                style: AppTheme.ts(11.5, FontWeight.w700, color: AppTheme.goldDeep, height: 1.35),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              message.time,
              style: AppTheme.ts(10, FontWeight.w500, color: AppTheme.goldDeep.withValues(alpha: 0.7)),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Reply ideas and composer ─────────────────────────────────────────────────

/// Tap-to-insert reply ideas; nothing is sent automatically. The row sizes
/// itself to the text, so large text never gets cut off.
class _IcebreakerChips extends StatelessWidget {
  const _IcebreakerChips({required this.ideas, required this.onPick});

  final List<String> ideas;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      key: const Key('reply_ideas'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          for (int i = 0; i < ideas.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: 8),
            _Appear(
              key: ValueKey<String>('idea_${ideas[i]}'),
              animate: true,
              from: const Offset(0, 0.4),
              delay: Duration(milliseconds: 40 * i.clamp(0, 6)),
              child: _IcebreakerChip(phrase: ideas[i], onPick: onPick),
            ),
          ],
        ],
      ),
    );
  }
}

class _IcebreakerChip extends StatelessWidget {
  const _IcebreakerChip({required this.phrase, required this.onPick});

  final String phrase;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: StadiumBorder(side: BorderSide(color: AppTheme.goldAccent.withValues(alpha: 0.45))),
      shadowColor: AppTheme.night.withValues(alpha: 0.2),
      elevation: 1.5,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => onPick(phrase),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.auto_awesome_rounded, size: 13, color: AppTheme.goldAccent),
              const SizedBox(width: 6),
              Text(
                phrase,
                style: AppTheme.ts(12.5, FontWeight.w700, color: AppTheme.midnight, height: 1.2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown in place of the composer when the conversation cannot go on.
class _ChatClosedCard extends StatelessWidget {
  const _ChatClosedCard({required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('chat_closed'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: <BoxShadow>[
          BoxShadow(color: AppTheme.night.withValues(alpha: 0.06), blurRadius: 18, offset: const Offset(0, -4)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: AppTheme.slate100),
            child: const Icon(Icons.lock_outline_rounded, size: 18, color: AppTheme.slate500),
          ),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate600, height: 1.45),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// Under the chat header: how the two personalities fit, or an invitation to
/// take the quiz. Nothing when only the other person has not taken it.
class _PersonalityStrip extends StatelessWidget {
  const _PersonalityStrip({
    required this.mine,
    required this.theirs,
    required this.name,
    required this.onTakeQuiz,
    required this.onClose,
  });

  final Personality? mine;
  final Personality? theirs;
  final String name;
  final VoidCallback onTakeQuiz;
  final VoidCallback onClose;

  void _showFit(BuildContext context, Personality me, Personality them) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (BuildContext context) => SafeArea(
        child: Padding(
          key: const Key('chat_personality_sheet'),
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  PersonalityFitRing(fit: me.fitWith(them), size: 64),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      trArgs('You and {name}', <String, Object>{'name': name}),
                      style: AppTheme.serif(22, color: AppTheme.night),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              for (final (String who, Personality p) in <(String, Personality)>[(tr('You'), me), (name, them)])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: <Widget>[
                      Icon(p.type.icon, size: 20, color: AppTheme.brand),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text.rich(
                          TextSpan(children: <InlineSpan>[
                            TextSpan(text: '$who: ', style: AppTheme.ts(13.5, FontWeight.w600, color: AppTheme.slate600)),
                            TextSpan(text: p.type.label, style: AppTheme.ts(13.5, FontWeight.w800, color: AppTheme.night)),
                          ]),
                        ),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 18),
              for (final String note in personalityFitNotes(me, them))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(note, style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate700, height: 1.45)),
                ),
              Text(
                tr('A fun guide to start a conversation, not a verdict.'),
                style: AppTheme.ts(11.5, FontWeight.w500, color: AppTheme.slate500),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Personality? me = mine;
    final Personality? them = theirs;
    if (me != null && them == null) return const SizedBox.shrink();
    final bool fit = me != null && them != null;
    return Container(
      key: Key(fit ? 'chat_personality_fit' : 'chat_personality_prompt'),
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: <Color>[AppTheme.brandSoft, AppTheme.ivoryWarm]),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.mist.withValues(alpha: 0.7)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: fit ? () => _showFit(context, me, them) : onTakeQuiz,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
            child: Row(
              children: <Widget>[
                Icon(fit ? them.type.icon : Icons.psychology_outlined, size: 20, color: AppTheme.brand),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    fit
                        ? trArgs('{fit}% personality fit · {name} is a {type}',
                            <String, Object>{'fit': me.fitWith(them), 'name': name, 'type': them.type.label})
                        : trArgs('Take the 2-minute personality quiz and see how you fit with {name}',
                            <String, Object>{'name': name}),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.ts(12.5, FontWeight.w700, color: AppTheme.night, height: 1.3),
                  ),
                ),
                if (fit)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Icon(Icons.chevron_right_rounded, color: AppTheme.slate500),
                  )
                else
                  IconButton(
                    key: const Key('chat_personality_close'),
                    tooltip: tr('Close'),
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close_rounded, size: 18, color: AppTheme.slate500),
                    onPressed: onClose,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Says, at the top of a chat, which family members can read it, on both sides.
class _FamilyReadersNotice extends StatelessWidget {
  const _FamilyReadersNotice({required this.readers, required this.name, required this.onTap});

  final ChatReaders readers;
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final List<String> lines = <String>[
      if (readers.mine.isNotEmpty)
        trArgs('From your family: {people} can read and write here.',
            <String, Object>{'people': readerList(readers.mine)}),
      if (readers.theirs.isNotEmpty)
        trArgs("From {name}'s family: {people} can read and write here.",
            <String, Object>{'name': name, 'people': readerList(readers.theirs)}),
    ];
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      decoration: BoxDecoration(
        color: AppTheme.gold.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.goldAccent.withValues(alpha: 0.5)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const Key('chat_wali_notice'),
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
            child: Row(
              children: <Widget>[
                const Icon(Icons.family_restroom_rounded, size: 20, color: AppTheme.goldDeep),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    lines.join('\n'),
                    style: AppTheme.ts(12.5, FontWeight.w700, color: AppTheme.goldDeep, height: 1.35),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppTheme.goldDeep),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Back to the newest message, with how many came while the member was reading
/// older ones.
class _JumpButton extends StatelessWidget {
  const _JumpButton({required this.shown, required this.fresh, required this.onTap});

  final bool shown;
  final int fresh;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Duration quick = calmMotion(context) ? Duration.zero : const Duration(milliseconds: 220);
    return IgnorePointer(
      ignoring: !shown,
      child: AnimatedScale(
        duration: quick,
        curve: Curves.easeOutBack,
        scale: shown ? 1 : 0,
        child: Semantics(
          button: true,
          label: tr('Go to the newest message'),
          child: GestureDetector(
            key: const Key('chat_jump'),
            onTap: onTap,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppTheme.slate200),
                    boxShadow: <BoxShadow>[
                      BoxShadow(color: AppTheme.night.withValues(alpha: 0.16), blurRadius: 12, offset: const Offset(0, 4)),
                    ],
                  ),
                  child: const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.night, size: 26),
                ),
                if (fresh > 0)
                  Positioned(
                    right: -4,
                    top: -6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(color: AppTheme.brand, borderRadius: BorderRadius.circular(99)),
                      child: Text('$fresh', style: AppTheme.ts(11, FontWeight.w800, color: Colors.white)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The head of a card about the wali, in place of the composer.
class _WaliCard extends StatelessWidget {
  const _WaliCard({super.key, required this.title, required this.text, required this.actions});

  final String title;
  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return _Appear(
      animate: true,
      from: const Offset(0, 0.4),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: <BoxShadow>[
            BoxShadow(color: AppTheme.night.withValues(alpha: 0.1), blurRadius: 22, offset: const Offset(0, -6)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: chatMineGradient),
                  child: const Icon(Icons.family_restroom_rounded, size: 21, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(title, style: AppTheme.serif(19, color: AppTheme.night, height: 1.2))),
              ],
            ),
            const SizedBox(height: 10),
            Text(text, style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate600, height: 1.45)),
            const SizedBox(height: 14),
            ...actions,
          ],
        ),
      ),
    );
  }
}

/// A new chat of a woman: it opens once her wali is in it. There is no way
/// around it, so there is one button.
class _WaliNeeded extends StatelessWidget {
  const _WaliNeeded({required this.invited, required this.onAdd});

  /// Already invited, and not in yet.
  final FamilyInvitation? invited;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final FamilyInvitation? waiting = invited;
    return _WaliCard(
      key: const Key('chat_wali_needed'),
      title: waiting == null ? tr('Add your wali to start') : tr('Waiting for your wali'),
      text: waiting == null
          ? tr('On Nikah, a woman talks with her wali present. Add your father, brother, uncle or guardian. Once he joins, both of you can write.')
          : trArgs('{name} has to install Nikah and enter the code you sent. The chat opens by itself then.',
              <String, Object>{'name': waiting.name}),
      actions: <Widget>[
        FilledButton.icon(
          key: const Key('chat_wali_add'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          onPressed: onAdd,
          icon: const Icon(Icons.person_add_alt_1_rounded, size: 19),
          label: Text(waiting == null ? tr('Add my wali') : tr('See the invitation')),
        ),
        const SizedBox(height: 6),
      ],
    );
  }
}

/// In place of the composer until the member has said how they want this chat:
/// with a wali, or without one. Choosing is needed; adding one is not.
class _WaliChoice extends StatelessWidget {
  const _WaliChoice({required this.onAdd, required this.onWithout});

  final VoidCallback onAdd;
  final VoidCallback onWithout;

  @override
  Widget build(BuildContext context) {
    return _WaliCard(
      key: const Key('chat_wali_choice'),
      title: tr('Do you want your wali in this chat?'),
      text: tr('Your father, brother or guardian can read and write here with you, and both of you always see it. Please choose one to start writing. You can change it at any time.'),
      actions: <Widget>[
        FilledButton.icon(
          key: const Key('chat_wali_add'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          onPressed: onAdd,
          icon: const Icon(Icons.person_add_alt_1_rounded, size: 19),
          label: Text(tr('Add my wali')),
        ),
        TextButton(
          key: const Key('chat_wali_without'),
          style: TextButton.styleFrom(minimumSize: const Size.fromHeight(46)),
          onPressed: onWithout,
          child: Text(tr('Continue without a wali')),
        ),
      ],
    );
  }
}
