/// A message a family member wrote in a chat, and the line about their access.
library;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A family member's message: on the side of the family it belongs to, in its
/// own colour, always with their name and relationship on top, so nobody can
/// mistake it for the member's own words.
class WaliBubble extends StatelessWidget {
  const WaliBubble({
    super.key,
    required this.id,
    required this.text,
    required this.time,
    required this.label,
    required this.onRight,
  });

  final String id;
  final String text;
  final String time;

  /// "Abu · your father".
  final String label;

  /// Shown on the reader's own side.
  final bool onRight;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: onRight ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        key: Key('chat_wali_$id'),
        margin: const EdgeInsets.fromLTRB(14, 6, 14, 6),
        padding: const EdgeInsets.fromLTRB(14, 9, 14, 7),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        decoration: BoxDecoration(
          color: AppTheme.gold.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.goldAccent.withValues(alpha: 0.55)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(Icons.family_restroom_rounded, size: 14, color: AppTheme.goldDeep),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.ts(11.5, FontWeight.w800, color: AppTheme.goldDeep),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(text, style: AppTheme.ts(14.5, FontWeight.w500, color: AppTheme.slate900, height: 1.4)),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: Text(time, style: AppTheme.ts(10.5, FontWeight.w600, color: AppTheme.goldDeep.withValues(alpha: 0.7))),
            ),
          ],
        ),
      ),
    );
  }
}

/// A centred line in a chat, such as a family member's access starting.
class ChatNoteLine extends StatelessWidget {
  const ChatNoteLine({super.key, required this.id, required this.text, required this.time});

  final String id;
  final String text;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: Key('chat_note_$id'),
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.slate200),
        ),
        child: Row(
          children: <Widget>[
            const Icon(Icons.shield_outlined, size: 15, color: AppTheme.slate500),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text, style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.slate600, height: 1.35)),
            ),
            const SizedBox(width: 8),
            Text(time, style: AppTheme.ts(10, FontWeight.w500, color: AppTheme.slate400)),
          ],
        ),
      ),
    );
  }
}
