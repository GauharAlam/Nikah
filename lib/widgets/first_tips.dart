import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import 'app_snacks.dart';

/// One tip: what to light up, and what it does. Both texts are already translated.
class Tip {
  const Tip({required this.target, required this.title, required this.text});

  final GlobalKey target;
  final String title;
  final String text;
}

/// Shows [tips] the first time a new member sees this page with something on it.
///
/// Tips start when a profile goes live (`AppStore.startTips`), so members from
/// before never get them unasked. A page waits until it is the one on screen,
/// nothing is over it, and its first target is drawn.
class TipHost extends StatefulWidget {
  const TipHost({super.key, required this.page, required this.ready, required this.tips, required this.child, this.scroll = false});

  final AppTips page;

  /// There is something to point at, such as the first proposal.
  final bool ready;
  final List<Tip> tips;

  /// The page is a plain list, so a target below the fold may be scrolled to.
  final bool scroll;
  final Widget child;

  /// How long a page settles before a tip, and between two looks.
  static const Duration settle = Duration(milliseconds: 600);

  @override
  State<TipHost> createState() => _TipHostState();
}

class _TipHostState extends State<TipHost> {
  Timer? _timer;
  bool _showing = false;

  /// Off for a tab that is not open, and for a page with another on top.
  bool _onScreen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _onScreen = TickerMode.valuesOf(context).enabled;
    _plan();
  }

  @override
  void didUpdateWidget(TipHost old) {
    super.didUpdateWidget(old);
    _plan();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  bool get _due => _onScreen && widget.ready && !_showing && context.read<AppStore>().tipWaiting(widget.page);

  void _plan() {
    if (!_due) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer(TipHost.settle, () {
        _timer = null;
        unawaited(_look());
      });
    }
  }

  /// Nothing is open over the page: no dialog, sheet or menu, here or over the tabs.
  bool get _clear {
    final NavigatorState root = Navigator.of(context, rootNavigator: true);
    final NavigatorState own = Navigator.of(context);
    return (ModalRoute.of(context)?.isCurrent ?? true) &&
        (identical(root, own) || (ModalRoute.of(own.context)?.isCurrent ?? true));
  }

  Future<void> _look() async {
    if (!mounted || !_due) return;
    final BuildContext? first = widget.tips.first.target.currentContext;
    if (!_clear || first == null) return _plan();
    _showing = true;
    if (widget.scroll) {
      await Scrollable.ensureVisible(first, alignment: 0.5, duration: const Duration(milliseconds: 250));
      if (!mounted) return;
    }
    final AppStore store = context.read<AppStore>()..tipSeen(widget.page);
    final bool? skipped = await showGeneralDialog<bool>(
      context: context,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (_, Animation<double> a, _, Widget child) => FadeTransition(opacity: a, child: child),
      pageBuilder: (_, _, _) => _TipLayer(tips: widget.tips),
    );
    _showing = false;
    if (skipped != true) return;
    store.skipTips();
    if (mounted) showAppSnack(context, tr('You can see the tips again from Me, under Help.'));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The dark layer with a lit hole, and the words beside it.
class _TipLayer extends StatefulWidget {
  const _TipLayer({required this.tips});

  final List<Tip> tips;

  @override
  State<_TipLayer> createState() => _TipLayerState();
}

class _TipLayerState extends State<_TipLayer> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  int _at = 0;
  Rect? _hole;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _glow());
  }

  /// The screen or the text size changed: the page under us moves in this same
  /// frame, so the target is measured again after it.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _glow() {
    if (mounted && !MediaQuery.disableAnimationsOf(context)) unawaited(_pulse.repeat(reverse: true, count: 6).orCancel.catchError((_) {}));
  }

  /// Where the target is now. Its last place, if it has gone meanwhile.
  Rect? _find() {
    final RenderObject? box = widget.tips[_at].target.currentContext?.findRenderObject();
    if (box is RenderBox && box.attached && box.hasSize) _hole = (box.localToGlobal(Offset.zero) & box.size).inflate(7);
    return _hole;
  }

  void _next() {
    if (_at + 1 >= widget.tips.length) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() => _at++);
    _glow();
  }

  @override
  Widget build(BuildContext context) {
    final Rect? hole = _find();
    final Size size = MediaQuery.sizeOf(context);
    final EdgeInsets safe = MediaQuery.paddingOf(context);
    if (hole == null) return const SizedBox.shrink();
    // The words go where there is more room.
    final double above = hole.top - safe.top - 12;
    final double below = size.height - hole.bottom - safe.bottom - 12;
    final bool under = below >= above;
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: GestureDetector(
              key: const Key('tip_layer'),
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: _next,
              child: CustomPaint(painter: _HolePainter(hole, _pulse)),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            top: under ? hole.bottom + 6 : null,
            bottom: under ? null : size.height - hole.top + 6,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: math.max(120, under ? below : above)),
              child: _bubble(context, hole, under),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubble(BuildContext context, Rect hole, bool under) {
    final Tip tip = widget.tips[_at];
    final int total = widget.tips.length;
    final bool last = _at + 1 == total;
    // The little arrow stands under the middle of the target, inside the round corners.
    final Widget arrow = LayoutBuilder(
      builder: (_, BoxConstraints box) => Padding(
        padding: EdgeInsets.only(left: (hole.center.dx - 20 - 9).clamp(18, math.max(18, box.maxWidth - 36)).toDouble()),
        child: Align(alignment: Alignment.centerLeft, heightFactor: 1, child: CustomPaint(size: const Size(18, 9), painter: _ArrowPainter(up: under))),
      ),
    );
    final Widget card = Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
      padding: const EdgeInsets.fromLTRB(18, 16, 12, 10),
      child: SingleChildScrollView(
        child: Semantics(
          liveRegion: true,
          child: Column(
            key: ValueKey<int>(_at),
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(tip.title, style: AppTheme.serif(21, color: AppTheme.night, height: 1.2)),
              const SizedBox(height: 5),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(tip.text, style: AppTheme.ts(14.5, FontWeight.w500, color: AppTheme.slate700, height: 1.45)),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  if (total > 1)
                    Semantics(
                      label: trArgs('{n} of {total}', <String, Object>{'n': _at + 1, 'total': total}),
                      child: Row(
                        children: <Widget>[
                          for (int i = 0; i < total; i++)
                            Container(
                              margin: const EdgeInsets.only(right: 5),
                              width: i == _at ? 18 : 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: i == _at ? AppTheme.brand : AppTheme.slate300,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      children: <Widget>[
                        TextButton(
                          key: const Key('tip_skip'),
                          style: TextButton.styleFrom(foregroundColor: AppTheme.slate600),
                          onPressed: () => Navigator.of(context).pop(true),
                          child: Text(tr('Skip')),
                        ),
                        FilledButton(
                          key: const Key('tip_next'),
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 20)),
                          onPressed: _next,
                          child: Text(last ? tr('Got it') : tr('Next')),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: under ? <Widget>[arrow, Flexible(child: card)] : <Widget>[Flexible(child: card), arrow],
    );
  }
}

class _HolePainter extends CustomPainter {
  _HolePainter(this.hole, this.pulse) : super(repaint: pulse);

  final Rect hole;
  final Animation<double> pulse;

  @override
  void paint(Canvas canvas, Size size) {
    RRect shape(double grow) {
      final Rect r = hole.inflate(grow);
      return RRect.fromRectAndRadius(r, Radius.circular(math.min(r.shortestSide / 2, 30)));
    }

    canvas.drawPath(
      Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), Path()..addRRect(shape(0))),
      Paint()..color = AppTheme.night.withValues(alpha: 0.80),
    );
    canvas.drawRRect(
      shape(0),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = AppTheme.moonlight,
    );
    canvas.drawRRect(
      shape(3 + 6 * pulse.value),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppTheme.moonlight.withValues(alpha: 0.5 * (1 - pulse.value)),
    );
  }

  @override
  bool shouldRepaint(_HolePainter old) => old.hole != hole;
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter({required this.up});

  final bool up;

  @override
  void paint(Canvas canvas, Size size) {
    final double tip = up ? 0 : size.height;
    final double base = up ? size.height : 0;
    canvas.drawPath(
      Path()
        ..moveTo(size.width / 2, tip)
        ..lineTo(size.width, base)
        ..lineTo(0, base)
        ..close(),
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.up != up;
}
