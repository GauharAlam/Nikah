import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The title over a [MenuGroup].
class MenuTitle extends StatelessWidget {
  const MenuTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(text, style: AppTheme.serif(19, color: AppTheme.night)),
    );
  }
}

/// Rows in one white panel, divided by hairlines.
class MenuGroup extends StatelessWidget {
  const MenuGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.slate200),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          for (int i = 0; i < children.length; i++) ...<Widget>[
            if (i > 0) const Divider(height: 1, indent: 58, color: AppTheme.slate200),
            children[i],
          ],
        ],
      ),
    );
  }
}

class MenuRow extends StatelessWidget {
  const MenuRow({super.key, required this.icon, required this.title, required this.subtitle, required this.onTap, this.badge = 0, this.lines = 1});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  /// Something new inside, as a small number.
  final int badge;

  /// How many lines the subtitle may take.
  final int lines;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: <Widget>[
            _RowIcon(icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: AppTheme.ts(14, FontWeight.w700, color: AppTheme.slate900)),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: lines,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500),
                  ),
                ],
              ),
            ),
            if (badge > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: AppTheme.brand, borderRadius: BorderRadius.circular(99)),
                child: Text('$badge', style: AppTheme.ts(11, FontWeight.w800, color: Colors.white)),
              ),
            const Icon(Icons.chevron_right_rounded, color: AppTheme.slate400),
          ],
        ),
      ),
    );
  }
}

class _RowIcon extends StatelessWidget {
  const _RowIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(color: AppTheme.brandSoft, borderRadius: BorderRadius.circular(10)),
      child: Icon(icon, size: 18, color: AppTheme.brand),
    );
  }
}

/// A row that is switched on or off here, without opening a page. A tap
/// anywhere on it works.
class MenuSwitchRow extends StatelessWidget {
  const MenuSwitchRow({super.key, required this.icon, required this.title, required this.subtitle, required this.value, required this.onChanged});

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
          child: Row(
            children: <Widget>[
              _RowIcon(icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: AppTheme.ts(14, FontWeight.w700, color: AppTheme.slate900)),
                    const SizedBox(height: 1),
                    Text(subtitle, style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}
