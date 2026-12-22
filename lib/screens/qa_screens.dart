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
import '../widgets/empty_state.dart';
import '../widgets/frames.dart';
import '../widgets/load_states.dart';
import '../widgets/qa_parts.dart';
import '../widgets/tab_bar_inset.dart';

// One question, asking, the member's own questions, and the answers they
// saved. The list itself is in community_screen.dart.

IconData _referenceIcon(String type) => switch (type) {
      'quran' => Icons.menu_book_rounded,
      'hadith' => Icons.format_quote_rounded,
      'book' => Icons.library_books_outlined,
      _ => Icons.gavel_rounded,
    };

/// The madhab and topic of a question, as two small labels.
class _Labels extends StatelessWidget {
  const _Labels(this.item);
  final QaItem item;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: <Widget>[
        QaPill(madhabName(item.madhab)),
        QaPill(categoryName(item.category)),
        if (item.mine && !item.public) QaPill(tr('Private')),
      ],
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
  late final SavedAnswers _saved = SavedAnswers(context.read<AppStore>());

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
      if (mounted) setState(() => _error = qaFailure(e));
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
      showAppSnack(context, qaFailure(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _report() => reportQa(context, widget.id);

  @override
  Widget build(BuildContext context) {
    final QaItem? item = _item;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(
        title: Text(tr('Question')),
        actions: <Widget>[
          if (item != null && item.isAnswered)
            IconButton(
              key: const Key('qa_save'),
              tooltip: _saved.contains(item.id) ? tr('Remove from saved') : tr('Save'),
              icon: Icon(_saved.contains(item.id) ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: AppTheme.brand),
              onPressed: () {
                final bool on = _saved.toggle(item.id);
                setState(() {});
                showAppSnack(context, on ? tr('Saved') : tr('Removed from saved'));
              },
            ),
        ],
      ),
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
            InkWell(
              key: const Key('qa_open_expert'),
              borderRadius: BorderRadius.circular(14),
              onTap: a.expert.isEmpty ? null : () => context.push(AppRoutes.expert(a.expert)),
              child: Row(
                children: <Widget>[
                  PersonCircle(name: a.name, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Flexible(child: Text(a.scholar, style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900))),
                            const SizedBox(width: 5),
                            const Icon(Icons.verified_rounded, size: 16, color: AppTheme.brand),
                          ],
                        ),
                        Text(expertRole(a.madhab), style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate500)),
                      ],
                    ),
                  ),
                  if (a.expert.isNotEmpty) const Icon(Icons.chevron_right_rounded, color: AppTheme.slate400),
                ],
              ),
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
      if (a.references.isNotEmpty) ...<Widget>[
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
      ],
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppTheme.slate100, borderRadius: BorderRadius.circular(12)),
        child: Text(
          switch (a.kind) {
            ExpertKind.legal =>
              tr('This is general information, not legal advice. For your own case, please speak to a lawyer.'),
            ExpertKind.advisor =>
              tr("This is general guidance, not counselling or treatment. If you feel unsafe at home, call the women's helpline 181 or the police at 112."),
            ExpertKind.scholar => trArgs(
                'This is the answer of the scholar named above, in the {madhab} madhab. For your own situation, please speak to a local mufti.',
                <String, Object>{'madhab': madhabName(a.madhab)},
              ),
          },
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
          switch (item.kind) {
            ExpertKind.legal => 'Then a lawyer answers it. We will tell you when the answer is here.',
            ExpertKind.advisor => 'Then a relationship advisor answers it. We will tell you when the answer is here.',
            ExpertKind.scholar => 'Then a scholar of your madhab answers it. We will tell you when the answer is here.',
          },
          AppTheme.infoBg,
        ),
      QaStatus.open || QaStatus.answered || QaStatus.published => (
          Icons.edit_note_rounded,
          switch (item.kind) {
            ExpertKind.legal => 'A lawyer is answering',
            ExpertKind.advisor => 'A relationship advisor is answering',
            ExpertKind.scholar => 'A scholar is answering',
          },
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

/// Asking, in four short steps: who should answer, what it is about, the
/// question, and who may read the answer.
class QaAskScreen extends StatefulWidget {
  const QaAskScreen({super.key, this.madhab});

  /// Chosen already, when they came from an expert's page.
  final String? madhab;

  @override
  State<QaAskScreen> createState() => _QaAskScreenState();
}

class _QaAskScreenState extends State<QaAskScreen> {
  final TextEditingController _text = TextEditingController();
  String? _topic;
  late String _madhab;

  /// Who should answer. Only a question to a scholar has a madhab.
  late ExpertKind _kind;

  /// The kinds somebody is there for. Scholars always.
  late Set<ExpertKind> _open;
  bool _public = true;
  bool _sending = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    final AppStore store = context.read<AppStore>();
    _madhab = qaMadhabs.contains(widget.madhab) ? widget.madhab! : store.qaMadhab;
    // The page of a lawyer or an advisor opens this with their kind.
    _kind = ExpertKind.of(widget.madhab ?? '');
    _open = <ExpertKind>{ExpertKind.scholar, _kind};
    unawaited(() async {
      try {
        final List<QaExpert> experts = await store.qaExperts();
        if (mounted) setState(() => _open.addAll(experts.map((QaExpert e) => e.kind)));
      } on Object {
        // Without the list, questions still go to the scholars.
      }
    }());
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _setKind(ExpertKind kind) => setState(() {
        if (_kind != kind) _topic = null;
        _kind = kind;
      });

  Future<void> _send() async {
    final String? problem = _topic == null ? 'Choose what your question is about.' : qaQuestionProblem(_text.text);
    setState(() => _problem = problem);
    if (problem != null) return;
    setState(() => _sending = true);
    final AppStore store = context.read<AppStore>();
    try {
      final String desk = switch (_kind) {
        ExpertKind.legal => qaLegal,
        ExpertKind.advisor => qaAdvisor,
        ExpertKind.scholar => _madhab,
      };
      await store.qaAsk(category: _topic!, madhab: desk, text: _text.text, public: _public);
      if (_kind == ExpertKind.scholar) await store.rememberQaMadhab(_madhab);
      if (!mounted) return;
      showSuccessSnack(
        context,
        switch (_kind) {
          ExpertKind.legal => tr('Question sent. Our team checks it first, then a lawyer answers.'),
          ExpertKind.advisor => tr('Question sent. Our team checks it first, then a relationship advisor answers.'),
          ExpertKind.scholar => tr('Question sent. Our team checks it first, then a scholar answers.'),
        },
      );
      context.pushReplacement(AppRoutes.qaMine);
    } on Object catch (e) {
      if (mounted) setState(() => _problem = e is BackendException ? e.message : 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    int step = 0;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(tr('Ask a question'))),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + tabBarInset(context)),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(color: AppTheme.brandSoft, borderRadius: BorderRadius.circular(16)),
            child: Row(
              children: <Widget>[
                const Icon(Icons.visibility_off_outlined, color: AppTheme.goldDeep),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    tr('Your name is never shown, not even to the person who answers.'),
                    style: AppTheme.ts(13, FontWeight.w700, color: AppTheme.goldDeep, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_open.length > 1)
            _AskStep(
              number: ++step,
              title: 'Who should answer?',
              child: _grid(<Widget>[
                for (final ExpertKind k in ExpertKind.values)
                  if (_open.contains(k))
                    _Tile(
                      key: Key('qa_ask_${k.name}'),
                      icon: expertKindIcon(k),
                      label: switch (k) {
                        ExpertKind.scholar => tr('A scholar'),
                        ExpertKind.legal => tr('A lawyer'),
                        ExpertKind.advisor => tr('A relationship advisor'),
                      },
                      note: switch (k) {
                        ExpertKind.scholar => tr('Deen and marriage'),
                        ExpertKind.legal => tr('Indian marriage law'),
                        ExpertKind.advisor => tr('Getting along'),
                      },
                      selected: _kind == k,
                      onTap: () => _setKind(k),
                    ),
              ]),
            ),
          _AskStep(
            number: ++step,
            title: 'What is it about?',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _grid(<Widget>[
                  for (final String c in _kind.topics)
                    _Tile(
                      key: Key('qa_ask_topic_$c'),
                      icon: categoryIcon(c),
                      label: categoryName(c),
                      selected: _topic == c,
                      onTap: () => setState(() => _topic = c),
                    ),
                ]),
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  alignment: Alignment.topCenter,
                  child: _topic == null
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            tr(qaCategoryHints[_topic!] ?? ''),
                            style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate600, height: 1.4),
                          ),
                        ),
                ),
                if (_kind == ExpertKind.scholar) ...<Widget>[
                  const SizedBox(height: 16),
                  Text(tr('Your madhab'), style: AppTheme.ts(13, FontWeight.w800, color: AppTheme.slate900)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final String m in qaMadhabs)
                        ChoiceChip(
                          key: Key('qa_ask_madhab_$m'),
                          label: Text(madhabName(m)),
                          selected: _madhab == m,
                          onSelected: (_) => setState(() => _madhab = m),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(tr('A scholar of this madhab answers.'), style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500)),
                ],
              ],
            ),
          ),
          _AskStep(
            number: ++step,
            title: 'Your question',
            child: TextField(
              key: const Key('qa_ask_text'),
              controller: _text,
              minLines: 5,
              maxLines: 12,
              maxLength: qaTextMax,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: tr('Write your question. Leave out names, numbers and anything that could identify someone.'),
                hintMaxLines: 4,
              ),
            ),
          ),
          _AskStep(
            number: ++step,
            title: 'Who can read the answer?',
            child: Column(
              children: <Widget>[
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
              ],
            ),
          ),
          if (_problem != null) ...<Widget>[
            Text(tr(_problem!), key: const Key('qa_ask_problem'), style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.danger)),
            const SizedBox(height: 12),
          ],
          PrimaryButton(
            key: const Key('qa_send'),
            label: tr('Send question'),
            icon: Icons.send_rounded,
            progress: _sending,
            onPressed: _sending ? null : _send,
          ),
          const SizedBox(height: 14),
          Text(
            trArgs(
              switch (_kind) {
                ExpertKind.legal =>
                  'Lawyers here explain the law in general. It is not legal advice; for your own case, please speak to a lawyer. You can ask {count} questions a week.',
                ExpertKind.advisor =>
                  "Advisors here give general guidance, not counselling or treatment. If you feel unsafe at home, call the women's helpline 181 or the police at 112. You can ask {count} questions a week.",
                ExpertKind.scholar =>
                  'Scholars here answer general questions. For your own talaq or khula case, please meet a local mufti or Darul Qaza. You can ask {count} questions a week.',
              },
              <String, Object>{'count': qaPerWeek},
            ),
            textAlign: TextAlign.center,
            style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate600, height: 1.45),
          ),
        ],
      ),
    );
  }

  /// Two in a row, each pair as tall as its longer label.
  Widget _grid(List<Widget> tiles) => Column(
        children: <Widget>[
          for (int i = 0; i < tiles.length; i += 2)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(child: tiles[i]),
                    const SizedBox(width: 10),
                    Expanded(child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox.shrink()),
                  ],
                ),
              ),
            ),
        ],
      );
}

/// A numbered part of asking, on its own card.
class _AskStep extends StatelessWidget {
  const _AskStep({required this.number, required this.title, required this.child});

  final int number;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: 20,
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: AppTheme.night),
                child: Text('$number', style: AppTheme.ts(13, FontWeight.w800, color: AppTheme.gold)),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(tr(title), style: AppTheme.ts(15.5, FontWeight.w800, color: AppTheme.slate900))),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// A choice with an icon.
class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.icon, required this.label, required this.selected, required this.onTap, this.note});

  final IconData icon;
  final String label;
  final String? note;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: selected ? AppTheme.brandSoft : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? AppTheme.brand : AppTheme.slate200, width: selected ? 1.6 : 1),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: <Widget>[
                  Icon(icon, size: 22, color: AppTheme.brand),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(label, style: AppTheme.ts(13, FontWeight.w700, color: AppTheme.slate900, height: 1.25)),
                        if (note != null)
                          Text(note!, style: AppTheme.ts(11.5, FontWeight.w500, color: AppTheme.slate500, height: 1.3)),
                      ],
                    ),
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
      if (mounted) setState(() => _error = qaFailure(e));
    }
  }

  static (String, Color, Color) _state(QaStatus s) => switch (s) {
        QaStatus.review => ('Being checked', AppTheme.infoBg, AppTheme.info),
        QaStatus.open || QaStatus.answered => ('Being answered', AppTheme.infoBg, AppTheme.info),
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

/// The answers this member saved on this phone.
class QaSavedScreen extends StatefulWidget {
  const QaSavedScreen({super.key});

  @override
  State<QaSavedScreen> createState() => _QaSavedScreenState();
}

class _QaSavedScreenState extends State<QaSavedScreen> {
  List<QaItem>? _items;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final AppStore store = context.read<AppStore>();
    // Newest first. One taken down since it was saved is left out.
    final Iterable<String> ids = SavedAnswers(store).ids.reversed.take(30);
    final List<QaItem?> found = await Future.wait(ids.map((String id) async {
      try {
        return await store.qaGet(id);
      } on Object {
        return null;
      }
    }));
    if (mounted) setState(() => _items = found.whereType<QaItem>().toList());
  }

  @override
  Widget build(BuildContext context) {
    final List<QaItem>? items = _items;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(tr('Saved answers'))),
      body: items == null
          ? const AppSkeleton(rows: 3)
          : items.isEmpty
          ? EmptyState(
              key: const Key('qa_saved_empty'),
              icon: Icons.bookmark_border_rounded,
              title: tr('Nothing saved yet'),
              body: tr('Tap the bookmark on an answer to keep it here.'),
            )
          : ListView(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + tabBarInset(context)),
              children: <Widget>[
                QaPostList(
                  items: items,
                  onOpen: (QaItem q) => context.push(AppRoutes.qaItem(q.id)),
                  onUnsaved: (QaItem q) => setState(() => _items = items.where((QaItem x) => x.id != q.id).toList()),
                ),
              ],
            ),
    );
  }
}
