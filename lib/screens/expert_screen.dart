// The page of one expert: a cover with their name, then a card each for what
// the team checked, about, experience, education, details, and their answers.
//
// An advocate may not advertise, so a lawyer's page has no count of answers, no
// career, no rating and no way to hire them.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../models/qa.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';
import '../widgets/expert_parts.dart';
import '../widgets/load_states.dart';
import '../widgets/qa_parts.dart';
import '../widgets/tab_bar_inset.dart';

class ExpertScreen extends StatefulWidget {
  const ExpertScreen({super.key, required this.id});

  final String id;

  @override
  State<ExpertScreen> createState() => _ExpertScreenState();
}

class _ExpertScreenState extends State<ExpertScreen> {
  QaExpert? _expert;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final QaExpert expert = await context.read<AppStore>().qaExpert(widget.id);
      if (mounted) setState(() => _expert = expert);
    } on Object catch (e) {
      if (mounted) setState(() => _error = qaFailure(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final QaExpert? e = _expert;
    if (e == null) {
      return Scaffold(
        backgroundColor: AppTheme.paper,
        appBar: AppBar(),
        body: _error == null ? const AppSkeleton(rows: 4) : ErrorState(message: _error!, onRetry: _load),
      );
    }
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(
        backgroundColor: AppTheme.night,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        systemOverlayStyle: SystemUiOverlayStyle.light,
        surfaceTintColor: Colors.transparent,
      ),
      body: ListView(
        padding: EdgeInsets.only(bottom: 32 + tabBarInset(context)),
        children: <Widget>[
          _Header(
            expert: e,
            onAsk: () => context.push(
              Uri(path: AppRoutes.qaAsk, queryParameters: <String, String>{'madhab': e.madhab}).toString(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _checked(e),
                if (e.about.isNotEmpty)
                  ExpertSection(
                    title: tr('About'),
                    child: Text(e.about, style: AppTheme.ts(14, FontWeight.w500, color: AppTheme.slate700, height: 1.55)),
                  ),
                if (e.work.isNotEmpty)
                  ExpertSection(
                    key: const Key('expert_work'),
                    title: tr('Experience'),
                    child: ExpertWorkSteps(e.work),
                  ),
                if (e.studies.isNotEmpty)
                  ExpertSection(
                    key: const Key('expert_studies'),
                    title: tr('Education'),
                    child: ExpertStudySteps(e.studies),
                  ),
                _facts(e),
                const SizedBox(height: 26),
                Text(tr('Latest answers'), style: AppTheme.ts(18, FontWeight.w800, color: AppTheme.slate900)),
                const SizedBox(height: 12),
                if (e.answers.isEmpty)
                  QaEmpty(icon: Icons.forum_outlined, text: tr('No public answers yet.'))
                else
                  QaPostList(items: e.answers, onOpen: (QaItem q) => context.push(AppRoutes.qaItem(q.id))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// What "verified" means, said plainly.
  Widget _checked(QaExpert e) => Container(
        key: const Key('expert_checked'),
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppTheme.brandSoft, borderRadius: BorderRadius.circular(18)),
        child: Row(
          children: <Widget>[
            const Icon(Icons.verified_user_outlined, color: AppTheme.brand),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                switch (e.kind) {
                  ExpertKind.legal => tr('Our team checked their Bar Council enrolment before they could answer.'),
                  ExpertKind.scholar => tr('Our team checked who they are and where they studied before they could answer.'),
                  ExpertKind.advisor => tr('Our team checked who they are and what they studied before they could answer.'),
                },
                style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.goldDeep, height: 1.4),
              ),
            ),
          ],
        ),
      );

  Widget _facts(QaExpert e) {
    final List<(IconData, String, String)> rows = <(IconData, String, String)>[
      if (e.studies.isEmpty && e.institution.isNotEmpty) (Icons.school_outlined, tr('Studied at'), e.institution),
      if (e.enrolment.isNotEmpty) (Icons.badge_outlined, tr('Enrolment number'), e.enrolment),
      if (e.barCouncil.isNotEmpty) (Icons.account_balance_outlined, tr('Bar council'), e.barCouncil),
      if ((e.answered ?? 0) > 0) (Icons.question_answer_outlined, tr('Questions answered'), '${e.answered}'),
      if (e.since != null) (Icons.event_outlined, tr('On Nikah since'), AppStore.fmtDate(e.since!)),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return ExpertSection(
      title: tr('Details'),
      child: Column(
        children: <Widget>[
          for (int i = 0; i < rows.length; i++) ...<Widget>[
            if (i > 0) const Divider(height: 1, color: AppTheme.slate200),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(rows[i].$1, size: 20, color: AppTheme.brand),
                  const SizedBox(width: 12),
                  Expanded(child: Text(rows[i].$2, style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate600))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(rows[i].$3,
                        textAlign: TextAlign.end, style: AppTheme.ts(13, FontWeight.w700, color: AppTheme.slate900, height: 1.35)),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The cover, the picture standing on its edge, then who they are and the one
/// thing to do here.
class _Header extends StatelessWidget {
  const _Header({required this.expert, required this.onAsk});

  final QaExpert expert;
  final VoidCallback onAsk;

  @override
  Widget build(BuildContext context) {
    final QaExpert e = expert;
    // Where they are now, as they would say it: "Imam, Jama Masjid".
    final ExpertWork? now = e.work.where((ExpertWork w) => w.to == null).firstOrNull;
    final String under = <String>[
      if (e.city.isNotEmpty) e.city,
      if (e.languages.isNotEmpty) e.languages.map((String l) => tr(l)).join(', '),
    ].join(' · ');
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppTheme.slate200)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ExpertCover(name: e.name),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(e.fullName,
                          key: const Key('expert_name'), style: AppTheme.serif(26, color: AppTheme.night, height: 1.2)),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.verified_rounded, size: 21, color: AppTheme.brand),
                  ],
                ),
                const SizedBox(height: 4),
                Text(expertRole(e.madhab), style: AppTheme.ts(15, FontWeight.w700, color: AppTheme.brand, height: 1.35)),
                if (now != null)
                  Text('${now.role}, ${now.place}',
                      style: AppTheme.ts(14, FontWeight.w500, color: AppTheme.slate800, height: 1.45)),
                if (under.isNotEmpty)
                  Text(under, style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate500, height: 1.5)),
                const SizedBox(height: 14),
                PrimaryButton(
                  key: const Key('expert_ask'),
                  label: e.kind == ExpertKind.legal ? tr('Ask a legal question') : tr('Ask a question'),
                  icon: Icons.edit_rounded,
                  onPressed: onAsk,
                ),
                const SizedBox(height: 8),
                Text(
                  switch (e.kind) {
                    ExpertKind.legal =>
                      tr('Answers here are general information, not legal advice. Our team chooses who answers.'),
                    ExpertKind.advisor =>
                      tr('Answers here are general guidance, not counselling or treatment. Our team chooses who answers.'),
                    ExpertKind.scholar => trArgs('Any verified {madhab} scholar may answer. You cannot choose one by name.',
                        <String, Object>{'madhab': madhabName(e.madhab)}),
                  },
                  style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500, height: 1.45),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
