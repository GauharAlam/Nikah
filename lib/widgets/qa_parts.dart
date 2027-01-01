/// Pieces shared by the Community tab, a question's page and an expert's page.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../models/qa.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import 'app_card.dart';
import 'app_snacks.dart';
import 'frames.dart';

/// The school, or the field of a legal expert or relationship advisor.
String madhabName(String key) => switch (ExpertKind.of(key)) {
      ExpertKind.legal => tr('Legal'),
      ExpertKind.advisor => tr('Relationships'),
      ExpertKind.scholar => tr(qaMadhabLabels[key] ?? key),
    };
String categoryName(String key) => tr(qaCategoryLabels[key] ?? key);
String qaFailure(Object e) => e is BackendException ? tr(e.message) : tr('Something went wrong. Please try again.');

/// "Hanafi scholar", "Lawyer" or "Relationship advisor".
String expertRole(String madhab) => switch (ExpertKind.of(madhab)) {
      ExpertKind.legal => tr('Lawyer'),
      ExpertKind.advisor => tr('Relationship advisor'),
      ExpertKind.scholar => trArgs('{madhab} scholar', <String, Object>{'madhab': madhabName(madhab)}),
    };

IconData expertKindIcon(ExpertKind kind) => switch (kind) {
      ExpertKind.scholar => Icons.menu_book_rounded,
      ExpertKind.legal => Icons.balance_rounded,
      ExpertKind.advisor => Icons.diversity_1_rounded,
    };

IconData categoryIcon(String key) => switch (key) {
      'before_nikah' => Icons.handshake_outlined,
      'nikah' => Icons.mosque_outlined,
      'married_life' => Icons.favorite_border_rounded,
      'family' => Icons.family_restroom_rounded,
      'divorce' => Icons.balance_rounded,
      'basics' => Icons.auto_stories_outlined,
      'marriage_law' => Icons.assignment_outlined,
      'nikahnama' => Icons.description_outlined,
      'maintenance' => Icons.volunteer_activism_outlined,
      'choosing' => Icons.person_search_outlined,
      'talking' => Icons.forum_outlined,
      'new_marriage' => Icons.home_outlined,
      'conflict' => Icons.healing_outlined,
      _ => Icons.gavel_rounded,
    };

/// "3h ago", "2d ago", or the date for anything older than a week.
String qaAgo(DateTime? at) {
  if (at == null) return '';
  final Duration d = DateTime.now().difference(at);
  if (d.inMinutes < 1) return tr('Just now');
  if (d.inHours < 1) return trArgs('{n}m ago', <String, Object>{'n': d.inMinutes});
  if (d.inDays < 1) return trArgs('{n}h ago', <String, Object>{'n': d.inHours});
  if (d.inDays < 7) return trArgs('{n}d ago', <String, Object>{'n': d.inDays});
  const List<String> months = <String>['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${at.day} ${tr(months[at.month - 1])}';
}

/// Asks why an answer is wrong and sends the report. Shared by the card menu
/// and the question page.
Future<void> reportQa(BuildContext context, String id) async {
  const List<String> reasons = <String>[
    'The reference looks wrong',
    'The answer does not fit the question',
    'Something here is not appropriate',
  ];
  final String? reason = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (BuildContext context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(tr('What is wrong with this answer?'),
                style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900)),
          ),
          for (final String r in reasons)
            ListTile(
              key: Key('qa_report_${reasons.indexOf(r)}'),
              title: Text(tr(r)),
              onTap: () => Navigator.of(context).pop(r),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (reason == null || !context.mounted) return;
  try {
    await context.read<AppStore>().qaReport(id, reason);
    if (context.mounted) showSuccessSnack(context, tr('Thank you. Our team will look at it.'));
  } on Object catch (e) {
    if (context.mounted) showAppSnack(context, qaFailure(e));
  }
}

/// The answers this member saved, kept on this phone.
class SavedAnswers {
  SavedAnswers(this._store);

  static const String _key = 'bk_qa_saved';
  final AppStore _store;

  List<String> get ids => _store.prefs.getStringList(_key) ?? const <String>[];
  bool contains(String id) => ids.contains(id);

  /// Saves or removes [id]. True when it is now saved.
  bool toggle(String id) {
    final List<String> next = List<String>.of(ids);
    final bool on = !next.remove(id);
    if (on) next.add(id);
    unawaited(_store.prefs.setStringList(_key, next));
    return on;
  }
}

class QaPill extends StatelessWidget {
  const QaPill(this.text, {super.key, this.icon});
  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: AppTheme.brandSoft, borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[Icon(icon, size: 13, color: AppTheme.goldDeep), const SizedBox(width: 5)],
          Flexible(child: Text(text, style: AppTheme.ts(11.5, FontWeight.w700, color: AppTheme.goldDeep))),
        ],
      ),
    );
  }
}

/// One answered question: the question, the start of the answer, and who gave
/// it. Nothing else, so the page reads as questions and answers.
class QaPostCard extends StatelessWidget {
  const QaPostCard({
    super.key,
    required this.item,
    required this.saved,
    required this.onTap,
    required this.onHelpful,
    required this.onSave,
  });

  final QaItem item;
  final bool saved;
  final VoidCallback onTap;
  final VoidCallback onHelpful;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final QaAnswer? a = item.answer;
    final String when = qaAgo(item.publishedAt ?? a?.at ?? item.askedAt);
    return Material(
      key: Key('qa_${item.id}'),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppTheme.slate200),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 6, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      <String>[categoryName(item.category), when].where((String s) => s.isNotEmpty).join(' · '),
                      style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.slate500),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      item.text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900, height: 1.35),
                    ),
                    if (a != null) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        a.body.replaceAll(RegExp(r'\s+'), ' '),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.ts(14, FontWeight.w500, color: AppTheme.slate600, height: 1.45),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  if (a == null)
                    Expanded(
                      child: Text(tr('Waiting for an answer'), style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate500)),
                    )
                  else ...<Widget>[
                    PersonCircle(name: a.name, size: 28),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          VerifiedName(a.scholar, size: 13),
                          Text(
                            expertRole(a.madhab.isEmpty ? item.madhab : a.madhab),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.ts(11.5, FontWeight.w500, color: AppTheme.slate500),
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      key: Key('qa_like_${item.id}'),
                      onPressed: onHelpful,
                      style: TextButton.styleFrom(
                        foregroundColor: item.helpfulByMe ? AppTheme.brand : AppTheme.slate600,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(48, 44),
                      ),
                      icon: Icon(item.helpfulByMe ? Icons.thumb_up_alt_rounded : Icons.thumb_up_alt_outlined,
                          size: 19, semanticLabel: tr('Helpful')),
                      label: Text('${item.helpful}', style: AppTheme.ts(13, FontWeight.w700)),
                    ),
                  ],
                  IconButton(
                    key: Key('qa_save_${item.id}'),
                    tooltip: saved ? tr('Remove from saved') : tr('Save'),
                    onPressed: onSave,
                    icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                        size: 21, color: saved ? AppTheme.brand : AppTheme.slate600),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// An expert's name on one line, with the mark that our team checked them.
class VerifiedName extends StatelessWidget {
  const VerifiedName(this.name, {super.key, this.size = 15});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Flexible(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.ts(size, FontWeight.w800, color: AppTheme.slate900),
          ),
        ),
        const SizedBox(width: 4),
        Icon(Icons.verified_rounded, size: size + 1, color: AppTheme.brand),
      ],
    );
  }
}

/// A list of answers with Save and Helpful working on each, used wherever
/// answers are listed.
class QaPostList extends StatefulWidget {
  const QaPostList({super.key, required this.items, required this.onOpen, this.onUnsaved});

  final List<QaItem> items;
  final ValueChanged<QaItem> onOpen;

  /// Called when a saved answer is removed, so the Saved page can drop it.
  final ValueChanged<QaItem>? onUnsaved;

  @override
  State<QaPostList> createState() => _QaPostListState();
}

class _QaPostListState extends State<QaPostList> {
  late final AppStore _store = context.read<AppStore>();
  late final SavedAnswers _saved = SavedAnswers(_store);

  /// Helpful marks changed here, by question id.
  final Map<String, QaItem> _changed = <String, QaItem>{};

  @override
  void didUpdateWidget(QaPostList old) {
    super.didUpdateWidget(old);
    if (!identical(old.items, widget.items)) _changed.clear();
  }

  void _toggleSaved(QaItem item) {
    final bool on = _saved.toggle(item.id);
    setState(() {});
    if (!on) widget.onUnsaved?.call(item);
    showAppSnack(context, on ? tr('Saved') : tr('Removed from saved'));
  }

  Future<void> _toggleHelpful(QaItem item) async {
    final bool on = !item.helpfulByMe;
    setState(() => _changed[item.id] = item.copyWith(helpfulByMe: on, helpful: item.helpful + (on ? 1 : -1)));
    try {
      final int count = await _store.qaHelpful(item.id, on: on);
      if (mounted) setState(() => _changed[item.id] = (_changed[item.id] ?? item).copyWith(helpful: count));
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _changed.remove(item.id));
      showAppSnack(context, qaFailure(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final QaItem raw in widget.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Builder(builder: (_) {
              final QaItem q = _changed[raw.id] ?? raw;
              return QaPostCard(
                item: q,
                saved: _saved.contains(q.id),
                onTap: () => widget.onOpen(q),
                onHelpful: () => _toggleHelpful(q),
                onSave: () => _toggleSaved(q),
              );
            }),
          ),
      ],
    );
  }
}

class QaEmpty extends StatelessWidget {
  const QaEmpty({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
      child: Column(
        children: <Widget>[
          Icon(icon, size: 36, color: AppTheme.slate300),
          const SizedBox(height: 10),
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.slate500, height: 1.4),
          ),
        ],
      ),
    );
  }
}

IconData referenceIcon(String type) => switch (type) {
      'quran' => Icons.menu_book_rounded,
      'hadith' => Icons.format_quote_rounded,
      'book' => Icons.library_books_outlined,
      _ => Icons.gavel_rounded,
    };

/// Where an answer comes from: each reference on its own line.
class QaReferenceList extends StatelessWidget {
  const QaReferenceList(this.references, {super.key});

  final List<QaReference> references;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(
        children: <Widget>[
          for (final QaReference r in references)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(referenceIcon(r.type), size: 18, color: AppTheme.brand),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(tr(qaReferenceLabels[r.type] ?? r.type),
                            style: AppTheme.ts(11.5, FontWeight.w700, color: AppTheme.slate500)),
                        SelectableText('${r.source}, ${r.detail}',
                            style: AppTheme.ts(13.5, FontWeight.w600, color: AppTheme.slate800, height: 1.35)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// What an answer is and is not, said under every one.
class QaAnswerNote extends StatelessWidget {
  const QaAnswerNote({super.key, required this.madhab});

  final String madhab;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppTheme.slate100, borderRadius: BorderRadius.circular(12)),
      child: Text(
        switch (ExpertKind.of(madhab)) {
          ExpertKind.legal =>
            tr('This is general information, not legal advice. For your own case, please speak to a lawyer.'),
          ExpertKind.advisor =>
            tr("This is general guidance, not counselling or treatment. If you feel unsafe at home, call the women's helpline 181 or the police at 112."),
          ExpertKind.scholar => trArgs(
              'This is the answer of the scholar named above, in the {madhab} madhab. For your own situation, please speak to a local mufti.',
              <String, Object>{'madhab': madhabName(madhab)},
            ),
        },
        style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate600, height: 1.4),
      ),
    );
  }
}
