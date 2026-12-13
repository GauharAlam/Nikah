import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../models/qa.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_card.dart';
import '../widgets/app_snacks.dart';
import '../widgets/create_profile_gate.dart';
import '../widgets/empty_state.dart';
import '../widgets/load_states.dart';
import '../widgets/tab_bar_inset.dart';

// Ask a scholar. Members ask about deen and marriage; scholars the team
// verified answer with references. A question never shows who asked.

String _madhab(String key) => tr(qaMadhabLabels[key] ?? key);
String _category(String key) => tr(qaCategoryLabels[key] ?? key);
String _failure(Object e) => e is BackendException ? tr(e.message) : tr('Something went wrong. Please try again.');

IconData _referenceIcon(String type) => switch (type) {
      'quran' => Icons.menu_book_rounded,
      'hadith' => Icons.format_quote_rounded,
      'book' => Icons.library_books_outlined,
      _ => Icons.gavel_rounded,
    };

/// The Scholars tab. Someone looking around without a profile sees what it is
/// and how to join; the answers are for approved members, as on the server.
class QaHomeScreen extends StatelessWidget {
  const QaHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final bool explorer = context.watchStore(const <StoreArea>{StoreArea.profile, StoreArea.session}).isExplorer;
    if (!explorer) return const _QaAnswers();
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(tr('Ask a scholar'))),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 32 + tabBarInset(context)),
        children: <Widget>[
          CreateProfileBanner(
            title: tr('Answers from verified scholars'),
            body: tr('Ask about nikah, married life and deen. A scholar of your madhab answers with references from the Quran, Hadith and fiqh. Your name is never shown.'),
          ),
        ],
      ),
    );
  }
}

/// Answered questions, searchable by words, madhab and topic.
class _QaAnswers extends StatefulWidget {
  const _QaAnswers();

  @override
  State<_QaAnswers> createState() => _QaAnswersState();
}

class _QaAnswersState extends State<_QaAnswers> {
  final TextEditingController _search = TextEditingController();
  String? _madhabFilter;
  String? _categoryFilter;
  List<QaItem>? _items;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final int request = ++_request;
    setState(() => _error = null);
    try {
      final List<QaItem> items = await context
          .read<AppStore>()
          .qaList(madhab: _madhabFilter, category: _categoryFilter, query: _search.text.trim());
      if (!mounted || request != _request) return;
      setState(() => _items = items);
    } on Object catch (e) {
      if (!mounted || request != _request) return;
      setState(() => _error = _failure(e));
    }
  }

  void _filter({String? madhab, String? category, bool clearMadhab = false, bool clearCategory = false}) {
    setState(() {
      if (clearMadhab || madhab != null) _madhabFilter = madhab;
      if (clearCategory || category != null) _categoryFilter = category;
      _items = null;
    });
    unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(
        title: Text(tr('Ask a scholar')),
        actions: <Widget>[
          TextButton.icon(
            key: const Key('qa_mine'),
            onPressed: () => context.push(AppRoutes.qaMine),
            icon: const Icon(Icons.inbox_outlined, size: 18),
            label: Text(tr('My questions')),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 32 + tabBarInset(context)),
          children: <Widget>[
            _Intro(onAsk: () => context.push(AppRoutes.qaAsk)),
            const SizedBox(height: 14),
            TextField(
              key: const Key('qa_search'),
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _filter(),
              decoration: InputDecoration(
                hintText: tr('Search answers, e.g. mahr'),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: IconButton(
                  tooltip: tr('Search'),
                  icon: const Icon(Icons.arrow_forward_rounded),
                  onPressed: _filter,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _ChipRow(
              keyPrefix: 'qa_madhab',
              options: qaMadhabs,
              label: _madhab,
              selected: _madhabFilter,
              allLabel: tr('All madhabs'),
              onSelect: (String? m) => _filter(madhab: m, clearMadhab: m == null),
            ),
            const SizedBox(height: 8),
            _ChipRow(
              keyPrefix: 'qa_topic',
              options: qaCategories,
              label: _category,
              selected: _categoryFilter,
              allLabel: tr('All topics'),
              onSelect: (String? c) => _filter(category: c, clearCategory: c == null),
            ),
            const SizedBox(height: 14),
            if (_error != null)
              ErrorState(message: _error!, onRetry: _load)
            else if (_items == null)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_items!.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  tr('No answers here yet. Ask your question and a scholar will answer it.'),
                  textAlign: TextAlign.center,
                  style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.slate500, height: 1.4),
                ),
              )
            else
              for (final QaItem q in _items!) ...<Widget>[
                _QaCard(item: q, onTap: () => context.push(AppRoutes.qaItem(q.id))),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.onAsk});
  final VoidCallback onAsk;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      backgroundColor: AppTheme.brandSoft,
      borderColor: AppTheme.mist,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.mosque_outlined, color: AppTheme.night),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tr('Answers from verified scholars'),
                  style: AppTheme.ts(15.5, FontWeight.w800, color: AppTheme.night),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            tr('Ask about nikah, married life and deen. A scholar of your madhab answers with references from the Quran, Hadith and fiqh. Your name is never shown.'),
            style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate700, height: 1.4),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            key: const Key('qa_ask'),
            label: tr('Ask a question'),
            icon: Icons.edit_outlined,
            onPressed: onAsk,
          ),
        ],
      ),
    );
  }
}

class _ChipRow extends StatelessWidget {
  const _ChipRow({
    required this.keyPrefix,
    required this.options,
    required this.label,
    required this.selected,
    required this.allLabel,
    required this.onSelect,
  });

  final String keyPrefix;
  final List<String> options;
  final String Function(String) label;
  final String? selected;
  final String allLabel;
  final void Function(String?) onSelect;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          TagChip(allLabel, key: Key('${keyPrefix}_all'), selected: selected == null, onTap: () => onSelect(null)),
          for (final String o in options) ...<Widget>[
            const SizedBox(width: 6),
            TagChip(label(o), key: Key('${keyPrefix}_$o'), selected: selected == o, onTap: () => onSelect(o)),
          ],
        ],
      ),
    );
  }
}

/// The madhab and topic of a question, as two small labels.
class _Labels extends StatelessWidget {
  const _Labels(this.item);
  final QaItem item;

  @override
  Widget build(BuildContext context) {
    Widget pill(String text, Color bg, Color fg) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
          child: Text(text, style: AppTheme.ts(11, FontWeight.w700, color: fg)),
        );
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: <Widget>[
        pill(_madhab(item.madhab), AppTheme.brandSoft, AppTheme.night),
        pill(_category(item.category), AppTheme.slate100, AppTheme.slate700),
        if (item.mine && !item.public) pill(tr('Private'), AppTheme.slate100, AppTheme.slate700),
      ],
    );
  }
}

class _QaCard extends StatelessWidget {
  const _QaCard({required this.item, required this.onTap});
  final QaItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final QaAnswer? a = item.answer;
    return AppCard(
      key: Key('qa_${item.id}'),
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _Labels(item),
          const SizedBox(height: 8),
          Text(
            item.text,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.ts(14.5, FontWeight.w700, color: AppTheme.slate900, height: 1.35),
          ),
          if (a != null) ...<Widget>[
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                const Icon(Icons.verified_outlined, size: 15, color: AppTheme.brand),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    trArgs('Answered by {scholar}', <String, Object>{'scholar': a.scholar}),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate600),
                  ),
                ),
                if (item.helpful > 0) ...<Widget>[
                  const Icon(Icons.thumb_up_alt_outlined, size: 14, color: AppTheme.slate500),
                  const SizedBox(width: 4),
                  Text('${item.helpful}', style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.slate500)),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// One question, with its answer and references when answered.
class QaDetailScreen extends StatefulWidget {
  const QaDetailScreen({super.key, required this.id});
  final String id;

  @override
  State<QaDetailScreen> createState() => _QaDetailScreenState();
}

class _QaDetailScreenState extends State<QaDetailScreen> {
  QaItem? _item;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final QaItem item = await context.read<AppStore>().qaGet(widget.id);
      if (mounted) setState(() => _item = item);
    } on Object catch (e) {
      if (mounted) setState(() => _error = _failure(e));
    }
  }

  Future<void> _toggleHelpful() async {
    final QaItem item = _item!;
    final bool on = !item.helpfulByMe;
    setState(() {
      _busy = true;
      _item = item.copyWith(helpfulByMe: on, helpful: item.helpful + (on ? 1 : -1));
    });
    try {
      final int count = await context.read<AppStore>().qaHelpful(item.id, on: on);
      if (mounted) setState(() => _item = _item!.copyWith(helpful: count));
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _item = item);
      showAppSnack(context, _failure(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _report() async {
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
    if (reason == null || !mounted) return;
    try {
      await context.read<AppStore>().qaReport(widget.id, reason);
      if (mounted) showSuccessSnack(context, tr('Thank you. Our team will look at it.'));
    } on Object catch (e) {
      if (mounted) showAppSnack(context, _failure(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final QaItem? item = _item;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(tr('Question'))),
      body: _error != null
          ? ErrorState(message: _error!, onRetry: _load)
          : item == null
          ? const AppSkeleton(rows: 4)
          : ListView(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 32 + tabBarInset(context)),
              children: <Widget>[
                _Labels(item),
                const SizedBox(height: 10),
                SelectableText(
                  item.text,
                  style: AppTheme.ts(17, FontWeight.w800, color: AppTheme.slate900, height: 1.4),
                ),
                const SizedBox(height: 16),
                if (item.isAnswered) ..._answer(item) else _Status(item: item),
              ],
            ),
    );
  }

  List<Widget> _answer(QaItem item) {
    final QaAnswer a = item.answer!;
    return <Widget>[
      AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const CircleAvatar(
                  radius: 18,
                  backgroundColor: AppTheme.brandSoft,
                  child: Icon(Icons.verified_rounded, color: AppTheme.brand, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(a.scholar, style: AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.slate900)),
                      Text(
                        trArgs('Verified scholar · {madhab}', <String, Object>{'madhab': _madhab(a.madhab)}),
                        style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.slate500),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SelectableText(
              a.body,
              key: const Key('qa_answer'),
              style: AppTheme.ts(14.5, FontWeight.w500, color: AppTheme.slate800, height: 1.55),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Text(tr('References'), style: AppTheme.ts(14, FontWeight.w800, color: AppTheme.slate900)),
      const SizedBox(height: 8),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(
          children: <Widget>[
            for (final QaReference r in a.references)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(_referenceIcon(r.type), size: 18, color: AppTheme.brand),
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
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppTheme.slate100, borderRadius: BorderRadius.circular(12)),
        child: Text(
          trArgs(
            'This is the answer of the scholar named above, in the {madhab} madhab. For your own situation, please speak to a local mufti.',
            <String, Object>{'madhab': _madhab(a.madhab)},
          ),
          style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate600, height: 1.4),
        ),
      ),
      const SizedBox(height: 14),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: <Widget>[
          OutlinedButton.icon(
            key: const Key('qa_helpful'),
            onPressed: _busy ? null : _toggleHelpful,
            icon: Icon(item.helpfulByMe ? Icons.thumb_up_alt_rounded : Icons.thumb_up_alt_outlined, size: 18),
            label: Text(item.helpful > 0
                ? trArgs('Helpful ({count})', <String, Object>{'count': item.helpful})
                : tr('Helpful')),
          ),
          TextButton.icon(
            key: const Key('qa_report'),
            onPressed: _report,
            icon: const Icon(Icons.flag_outlined, size: 18),
            label: Text(tr('Report')),
          ),
        ],
      ),
    ];
  }
}

/// Where the member's own unanswered question is.
class _Status extends StatelessWidget {
  const _Status({required this.item});
  final QaItem item;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, String title, String body, Color bg) = switch (item.status) {
      QaStatus.review => (
          Icons.hourglass_top_rounded,
          'Our team is checking your question',
          'Then a scholar of your madhab answers it. We will tell you when the answer is here.',
          AppTheme.infoBg,
        ),
      QaStatus.open || QaStatus.answered || QaStatus.published => (
          Icons.edit_note_rounded,
          'A scholar is answering',
          'We will tell you when the answer is here, in shaa Allah.',
          AppTheme.infoBg,
        ),
      QaStatus.declined => (
          Icons.info_outline_rounded,
          'Your question could not be taken',
          item.declineReason ?? '',
          AppTheme.warningBg,
        ),
      QaStatus.removed => (
          Icons.info_outline_rounded,
          'This answer was taken down',
          'Our team is checking it again.',
          AppTheme.warningBg,
        ),
    };
    return Container(
      key: const Key('qa_status'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: AppTheme.slate800),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(tr(title), style: AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.slate900)),
                if (body.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(tr(body), style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate700, height: 1.4)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Asking: a topic, a madhab, the question, and who may read the answer.
class QaAskScreen extends StatefulWidget {
  const QaAskScreen({super.key});

  @override
  State<QaAskScreen> createState() => _QaAskScreenState();
}

class _QaAskScreenState extends State<QaAskScreen> {
  final TextEditingController _text = TextEditingController();
  String? _topic;
  late String _madhabChoice;
  bool _public = true;
  bool _sending = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _madhabChoice = context.read<AppStore>().qaMadhab;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final String? problem = _topic == null ? 'Choose what your question is about.' : qaQuestionProblem(_text.text);
    setState(() => _problem = problem);
    if (problem != null) return;
    setState(() => _sending = true);
    final AppStore store = context.read<AppStore>();
    try {
      await store.qaAsk(category: _topic!, madhab: _madhabChoice, text: _text.text, public: _public);
      await store.rememberQaMadhab(_madhabChoice);
      if (!mounted) return;
      showSuccessSnack(context, tr('Question sent. Our team checks it first, then a scholar answers.'));
      context.pushReplacement(AppRoutes.qaMine);
    } on Object catch (e) {
      if (mounted) setState(() => _problem = e is BackendException ? e.message : 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(tr('Ask a question'))),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 32 + tabBarInset(context)),
        children: <Widget>[
          _label(Icons.category_outlined, 'What is it about?'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final String c in qaCategories)
                TagChip(_category(c), key: Key('qa_ask_topic_$c'), selected: _topic == c, onTap: () => setState(() => _topic = c)),
            ],
          ),
          if (_topic != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(tr(qaCategoryHints[_topic!] ?? ''),
                style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500, height: 1.35)),
          ],
          const SizedBox(height: 18),
          _label(Icons.mosque_outlined, 'Your madhab'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final String m in qaMadhabs)
                TagChip(_madhab(m), key: Key('qa_ask_madhab_$m'), selected: _madhabChoice == m, onTap: () => setState(() => _madhabChoice = m)),
            ],
          ),
          const SizedBox(height: 6),
          Text(tr('A scholar of this madhab answers.'),
              style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500)),
          const SizedBox(height: 18),
          _label(Icons.help_outline_rounded, 'Your question'),
          TextField(
            key: const Key('qa_ask_text'),
            controller: _text,
            minLines: 4,
            maxLines: 10,
            maxLength: qaTextMax,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: tr('Write your question. Leave out names, numbers and anything that could identify someone.'),
            ),
          ),
          const SizedBox(height: 10),
          _label(Icons.visibility_outlined, 'Who can read the answer?'),
          _Choice(
            key: const Key('qa_ask_public'),
            selected: _public,
            title: 'Everyone, without your name',
            body: 'It helps others with the same question.',
            onTap: () => setState(() => _public = true),
          ),
          const SizedBox(height: 8),
          _Choice(
            key: const Key('qa_ask_private'),
            selected: !_public,
            title: 'Only me',
            body: 'The answer is shown to you alone.',
            onTap: () => setState(() => _public = false),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppTheme.slate100, borderRadius: BorderRadius.circular(12)),
            child: Text(
              trArgs(
                'Scholars here answer general questions. For your own talaq or khula case, please meet a local mufti or Darul Qaza. You can ask {count} questions a week.',
                <String, Object>{'count': qaPerWeek},
              ),
              style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate600, height: 1.4),
            ),
          ),
          if (_problem != null) ...<Widget>[
            const SizedBox(height: 12),
            Text(tr(_problem!), key: const Key('qa_ask_problem'), style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.danger)),
          ],
          const SizedBox(height: 16),
          PrimaryButton(
            key: const Key('qa_send'),
            label: tr('Send question'),
            icon: Icons.send_rounded,
            progress: _sending,
            onPressed: _sending ? null : _send,
          ),
        ],
      ),
    );
  }

  Widget _label(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: AppTheme.brand),
            const SizedBox(width: 8),
            Flexible(child: Text(tr(text), style: AppTheme.ts(14, FontWeight.w800, color: AppTheme.slate900))),
          ],
        ),
      );
}

class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.selected, required this.title, required this.body, required this.onTap});
  final bool selected;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      borderColor: selected ? AppTheme.brand : null,
      backgroundColor: selected ? AppTheme.brandSoft : null,
      child: Row(
        children: <Widget>[
          Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
              color: selected ? AppTheme.brand : AppTheme.slate400),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(tr(title), style: AppTheme.ts(14, FontWeight.w700, color: AppTheme.slate900)),
                Text(tr(body), style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The member's own questions and where each one is.
class QaMineScreen extends StatefulWidget {
  const QaMineScreen({super.key});

  @override
  State<QaMineScreen> createState() => _QaMineScreenState();
}

class _QaMineScreenState extends State<QaMineScreen> {
  List<QaItem>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final List<QaItem> items = await context.read<AppStore>().qaMine();
      if (mounted) setState(() => _items = items);
    } on Object catch (e) {
      if (mounted) setState(() => _error = _failure(e));
    }
  }

  static (String, Color, Color) _state(QaStatus s) => switch (s) {
        QaStatus.review => ('Being checked', AppTheme.infoBg, AppTheme.info),
        QaStatus.open || QaStatus.answered => ('With a scholar', AppTheme.infoBg, AppTheme.info),
        QaStatus.published => ('Answered', AppTheme.successBg, AppTheme.success),
        QaStatus.declined => ('Not taken', AppTheme.warningBg, AppTheme.warning),
        QaStatus.removed => ('Taken down', AppTheme.warningBg, AppTheme.warning),
      };

  @override
  Widget build(BuildContext context) {
    final List<QaItem>? items = _items;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(tr('My questions'))),
      body: _error != null
          ? ErrorState(message: _error!, onRetry: _load)
          : items == null
          ? const AppSkeleton(rows: 3)
          : items.isEmpty
          ? EmptyState(
              icon: Icons.help_outline_rounded,
              title: 'No questions yet',
              body: 'Ask about nikah, married life or deen. A scholar of your madhab answers with references.',
              actionLabel: 'Ask a question',
              onAction: () => context.push(AppRoutes.qaAsk),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.separated(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + tabBarInset(context)),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (BuildContext context, int i) {
                  final QaItem q = items[i];
                  final (String label, Color bg, Color fg) = _state(q.status);
                  return AppCard(
                    key: Key('qa_mine_${q.id}'),
                    padding: const EdgeInsets.all(14),
                    onTap: () async {
                      await context.push(AppRoutes.qaItem(q.id));
                      if (mounted) unawaited(_load());
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(child: _Labels(q)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
                              child: Text(tr(label), style: AppTheme.ts(11, FontWeight.w800, color: fg)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          q.text,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.ts(14, FontWeight.w700, color: AppTheme.slate900, height: 1.35),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
    );
  }
}
