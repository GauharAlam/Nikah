import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';

/// The gold mark a Premium member carries on their profile.
class PremiumBadge extends StatelessWidget {
  const PremiumBadge({super.key, this.compact = false});

  /// Just the crown, for tight spots such as next to a name.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final Widget crown = Icon(
      Icons.workspace_premium_rounded,
      size: compact ? 14 : 13,
      color: AppTheme.goldInk,
      semanticLabel: compact ? tr('Premium member') : null,
    );
    return Container(
      padding: compact ? const EdgeInsets.all(4) : const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.gold,
        borderRadius: BorderRadius.circular(999),
      ),
      child: compact
          ? crown
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                crown,
                const SizedBox(width: 4),
                Text(tr('Premium'), style: AppTheme.ts(11, FontWeight.w700, color: AppTheme.goldInk)),
              ],
            ),
    );
  }
}
