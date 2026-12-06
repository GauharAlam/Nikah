import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';

/// A short chime for a finished upload. It plays on the notification stream,
/// so a phone on silent stays silent. It never plays in tests.
class UploadChime {
  UploadChime._();

  static AudioPlayer? _player;

  static bool get _enabled =>
      !kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST');

  static Future<void> play() async {
    unawaited(HapticFeedback.lightImpact());
    if (!_enabled) return;
    try {
      final AudioPlayer player = _player ??= AudioPlayer()
        ..setAudioContext(AudioContext(
          android: const AudioContextAndroid(
            usageType: AndroidUsageType.notificationEvent,
            contentType: AndroidContentType.sonification,
            audioFocus: AndroidAudioFocus.none,
          ),
        ));
      await player.play(AssetSource('sounds/uploaded.wav'), volume: 0.8);
    } on Object {
      // A sound is a nicety: an upload never fails because of it.
    }
  }
}

/// Progress of an upload, from 0 to 1, as reported by the task.
typedef UploadReport = void Function(double progress);

/// Runs [task] with a card showing how far the upload is: a line that fills,
/// one segment per file when there are several. When it is done the line turns
/// green, the chime plays and the card closes by itself. If [task] fails the
/// card closes and the error is rethrown for the caller to explain.
Future<T> runUpload<T>(
  BuildContext context, {
  required String title,
  required int files,
  required Future<T> Function(UploadReport report) task,
}) async {
  // Not disposed here: the card still reads them while it slides away, and
  // they hold nothing that outlives it.
  final ValueNotifier<double> progress = ValueNotifier<double>(0);
  final ValueNotifier<bool> done = ValueNotifier<bool>(false);
  final NavigatorState nav = Navigator.of(context, rootNavigator: true);
  final Completer<void> closed = Completer<void>();
  bool open = true;
  unawaited(showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    builder: (_) => PopScope(
      canPop: false,
      child: _UploadCard(
        title: title,
        files: files,
        progress: progress,
        done: done,
        onFinished: () {
          if (open) {
            open = false;
            nav.pop();
          }
        },
      ),
    ),
  ).whenComplete(() {
    open = false;
    if (!closed.isCompleted) closed.complete();
  }));
  try {
    final T result = await task((double p) => progress.value = p.clamp(0.0, 1.0));
    progress.value = 1;
    done.value = true;
    unawaited(UploadChime.play());
    await closed.future;
    return result;
  } on Object {
    if (open) {
      open = false;
      nav.pop();
    }
    rethrow;
  }
}

class _UploadCard extends StatefulWidget {
  const _UploadCard({
    required this.title,
    required this.files,
    required this.progress,
    required this.done,
    required this.onFinished,
  });

  final String title;
  final int files;
  final ValueNotifier<double> progress;
  final ValueNotifier<bool> done;
  final VoidCallback onFinished;

  @override
  State<_UploadCard> createState() => _UploadCardState();
}

class _UploadCardState extends State<_UploadCard> with SingleTickerProviderStateMixin {
  /// Runs once the upload is done: the check pops in, then the card closes.
  late final AnimationController _finish =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
        ..addStatusListener((AnimationStatus s) {
          if (s == AnimationStatus.completed) widget.onFinished();
        });
  late final Listenable _changes = Listenable.merge(<Listenable>[widget.progress, widget.done, _finish]);

  @override
  void initState() {
    super.initState();
    widget.done.addListener(_onDone);
    if (widget.done.value) _onDone();
  }

  void _onDone() {
    if (widget.done.value && !_finish.isAnimating && !_finish.isCompleted) _finish.forward();
  }

  @override
  void dispose() {
    widget.done.removeListener(_onDone);
    _finish.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        key: const Key('upload_progress'),
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(26),
          boxShadow: <BoxShadow>[
            BoxShadow(color: AppTheme.night.withValues(alpha: 0.18), blurRadius: 30, offset: const Offset(0, 10)),
          ],
        ),
        child: AnimatedBuilder(
          animation: _changes,
          builder: (BuildContext context, _) {
            final double p = widget.progress.value;
            final bool done = widget.done.value;
            final int current = (p * widget.files).floor().clamp(0, widget.files - 1) + 1;
            final double pop = Curves.elasticOut.transform((_finish.value / 0.5).clamp(0.0, 1.0));
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: done ? AppTheme.successBg : AppTheme.brandSoft,
                      ),
                      child: done
                          ? Transform.scale(
                              scale: pop,
                              child: const Icon(Icons.check_rounded, color: AppTheme.success, size: 28),
                            )
                          : const Icon(Icons.cloud_upload_outlined, color: AppTheme.brand, size: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            done ? tr('Uploaded') : widget.title,
                            key: const Key('upload_title'),
                            style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            done
                                ? tr('Saved safely.')
                                : widget.files > 1
                                    ? trArgs('{current} of {total}', <String, Object>{'current': current, 'total': widget.files})
                                    : tr('Please keep the app open.'),
                            style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate500),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${(p * 100).round()}%',
                      key: const Key('upload_percent'),
                      style: AppTheme.ts(15, FontWeight.w800, color: done ? AppTheme.success : AppTheme.brand),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _ProgressLine(progress: p, segments: widget.files, done: done),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// A rounded line that fills from the left. With several files it is split
/// into one segment per file, so the member sees each one finish in turn.
class _ProgressLine extends StatelessWidget {
  const _ProgressLine({required this.progress, required this.segments, required this.done});

  final double progress;
  final int segments;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final int n = segments.clamp(1, 12);
    return Row(
      children: <Widget>[
        for (int i = 0; i < n; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: SizedBox(
                height: 9,
                child: Stack(
                  children: <Widget>[
                    const Positioned.fill(child: ColoredBox(color: AppTheme.slate100)),
                    // This segment's share of the whole, eased so it glides.
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: (progress * n - i).clamp(0.0, 1.0)),
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut,
                      builder: (BuildContext context, double fill, _) => Positioned.fill(
                        child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: fill,
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: done
                                  ? const <Color>[AppTheme.success, Color(0xFF7FCB4E)]
                                  : const <Color>[AppTheme.midnight, AppTheme.goldAccent],
                            ),
                          ),
                        ),
                      ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
