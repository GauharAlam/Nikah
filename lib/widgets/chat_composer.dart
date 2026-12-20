/// The box to write in, shared by every chat in the app.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';

/// True when the member asked the phone for less motion.
bool calmMotion(BuildContext context) => MediaQuery.maybeOf(context)?.disableAnimations ?? false;

/// The two greens every "mine" surface in a chat is painted with.
const LinearGradient chatMineGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: <Color>[AppTheme.brand, AppTheme.midnight],
);

/// A rounded field that lights up on focus, and a green send button that grows
/// in once there is something to send. The paper plane flies off on each send.
///
/// [check] says why the words cannot be sent, as an English key for `tr()`. The
/// reason slides in above the field while they type, and sending waits.
class ChatComposer extends StatefulWidget {
  const ChatComposer({
    super.key,
    required this.controller,
    required this.onSend,
    this.focusNode,
    this.check,
    this.hint,
    this.busy = false,
    this.maxLength = 2000,
    this.inputKey = const Key('chat_input'),
    this.sendKey = const Key('chat_send'),
  });

  final TextEditingController controller;
  final VoidCallback onSend;
  final FocusNode? focusNode;
  final String? Function(String text)? check;
  final String? hint;

  /// A message is on its way and the next one waits.
  final bool busy;
  final int maxLength;
  final Key inputKey;
  final Key sendKey;

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> with TickerProviderStateMixin {
  late final FocusNode _focus = widget.focusNode ?? FocusNode();
  late final AnimationController _fly =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  late final AnimationController _shake =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 380));

  @override
  void initState() {
    super.initState();
    _focus.addListener(_changed);
    widget.controller.addListener(_changed);
  }

  @override
  void dispose() {
    _focus.removeListener(_changed);
    widget.controller.removeListener(_changed);
    if (widget.focusNode == null) _focus.dispose();
    _fly.dispose();
    _shake.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  String get _text => widget.controller.text.trim();

  void _tap() {
    if (_text.isEmpty || widget.busy) return;
    if (widget.check?.call(_text) != null) {
      HapticFeedback.mediumImpact();
      if (!calmMotion(context)) _shake.forward(from: 0);
      return;
    }
    HapticFeedback.lightImpact();
    if (!calmMotion(context)) _fly.forward(from: 0);
    widget.onSend();
  }

  @override
  Widget build(BuildContext context) {
    final Duration quick = calmMotion(context) ? Duration.zero : const Duration(milliseconds: 220);
    final bool focused = _focus.hasFocus;
    final String? problem = _text.isEmpty ? null : widget.check?.call(_text);
    final bool ready = _text.isNotEmpty && !widget.busy;
    final bool blocked = problem != null;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: <BoxShadow>[
          BoxShadow(color: AppTheme.night.withValues(alpha: 0.07), blurRadius: 18, offset: const Offset(0, -4)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AnimatedSize(
            duration: quick,
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomCenter,
            child: blocked ? _Blocked(problem) : const SizedBox(width: double.infinity),
          ),
          AnimatedBuilder(
            animation: _shake,
            builder: (_, Widget? child) => Transform.translate(
              offset: Offset(math.sin(_shake.value * math.pi * 5) * 7 * (1 - _shake.value), 0),
              child: child,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(
                  child: AnimatedContainer(
                    duration: quick,
                    curve: Curves.easeOut,
                    decoration: BoxDecoration(
                      color: focused ? Colors.white : AppTheme.slate100,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: blocked
                            ? AppTheme.danger
                            : focused
                                ? AppTheme.goldAccent
                                : AppTheme.slate200,
                        width: focused || blocked ? 1.6 : 1,
                      ),
                      boxShadow: focused
                          ? <BoxShadow>[
                              BoxShadow(
                                color: (blocked ? AppTheme.danger : AppTheme.goldAccent).withValues(alpha: 0.16),
                                blurRadius: 12,
                              ),
                            ]
                          : const <BoxShadow>[],
                    ),
                    child: TextField(
                      key: widget.inputKey,
                      controller: widget.controller,
                      focusNode: _focus,
                      minLines: 1,
                      maxLines: 5,
                      maxLength: widget.maxLength,
                      textCapitalization: TextCapitalization.sentences,
                      style: AppTheme.ts(14.5, FontWeight.w500, color: AppTheme.slate900, height: 1.35),
                      decoration: InputDecoration(
                        hintText: widget.hint ?? tr('Message'),
                        hintStyle: AppTheme.ts(14, FontWeight.w500, color: AppTheme.slate500),
                        counterText: '',
                        filled: false,
                        isDense: true,
                        contentPadding: const EdgeInsets.fromLTRB(18, 13, 18, 13),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                _SendButton(buttonKey: widget.sendKey, ready: ready && !blocked, enabled: ready, fly: _fly, quick: quick, onTap: _tap),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Why the words cannot go, above the field.
class _Blocked extends StatelessWidget {
  const _Blocked(this.problem);

  final String problem;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('chat_blocked'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: AppTheme.dangerBg, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: <Widget>[
          const Icon(Icons.block_rounded, size: 18, color: AppTheme.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(tr(problem), style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate800, height: 1.35)),
          ),
        ],
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({
    required this.buttonKey,
    required this.ready,
    required this.enabled,
    required this.fly,
    required this.quick,
    required this.onTap,
  });

  final Key buttonKey;

  /// Painted green: a tap sends.
  final bool ready;

  /// There are words. A tap may still only shake, when they cannot go.
  final bool enabled;
  final Animation<double> fly;
  final Duration quick;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: ready,
      label: tr('Send'),
      child: GestureDetector(
        key: buttonKey,
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: AnimatedScale(
          duration: quick,
          curve: Curves.easeOutBack,
          scale: ready ? 1 : 0.88,
          child: AnimatedContainer(
            duration: quick,
            width: 48,
            height: 48,
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: ready ? chatMineGradient : null,
              color: ready ? null : AppTheme.slate200,
              boxShadow: ready
                  ? <BoxShadow>[
                      BoxShadow(color: AppTheme.midnight.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 5)),
                    ]
                  : const <BoxShadow>[],
            ),
            child: AnimatedBuilder(
              animation: fly,
              builder: (_, Widget? child) {
                // Out through the top right, then back in from below.
                final double t = fly.value;
                final double out = Curves.easeIn.transform((t * 2).clamp(0, 1));
                final double back = Curves.easeOutBack.transform(((t - 0.5) * 2).clamp(0, 1));
                final double at = t < 0.5 ? out : back - 1;
                return Transform.translate(offset: Offset(40 * at, -40 * at), child: child);
              },
              child: AnimatedRotation(
                duration: quick,
                turns: ready ? -0.08 : 0,
                child: Icon(Icons.send_rounded, size: 21, color: ready ? Colors.white : AppTheme.slate500),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
