import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app_router.dart';
import '../../l10n/app_strings.dart';
import '../../models/expert_desk.dart';
import '../../models/qa.dart';
import '../../providers/app_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_card.dart';
import '../../widgets/qa_parts.dart';
import '../../widgets/tab_bar_inset.dart';
import 'desk_parts.dart';

enum _Show { all, team, published }

/// Everything they answered, the newest first, and where each answer is now.
class ExpertAnswersScreen extends StatefulWidget {
  const ExpertAnswersScreen({super.key});

  @override
  State<ExpertAnswersScreen> createState() => _ExpertAnswersScreenState();
}

class _ExpertAnswersScreenState extends State<ExpertAnswersScreen> {
  _Show _show = _Show.all;

  bool _fits(ExpertQuestion q) => switch (_show) {
        _Show.all => true,
        _Show.team => q.status == QaStatus.answered,
        _Show.published => q.status == QaStatus.published,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: DeskLoader(
        builder: (BuildContext context, AppStore store, ExpertDesk desk) {
          final List<ExpertQuestion> items = desk.answered.where(_fits).toList();
          return SafeArea(
            bottom: false,
            child: RefreshIndicator(
              onRefresh: store.refreshExpertDesk,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(16, 18, 16, 24 + tabBarInset(context)),
                children: <Widget>[
                  Text(tr('My answers'), style: AppTheme.serif(30, color: AppTheme.night)),
                  const SizedBox(height: 14),
                  _Tabs(show: _show, onChanged: (_Show s) => setState(() => _show = s)),
                  for (final ExpertQuestion q in items) ...<Widget>[
                    const SizedBox(height: 12),
                    _AnswerCard(q, kind: desk.me.kind),
                  ],
                  if (items.isEmpty)
                    QaEmpty(
                      icon: Icons.question_answer_outlined,
                      text: switch (_show) {
                        _Show.all => tr('You have not answered a question yet.'),
                        _Show.team => tr('No answer is with our team now.'),
                        _Show.published => tr('Nothing is published yet.'),
                      },
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.show, required this.onChanged});

  final _Show show;
  final ValueChanged<_Show> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: Row(
        children: <Widget>[
          for (final (_Show s, String label) in <(_Show, String)>[
            (_Show.all, tr('All')),
            (_Show.team, tr('With our team')),
            (_Show.published, tr('Published')),
          ])
            Expanded(
              child: Semantics(
                button: true,
                selected: s == show,
                child: InkWell(
                  key: Key('answers_${s.name}'),
                  borderRadius: BorderRadius.circular(99),
                  onTap: () => onChanged(s),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: s == show ? AppTheme.night : Colors.transparent,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    // A little smaller rather than cut, with large text.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        style: AppTheme.ts(13, FontWeight.w700, color: s == show ? Colors.white : AppTheme.slate600),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The state of an answer, in a word and a colour.
({String word, Color color}) answerState(ExpertQuestion q) => switch (q.status) {
      QaStatus.published => (word: q.public ? tr('Published') : tr('Private answer'), color: AppTheme.goldDeep),
      QaStatus.removed => (word: tr('Taken down'), color: AppTheme.danger),
      _ => (word: tr('Our team is reading it'), color: AppTheme.warning),
    };

class _AnswerCard extends StatelessWidget {
  const _AnswerCard(this.question, {required this.kind});

  final ExpertQuestion question;
  final ExpertKind kind;

  @override
  Widget build(BuildContext context) {
    final ExpertQuestion q = question;
    final ({String word, Color color}) state = answerState(q);
    final (IconData, String) line = switch (q.status) {
      QaStatus.published when !q.public => (Icons.lock_outline_rounded, tr('Only the person who asked can read it')),
      // An advocate's work is not counted.
      QaStatus.published when q.helpful > 0 && kind != ExpertKind.legal => (
          Icons.thumb_up_alt_outlined,
          q.helpful == 1 ? tr('Helped 1 person') : trArgs('Helped {n} people', <String, Object>{'n': q.helpful}),
        ),
      QaStatus.removed => (Icons.info_outline_rounded, tr('Members cannot read it now')),
      _ => (Icons.schedule_rounded, trArgs('Sent {when}', <String, Object>{'when': qaAgo(q.answer?.at)})),
    };
    return AppCard(
      key: Key('answer_${q.id}'),
      radius: 20,
      onTap: () => unawaited(context.push(AppRoutes.expertQuestion(q.id))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          QuestionLine(q, trailing: state.word, trailingColor: state.color, showPrivate: false),
          const SizedBox(height: 10),
          Text(
            q.text,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.ts(15, FontWeight.w700, color: AppTheme.slate900, height: 1.4),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Icon(line.$1, size: 16, color: AppTheme.slate500),
              const SizedBox(width: 7),
              Expanded(child: Text(line.$2, style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate600))),
            ],
          ),
        ],
      ),
    );
  }
}
