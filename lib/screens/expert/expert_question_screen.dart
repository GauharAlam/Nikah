import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app_router.dart';
import '../../l10n/app_strings.dart';
import '../../models/expert_desk.dart';
import '../../models/qa.dart';
import '../../providers/app_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_snacks.dart';
import '../../widgets/frames.dart';
import '../../widgets/qa_parts.dart';
import 'desk_parts.dart';

/// One question on the expert's desk: to take, to answer, or, once answered,
/// to read again.
class ExpertQuestionScreen extends StatelessWidget {
  const ExpertQuestionScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.expert});
    final ExpertDesk? desk = store.expertDesk;
    if (desk == null) {
      return Scaffold(
        backgroundColor: AppTheme.paper,
        appBar: _bar(context, tr('Question')),
        body: DeskLoader(builder: (_, _, _) => const SizedBox.shrink()),
      );
    }
    final ExpertQuestion? q = desk.question(id);
    if (q == null) return _Gone(onRefresh: store.refreshExpertDesk);
    if (!q.isOpen) return _Answered(question: q, me: desk.me);
    if (!q.mine) return _Free(question: q);
    return _Editor(key: ValueKey<String>(q.id), question: q, desk: desk);
  }
}

/// Opened from a notification there is no page behind this one, so the arrow
/// leads to the questions.
AppBar _bar(BuildContext context, String title, {VoidCallback? onBack}) => AppBar(
      title: Text(title),
      leading: context.canPop() && onBack == null
          ? null
          : IconButton(
              key: const Key('desk_back'),
              tooltip: tr('Back'),
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: onBack ?? () => context.go(AppRoutes.expertHome),
            ),
    );

class _Gone extends StatelessWidget {
  const _Gone({required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppTheme.paper,
        appBar: _bar(context, tr('Question')),
        body: RefreshIndicator(
          onRefresh: onRefresh,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: <Widget>[
              QaEmpty(
                icon: Icons.how_to_reg_outlined,
                text: tr('This question is not open any more. Someone else may have answered it.'),
              ),
              OutlinedButton(onPressed: () => context.go(AppRoutes.expertHome), child: Text(tr('See your questions'))),
            ],
          ),
        ),
      );
}

/// The question, on a dark card, over the place to answer it.
class _QuestionCard extends StatelessWidget {
  const _QuestionCard(this.question);

  final ExpertQuestion question;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: AppTheme.brandWash, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          QuestionLine(
            question,
            trailing: question.mine ? timeLeft(question.dueAt) : qaAgo(question.askedAt),
            trailingColor: AppTheme.moonlight,
            showPrivate: false,
          ),
          const SizedBox(height: 12),
          SelectableText(question.text, style: AppTheme.ts(16.5, FontWeight.w700, color: Colors.white, height: 1.45)),
          if (!question.public) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                const Icon(Icons.lock_outline_rounded, size: 15, color: AppTheme.moonlight),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(tr('Private. Only the person who asked will read your answer.'),
                      style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.moonlight, height: 1.4)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Nobody took it yet: read it first, then decide.
class _Free extends StatefulWidget {
  const _Free({required this.question});

  final ExpertQuestion question;

  @override
  State<_Free> createState() => _FreeState();
}

class _FreeState extends State<_Free> {
  bool _busy = false;

  Future<void> _take() async {
    setState(() => _busy = true);
    try {
      await context.read<AppStore>().claimQuestion(widget.question.id);
    } on Object catch (e) {
      if (mounted) showAppSnack(context, qaFailure(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: _bar(context, tr('Question')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: <Widget>[
          _QuestionCard(widget.question),
          const SizedBox(height: 14),
          DeskNote(tr('Once you take it, nobody else can answer it for 3 days.'), icon: Icons.schedule_rounded),
          const SizedBox(height: 18),
          PrimaryButton(
            key: const Key('desk_take'),
            label: 'Answer this question',
            icon: Icons.edit_outlined,
            progress: _busy,
            onPressed: () => unawaited(_take()),
          ),
        ],
      ),
    );
  }
}

/// An answer they gave, as members read it, and where it is now.
class _Answered extends StatelessWidget {
  const _Answered({required this.question, required this.me});

  final ExpertQuestion question;
  final QaExpert me;

  @override
  Widget build(BuildContext context) {
    final QaAnswer? a = question.answer;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: _bar(context, tr('Your answer')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: <Widget>[
          DeskNote(
            switch (question.status) {
              QaStatus.published => question.public
                  ? tr('Published. Members can read it.')
                  : tr('Published. Only the person who asked can read it.'),
              QaStatus.removed => tr('Our team took this answer down. Write to them if you want to know more.'),
              _ => tr('Our team is reading it. We will tell you when it is published.'),
            },
            key: const Key('desk_answer_state'),
            icon: question.status == QaStatus.published ? Icons.check_circle_outline_rounded : Icons.schedule_rounded,
            warn: question.status != QaStatus.published,
          ),
          const SizedBox(height: 12),
          if (a != null) _AsSeen(question: question, me: me, body: a.body, references: a.references),
          if (question.status == QaStatus.removed) ...<Widget>[
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: () => unawaited(context.push(AppRoutes.support)),
              child: Text(tr('Write to our team')),
            ),
          ],
        ],
      ),
    );
  }
}

/// The answer exactly as members read it.
class _AsSeen extends StatelessWidget {
  const _AsSeen({required this.question, required this.me, required this.body, required this.references});

  final ExpertQuestion question;
  final QaExpert me;
  final String body;
  final List<QaReference> references;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppCard(
          radius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Wrap(spacing: 8, runSpacing: 6, children: <Widget>[
                QaPill(categoryName(question.category)),
                QaPill(madhabName(question.madhab)),
              ]),
              const SizedBox(height: 12),
              Text(question.text, style: AppTheme.ts(16.5, FontWeight.w800, color: AppTheme.slate900, height: 1.4)),
              const Divider(height: 28, color: AppTheme.slate200),
              Row(
                children: <Widget>[
                  PersonCircle(name: me.name, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        VerifiedName(me.fullName),
                        Text(expertRole(me.madhab), style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate500)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SelectableText(body, style: AppTheme.ts(14.5, FontWeight.w500, color: AppTheme.slate800, height: 1.55)),
            ],
          ),
        ),
        if (references.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          Text(tr('References'), style: AppTheme.ts(14, FontWeight.w800, color: AppTheme.slate900)),
          const SizedBox(height: 8),
          QaReferenceList(references),
        ],
        const SizedBox(height: 14),
        QaAnswerNote(madhab: me.madhab),
      ],
    );
  }
}

/// One reference being written.
class _Row {
  _Row(QaReference r)
      : type = r.type,
        source = TextEditingController(text: r.source),
        detail = TextEditingController(text: r.detail);

  String type;
  final TextEditingController source;
  final TextEditingController detail;

  QaReference get value => QaReference(type: type, source: source.text, detail: detail.text);

  void dispose() {
    source.dispose();
    detail.dispose();
  }
}

/// Writing the answer, then seeing it as members will before it is sent.
/// Every word is kept on the phone until then.
class _Editor extends StatefulWidget {
  const _Editor({super.key, required this.question, required this.desk});

  final ExpertQuestion question;
  final ExpertDesk desk;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late final AppStore _store = context.read<AppStore>();
  late final String _uid = _store.uid;
  late final TextEditingController _body;
  late final List<_Row> _rows;
  late final AppLifecycleListener _lifecycle;
  Timer? _saving;

  /// Something is written that is not on the phone yet.
  bool _unsaved = false;
  bool _kept = false;
  bool _preview = false;
  bool _busy = false;
  bool _sent = false;
  String? _problem;

  ExpertKind get _kind => widget.desk.me.kind;
  List<QaReference> get _references => <QaReference>[for (final _Row r in _rows) r.value];

  @override
  void initState() {
    super.initState();
    // Their own words on this phone first, then what the team sent back.
    final AnswerDraft? kept = AnswerDraft.read(_store.prefs, _uid, widget.question.id);
    _kept = kept != null;
    _body = TextEditingController(text: kept?.body ?? widget.question.draftBody);
    final List<QaReference> refs = kept?.references ?? widget.question.draftReferences;
    // Always one row to write in, so what is asked shows at once.
    _rows = <_Row>[
      for (final QaReference r in refs.isEmpty ? <QaReference>[_emptyReference] : refs) _Row(r),
    ];
    _lifecycle = AppLifecycleListener(onHide: _keep);
  }

  QaReference get _emptyReference => QaReference(type: referenceTypesOf(_kind).first, source: '', detail: '');

  @override
  void dispose() {
    _keep();
    _saving?.cancel();
    _lifecycle.dispose();
    _body.dispose();
    for (final _Row r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _changed() {
    _unsaved = true;
    _saving?.cancel();
    _saving = Timer(const Duration(milliseconds: 500), () {
      _keep();
      if (mounted) setState(() => _kept = true);
    });
    setState(() => _problem = null);
  }

  void _keep() {
    if (!_unsaved || _sent) return;
    _unsaved = false;
    unawaited(AnswerDraft(_body.text, _references).save(_store.prefs, _uid, widget.question.id));
  }

  void _look() {
    final String? problem = answerProblem(_body.text, _references, _kind);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _preview = true);
  }

  Future<void> _send() async {
    if (_busy) return;
    setState(() => _busy = true);
    // Kept in hand: the page goes away when the question leaves the desk.
    final GoRouter router = GoRouter.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    _keep();
    try {
      final bool published = await _store.answerQuestion(widget.question.id, _body.text.trim(), cleanReferences(_references));
      _sent = true;
      await AnswerDraft.forget(_store.prefs, _uid, widget.question.id);
      router.go(AppRoutes.expertAnswers);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(published
              ? tr('Sent. JazakAllah khair.')
              : tr('Sent. Our team reads it first, and we will tell you.')),
        ));
    } on Object catch (e) {
      if (mounted) showAppSnack(context, qaFailure(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave() async {
    if (_busy) return;
    setState(() => _busy = true);
    final GoRouter router = GoRouter.of(context);
    _keep();
    try {
      await _store.claimQuestion(widget.question.id, release: true);
      router.go(AppRoutes.expertHome);
    } on Object catch (e) {
      if (mounted) showAppSnack(context, qaFailure(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_preview,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop && _preview) setState(() => _preview = false);
      },
      child: _preview ? _seen(context) : _write(context),
    );
  }

  Widget _seen(BuildContext context) => Scaffold(
        backgroundColor: AppTheme.paper,
        appBar: _bar(context, tr('How members will see it'), onBack: () => setState(() => _preview = false)),
        body: ListView(
          key: const Key('desk_preview'),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          children: <Widget>[
            if (!widget.desk.trusted) ...<Widget>[
              DeskNote(
                tr('Our team reads it first, then members see it. We will tell you.'),
                icon: Icons.schedule_rounded,
                warn: true,
              ),
              const SizedBox(height: 12),
            ],
            _AsSeen(
              question: widget.question,
              me: widget.desk.me,
              body: _body.text.trim(),
              references: cleanReferences(_references),
            ),
          ],
        ),
        bottomNavigationBar: _Foot(children: <Widget>[
          PrimaryButton(key: const Key('desk_send'), label: 'Send', progress: _busy, onPressed: () => unawaited(_send())),
          const SizedBox(height: 10),
          OutlinedButton(
            key: const Key('desk_change'),
            style: deskOutlined,
            onPressed: _busy ? null : () => setState(() => _preview = false),
            child: Text(tr('Make changes')),
          ),
        ]),
      );

  Widget _write(BuildContext context) {
    final int length = _body.text.trim().length;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: _bar(context, tr('Write your answer')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: <Widget>[
          _QuestionCard(widget.question),
          if (widget.question.returnNote.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            DeskNote(
              trArgs('Our team wrote: {note}', <String, Object>{'note': widget.question.returnNote}),
              key: const Key('desk_note'),
              icon: Icons.reply_rounded,
              warn: true,
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(child: Text(tr('Your answer'), style: AppTheme.ts(15.5, FontWeight.w800, color: AppTheme.slate900))),
              Text('$length / $answerMax',
                  style: AppTheme.ts(12.5, FontWeight.w600, color: length > answerMax ? AppTheme.danger : AppTheme.slate500)),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('desk_body'),
            controller: _body,
            minLines: 7,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            style: AppTheme.ts(15, FontWeight.w500, color: AppTheme.slate900, height: 1.5),
            decoration: _field(tr('Write in simple words, in the language of the question.')),
            onChanged: (_) => _changed(),
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(tr('References'), style: AppTheme.ts(15.5, FontWeight.w800, color: AppTheme.slate900)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(_kind == ExpertKind.advisor ? tr('if you have one') : tr('at least one'),
                    style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500)),
              ),
            ],
          ),
          for (final (int i, _Row row) in _rows.indexed) ...<Widget>[const SizedBox(height: 10), _reference(i, row)],
          if (_rows.length < answerReferencesMax) ...<Widget>[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('desk_add_reference'),
              style: deskOutlined,
              onPressed: () {
                _rows.add(_Row(_emptyReference));
                _changed();
              },
              icon: const Icon(Icons.add_rounded, size: 20),
              label: Text(tr('Add another reference')),
            ),
          ],
          const SizedBox(height: 14),
          DeskNote(deskReminder(_kind), icon: deskReminderIcon(_kind)),
          const SizedBox(height: 14),
          Center(
            child: TextButton(
              key: const Key('desk_leave'),
              onPressed: _busy ? null : () => unawaited(_leave()),
              child: Text(tr('Leave it for someone else')),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _Foot(children: <Widget>[
        if (_problem != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(tr(_problem!),
                key: const Key('desk_problem'),
                textAlign: TextAlign.center,
                style: AppTheme.ts(13, FontWeight.w700, color: AppTheme.danger, height: 1.35)),
          )
        else if (_kept)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const Icon(Icons.check_circle_outline_rounded, size: 16, color: AppTheme.brand),
                const SizedBox(width: 6),
                Text(tr('Saved on this phone'), style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate600)),
              ],
            ),
          ),
        PrimaryButton(key: const Key('desk_look'), label: 'See it, then send', onPressed: _busy ? null : _look),
      ]),
    );
  }

  Widget _reference(int i, _Row row) {
    final _Words words = _words(row.type);
    Widget box(String label, String example, TextEditingController c, String key) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: AppTheme.ts(12.5, FontWeight.w700, color: AppTheme.slate700)),
            const SizedBox(height: 5),
            TextField(
              key: Key('${key}_$i'),
              controller: c,
              style: AppTheme.ts(14.5, FontWeight.w600, color: AppTheme.slate900),
              decoration: _field(example),
              onChanged: (_) => _changed(),
            ),
          ],
        );
    return AppCard(
      radius: 20,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: <Widget>[
                    for (final String t in referenceTypesOf(_kind))
                      ChoiceChip(
                        key: Key('reference_${i}_$t'),
                        label: Text(tr(qaReferenceLabels[t]!)),
                        labelStyle: AppTheme.ts(13, FontWeight.w700, color: t == row.type ? AppTheme.goldDeep : AppTheme.slate700),
                        selected: t == row.type,
                        showCheckmark: false,
                        backgroundColor: Colors.white,
                        selectedColor: AppTheme.brandSoft,
                        side: BorderSide(color: t == row.type ? AppTheme.brand : AppTheme.slate300),
                        shape: const StadiumBorder(),
                        onSelected: (_) {
                          row.type = t;
                          _changed();
                        },
                      ),
                  ],
                ),
              ),
              if (_rows.length > 1)
                IconButton(
                  key: Key('reference_remove_$i'),
                  tooltip: tr('Remove'),
                  onPressed: () {
                    // The boxes let go of the text before it is disposed.
                    final _Row gone = _rows.removeAt(i);
                    WidgetsBinding.instance.addPostFrameCallback((_) => gone.dispose());
                    _changed();
                  },
                  icon: const Icon(Icons.close_rounded, size: 20, color: AppTheme.slate500),
                ),
            ],
          ),
          const SizedBox(height: 12),
          box(words.source, words.sourceEg, row.source, 'reference_source'),
          const SizedBox(height: 10),
          box(words.detail, words.detailEg, row.detail, 'reference_detail'),
        ],
      ),
    );
  }

  static InputDecoration _field(String hint) => InputDecoration(
        hintText: hint,
        hintMaxLines: 3,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppTheme.slate300)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppTheme.slate300)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppTheme.brand, width: 1.6)),
      );
}

typedef _Words = ({String source, String sourceEg, String detail, String detailEg});

/// What goes in the two boxes of each kind of reference, with an example.
_Words _words(String type) => switch (type) {
      'quran' => (source: tr('Surah'), sourceEg: 'An-Nisa', detail: tr('Ayah'), detailEg: '4:4'),
      'hadith' => (source: tr('Collection'), sourceEg: 'Sahih Bukhari', detail: tr('Number and grade'), detailEg: '5090, Sahih'),
      'fatwa' => (source: tr('Darul Ifta'), sourceEg: 'Darul Uloom Deoband', detail: tr('Fatwa number'), detailEg: '12345'),
      'law' => (
          source: tr('Act or case'),
          sourceEg: 'Special Marriage Act, 1954',
          detail: tr('Section, or court and year'),
          detailEg: 'Section 15',
        ),
      _ => (source: tr('Book'), sourceEg: 'Al-Hidayah', detail: tr('Volume and page'), detailEg: 'Vol 1, p. 190'),
    };

/// The buttons, always in reach at the bottom.
class _Foot extends StatelessWidget {
  const _Foot({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppTheme.slate200)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ),
      );
}
