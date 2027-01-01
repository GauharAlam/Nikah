import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A few short facts about a member, each with its icon, such as
/// work · place. Empty facts are left out. On one line by default, each fact
/// shortened as needed; with [wrap], they flow onto more lines instead.
class IconFacts extends StatelessWidget {
  const IconFacts(
    this.facts, {
    super.key,
    this.style,
    this.color = AppTheme.slate500,
    this.iconColor,
    this.iconSize = 14,
    this.wrap = false,
  });

  final List<(IconData, String)> facts;
  final TextStyle? style;
  final Color color;

  /// Defaults to [color].
  final Color? iconColor;
  final double iconSize;
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    final List<(IconData, String)> shown = facts.where(((IconData, String) f) => f.$2.trim().isNotEmpty).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    final TextStyle text = style ?? AppTheme.ts(12, FontWeight.w500, color: color);
    // Never wider than the space it gets: a long fact is shortened with "…".
    Widget fact((IconData, String) f) => Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(f.$1, size: iconSize, color: iconColor ?? color),
            const SizedBox(width: 4),
            Flexible(child: Text(f.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: text)),
          ],
        );

    if (wrap) {
      return Wrap(
        spacing: 12,
        runSpacing: 4,
        children: <Widget>[for (final (IconData, String) f in shown) fact(f)],
      );
    }
    return Row(
      children: <Widget>[
        for (int i = 0; i < shown.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 10),
          Flexible(child: fact(shown[i])),
        ],
      ],
    );
  }
}
