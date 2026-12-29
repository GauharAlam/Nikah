import 'dart:io';
import 'dart:ui' show PathMetric;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';

/// A member's photos. The first is the primary photo. Shared by onboarding and
/// profile editing.
class PhotoManager extends StatelessWidget {
  const PhotoManager({
    super.key,
    required this.photos,
    required this.rejected,
    required this.onRemove,
    required this.onReorder,
    this.progress,
    this.onAdd,
    this.slots = 6,
  });

  final List<String> photos;

  /// Photos a reviewer asked the member to replace.
  final List<String> rejected;
  final ValueChanged<String> onRemove;

  /// Called with the new order.
  final ValueChanged<List<String>> onReorder;

  /// Upload progress from 0 to 1, or null when nothing is uploading.
  final double? progress;

  /// Opens the photo picker from an empty slot; null while busy.
  final VoidCallback? onAdd;

  /// How many places the grid has: the main photo and the rest.
  final int slots;

  void _makePrimary(String photo) =>
      onReorder(<String>[photo, ...photos.where((String p) => p != photo)]);

  void _moveEarlier(int index) {
    final List<String> next = List<String>.from(photos);
    next.insert(index - 1, next.removeAt(index));
    onReorder(next);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (progress != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: LinearProgressIndicator(
              key: const Key('photo_progress'),
              value: progress,
              color: AppTheme.brand,
            ),
          ),
        if (photos.any(rejected.contains))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              tr('Our team asked you to replace the photos marked in red.'),
              style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.danger),
            ),
          ),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            // The main photo fills two rows and two columns; the rest sit
            // beside it and in a row below, as in a 3 by 3 grid.
            const double gap = 10;
            final double small = (box.maxWidth - 2 * gap) / 3;
            final double tall = small * 1.25;
            Widget slot(int i, double width, double height) => SizedBox(
                  width: width,
                  height: height,
                  child: i < photos.length
                      ? _PhotoTile(
                          key: Key('photo_tile_$i'),
                          stored: photos[i],
                          primary: i == 0,
                          rejected: rejected.contains(photos[i]),
                          onRemove: () => onRemove(photos[i]),
                          onMakePrimary: i == 0 ? null : () => _makePrimary(photos[i]),
                          onMoveEarlier: i == 0 ? null : () => _moveEarlier(i),
                        )
                      : _AddSlot(
                          key: i == photos.length ? const Key('add_more_photos') : null,
                          main: i == 0,
                          onTap: onAdd,
                        ),
                );
            return Column(
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    slot(0, small * 2 + gap, tall * 2 + gap),
                    const SizedBox(width: gap),
                    Column(
                      children: <Widget>[
                        slot(1, small, tall),
                        const SizedBox(height: gap),
                        slot(2, small, tall),
                      ],
                    ),
                  ],
                ),
                if (slots > 3) ...<Widget>[
                  const SizedBox(height: gap),
                  Row(
                    children: <Widget>[
                      for (int i = 3; i < slots && i < 6; i++) ...<Widget>[
                        if (i > 3) const SizedBox(width: gap),
                        slot(i, small, tall),
                      ],
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// An empty place in the grid. A tap opens the photo picker.
class _AddSlot extends StatelessWidget {
  const _AddSlot({super.key, required this.main, required this.onTap});

  final bool main;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: main ? tr('Add your main photo') : tr('Add photo'),
      excludeSemantics: true,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: CustomPaint(
            painter: _DashedBorder(color: main ? AppTheme.goldAccent : AppTheme.slate300),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    main ? Icons.add_a_photo_outlined : Icons.add_rounded,
                    size: main ? 30 : 24,
                    color: main ? AppTheme.goldDeep : AppTheme.slate500,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    main ? tr('Main photo') : tr('Add photo'),
                    style: AppTheme.ts(main ? 13.5 : 12, FontWeight.w600,
                        color: main ? AppTheme.goldDeep : AppTheme.slate500),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A rounded dashed outline, like a place waiting to be filled.
class _DashedBorder extends CustomPainter {
  _DashedBorder({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final Path outline = Path()
      ..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(0.8), const Radius.circular(18)));
    for (final PathMetric metric in outline.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 9) {
        canvas.drawPath(metric.extractPath(d, d + 5), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    super.key,
    required this.stored,
    required this.primary,
    required this.rejected,
    required this.onRemove,
    this.onMakePrimary,
    this.onMoveEarlier,
  });

  final String stored;
  final bool primary;
  final bool rejected;
  final VoidCallback onRemove;
  final VoidCallback? onMakePrimary;
  final VoidCallback? onMoveEarlier;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: rejected ? Border.all(color: AppTheme.danger, width: 3) : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(rejected ? 15 : 18),
            child: FutureBuilder<String>(
              future: context.read<AppStore>().photoSource(stored),
              builder: (_, AsyncSnapshot<String> snap) {
                final String? src = snap.data;
                if (src == null) return const ColoredBox(color: AppTheme.slate200);
                if (src.startsWith('http')) return Image.network(src, fit: BoxFit.cover);
                if (kIsWeb) return const ColoredBox(color: AppTheme.slate200);
                return Image.file(File(src), fit: BoxFit.cover);
              },
            ),
          ),
        ),
        Positioned(
          top: 2,
          right: 2,
          child: IconButton.filledTonal(
            tooltip: tr('Remove photo'),
            iconSize: 16,
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded),
          ),
        ),
        if (primary)
          Positioned(
            left: 8,
            top: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: <BoxShadow>[BoxShadow(color: AppTheme.ink.withValues(alpha: 0.13), blurRadius: 6)],
              ),
              child: Text(
                tr('Main photo'),
                style: AppTheme.ts(11.5, FontWeight.w700, color: AppTheme.slate900),
              ),
            ),
          )
        else ...<Widget>[
          Positioned(
            left: 2,
            bottom: 2,
            child: IconButton.filledTonal(
              tooltip: tr('Make primary'),
              iconSize: 16,
              onPressed: onMakePrimary,
              icon: const Icon(Icons.star_outline_rounded),
            ),
          ),
          Positioned(
            right: 2,
            bottom: 2,
            child: IconButton.filledTonal(
              tooltip: tr('Move earlier'),
              iconSize: 16,
              onPressed: onMoveEarlier,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
          ),
        ],
      ],
    );
  }
}
