/// Pieces of an expert's page, shared by what members see and by the page the
/// expert has of their own.
library;

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/qa.dart';
import '../theme/app_theme.dart';
import 'app_card.dart';
import 'frames.dart';
import 'skyline.dart';

/// A card with a title, one below the other down the page.
class ExpertSection extends StatelessWidget {
  const ExpertSection({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppCard(
        radius: 20,
        margin: const EdgeInsets.only(top: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(title, style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900)),
            const SizedBox(height: 10),
            child,
          ],
        ),
      );
}

/// Work or studies, the newest first: what, where, and when. A line down the
/// side joins one to the next.
class _Steps extends StatelessWidget {
  const _Steps({required this.icon, required this.rows});

  final IconData icon;
  final List<(String, String, String)> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        for (int i = 0; i < rows.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Column(
                  children: <Widget>[
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(color: AppTheme.brandSoft, shape: BoxShape.circle),
                      child: Icon(icon, size: 18, color: AppTheme.brand),
                    ),
                    if (i < rows.length - 1) Expanded(child: Container(width: 2, color: AppTheme.brandSoft)),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: i < rows.length - 1 ? 18 : 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(rows[i].$1, style: AppTheme.ts(14.5, FontWeight.w700, color: AppTheme.slate900, height: 1.35)),
                        const SizedBox(height: 2),
                        Text(rows[i].$2, style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.slate700, height: 1.4)),
                        if (rows[i].$3.isNotEmpty)
                          Text(rows[i].$3, style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500, height: 1.5)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Where they work or worked, the newest first.
class ExpertWorkSteps extends StatelessWidget {
  const ExpertWorkSteps(this.work, {super.key});

  final List<ExpertWork> work;

  @override
  Widget build(BuildContext context) => _Steps(
        icon: Icons.work_rounded,
        rows: <(String, String, String)>[for (final ExpertWork w in work) (w.role, w.place, _years(w))],
      );
}

/// What and where they studied, the highest first.
class ExpertStudySteps extends StatelessWidget {
  const ExpertStudySteps(this.studies, {super.key});

  final List<ExpertStudy> studies;

  @override
  Widget build(BuildContext context) => _Steps(
        icon: Icons.school_rounded,
        rows: <(String, String, String)>[
          for (final ExpertStudy s in studies)
            (s.course, s.place, s.year == null ? '' : trArgs('Completed in {year}', <String, Object>{'year': s.year!})),
        ],
      );
}

/// "2016 to now", or "2010 to 2016". Nothing when the years are not known.
String _years(ExpertWork w) {
  if (w.from == null) return '';
  return w.to == null
      ? trArgs('{from} to now', <String, Object>{'from': w.from!})
      : trArgs('{from} to {to}', <String, Object>{'from': w.from!, 'to': w.to!});
}

/// The dark cover, with the person's circle standing on its edge.
class ExpertCover extends StatelessWidget {
  const ExpertCover({super.key, required this.name});

  final String name;

  static const double _cover = 104;
  static const double _photo = 96;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _cover + _photo / 2,
      child: Stack(
        children: <Widget>[
          Container(
            height: _cover,
            clipBehavior: Clip.hardEdge,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[AppTheme.night, AppTheme.midnight],
              ),
            ),
            alignment: Alignment.bottomRight,
            child: SizedBox(
              width: (_cover - 6) / MosqueSkyline.aspect,
              child: ExcludeSemantics(child: MosqueSkyline(color: AppTheme.gold.withValues(alpha: 0.16))),
            ),
          ),
          Positioned(left: 16, bottom: 0, child: PersonCircle(name: name, size: _photo, ring: Colors.white, ringWidth: 4)),
        ],
      ),
    );
  }
}
