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
import '../../widgets/app_card.dart';
import '../../widgets/app_snacks.dart';
import '../../widgets/frames.dart';
import '../../widgets/qa_parts.dart';
import '../../widgets/tab_bar_inset.dart';
import 'desk_parts.dart';

/// The first page of the desk: what the team sent back, what they are
/// writing, then the new questions, the longest wait first.
class ExpertQuestionsScreen extends StatefulWidget {
  const ExpertQuestionsScreen({super.key});

  @override
  State<ExpertQuestionsScreen> createState() => _ExpertQuestionsScreenState();
}

class _ExpertQuestionsScreenState extends State<ExpertQuestionsScreen> {
  /// The question being taken now.
  String? _taking;

  Future<void> _take(ExpertQuestion q) async {
    if (_taking != null) return;
    setState(() => _taking = q.id);
    try {
      await context.read<AppStore>().claimQuestion(q.id);
      if (mounted) unawaited(context.push(AppRoutes.expertQuestion(q.id)));
    } on Object catch (e) {
      if (mounted) showAppSnack(context, qaFailure(e));
    } finally {
      if (mounted) setState(() => _taking = null);
    }
  }

  void _open(ExpertQuestion q) => unawaited(context.push(AppRoutes.expertQuestion(q.id)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: DeskLoader(
        builder: (BuildContext context, AppStore store, ExpertDesk desk) => SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: store.refreshExpertDesk,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + tabBarInset(context)),
              children: <Widget>[
                _Hello(me: desk.me, unread: store.unreadNotificationCount),
                const SizedBox(height: 16),
                _Waiting(desk),
                if (desk.me.kind != ExpertKind.scholar) ...<Widget>[
                  const SizedBox(height: 12),
                  DeskNote(deskReminder(desk.me.kind), icon: deskReminderIcon(desk.me.kind)),
                ],
                for (final ExpertQuestion q in desk.returned) ...<Widget>[const SizedBox(height: 12), _Returned(q, onOpen: () => _open(q))],
                for (final ExpertQuestion q in desk.writing) ...<Widget>[const SizedBox(height: 12), _Writing(q, onOpen: () => _open(q))],
                if (desk.fresh.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 22),
                  Row(
                    children: <Widget>[
                      Text(tr('New questions'), style: AppTheme.ts(16.5, FontWeight.w800, color: AppTheme.slate900)),
                      const SizedBox(width: 8),
                      Text('${desk.fresh.length}', style: AppTheme.ts(14, FontWeight.w800, color: AppTheme.brand)),
                    ],
                  ),
                  for (final ExpertQuestion q in desk.fresh) ...<Widget>[
                    const SizedBox(height: 12),
                    _Fresh(q, busy: _taking == q.id, onAnswer: () => unawaited(_take(q))),
                  ],
                ],
                if (desk.open.isEmpty)
                  QaEmpty(
                    icon: Icons.inbox_outlined,
                    text: tr('New questions come here after our team reads them. We will tell you when one is here.'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Who is at the desk, and the bell.
class _Hello extends StatelessWidget {
  const _Hello({required this.me, required this.unread});

  final QaExpert me;
  final int unread;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        PersonCircle(name: me.name, size: 50),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(tr('Assalamu alaikum'), style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate600)),
              Text(
                me.fullName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.ts(18, FontWeight.w800, color: AppTheme.slate900, height: 1.3),
              ),
              Text(deskRole(me), style: AppTheme.ts(12.5, FontWeight.w700, color: AppTheme.brand)),
            ],
          ),
        ),
        IconButton(
          key: const Key('desk_bell'),
          tooltip: tr('Notifications'),
          style: IconButton.styleFrom(
            backgroundColor: Colors.white,
            side: const BorderSide(color: AppTheme.slate200),
            minimumSize: const Size(46, 46),
          ),
          onPressed: () => AppNav.pushOnce(GoRouter.of(context), AppRoutes.notifications),
          icon: Badge(
            isLabelVisible: unread > 0,
            backgroundColor: AppTheme.danger,
            smallSize: 9,
            child: const Icon(Icons.notifications_none_rounded, color: AppTheme.night),
          ),
        ),
      ],
    );
  }
}

/// How many wait, in large, on a dark card.
class _Waiting extends StatelessWidget {
  const _Waiting(this.desk);

  final ExpertDesk desk;

  @override
  Widget build(BuildContext context) {
    final int n = desk.open.length;
    final String words = n == 0
        ? tr('No question is waiting')
        : switch (desk.me.kind) {
            ExpertKind.scholar => n == 1 ? tr('question is waiting for you') : tr('questions are waiting for you'),
            ExpertKind.legal => n == 1 ? tr('legal question is waiting for you') : tr('legal questions are waiting for you'),
            ExpertKind.advisor => n == 1 ? tr('person wants your advice') : tr('people want your advice'),
          };
    final String under = n == 0 ? tr('You have answered everything, ma sha Allah.') : waitedSince(desk.open.first.askedAt);
    return Semantics(
      container: true,
      child: Container(
        key: const Key('desk_waiting'),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        decoration: BoxDecoration(gradient: AppTheme.brandWash, borderRadius: BorderRadius.circular(22)),
        child: Row(
          children: <Widget>[
            if (n == 0)
              const Icon(Icons.check_circle_outline_rounded, size: 40, color: AppTheme.moonlight)
            else
              Text('$n', style: AppTheme.serif(46, color: AppTheme.moonlight, height: 1)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(words, style: AppTheme.ts(15.5, FontWeight.w800, color: Colors.white, height: 1.3)),
                  if (under.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(under, style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.moonlight, height: 1.4)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

TextStyle get _questionStyle => AppTheme.ts(15, FontWeight.w700, color: AppTheme.slate900, height: 1.4);

/// Sent back by the team, with their note.
class _Returned extends StatelessWidget {
  const _Returned(this.question, {required this.onOpen});

  final ExpertQuestion question;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('desk_returned_${question.id}'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.warningBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.warning.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.reply_rounded, size: 19, color: AppTheme.warning),
              const SizedBox(width: 8),
              Expanded(child: Text(tr('Sent back by our team'), style: AppTheme.ts(13.5, FontWeight.w800, color: AppTheme.warning))),
              Text(timeLeft(question.dueAt), style: AppTheme.ts(12, FontWeight.w700, color: AppTheme.warning)),
            ],
          ),
          const SizedBox(height: 10),
          Text(question.text, maxLines: 3, overflow: TextOverflow.ellipsis, style: _questionStyle),
          const SizedBox(height: 6),
          Text('“${question.returnNote}”', style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.slate700, height: 1.45)),
          const SizedBox(height: 13),
          FilledButton(
            key: Key('desk_fix_${question.id}'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
            onPressed: onOpen,
            child: Text(tr('Correct it and send')),
          ),
        ],
      ),
    );
  }
}

/// Taken, and not sent yet.
class _Writing extends StatelessWidget {
  const _Writing(this.question, {required this.onOpen});

  final ExpertQuestion question;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: Key('desk_writing_${question.id}'),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.edit_outlined, size: 18, color: AppTheme.brand),
              const SizedBox(width: 8),
              Expanded(child: Text(tr('You are writing this'), style: AppTheme.ts(13.5, FontWeight.w800, color: AppTheme.goldDeep))),
              Text(timeLeft(question.dueAt), style: AppTheme.ts(12, FontWeight.w700, color: AppTheme.slate600)),
            ],
          ),
          const SizedBox(height: 10),
          Text(question.text, maxLines: 3, overflow: TextOverflow.ellipsis, style: _questionStyle),
          const SizedBox(height: 13),
          OutlinedButton(
            key: Key('desk_continue_${question.id}'),
            style: deskOutlined,
            onPressed: onOpen,
            child: Text(tr('Continue writing')),
          ),
        ],
      ),
    );
  }
}

/// A new question, not taken by anyone.
class _Fresh extends StatelessWidget {
  const _Fresh(this.question, {required this.busy, required this.onAnswer});

  final ExpertQuestion question;
  final bool busy;
  final VoidCallback onAnswer;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: Key('desk_new_${question.id}'),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          QuestionLine(question, trailing: qaAgo(question.askedAt)),
          const SizedBox(height: 11),
          // Read in full before taking it.
          Text(question.text, style: _questionStyle),
          const SizedBox(height: 13),
          OutlinedButton.icon(
            key: Key('desk_answer_${question.id}'),
            style: deskOutlined,
            onPressed: busy ? null : onAnswer,
            icon: busy
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2.2))
                : const Icon(Icons.edit_outlined, size: 18),
            label: Text(tr('Answer')),
          ),
        ],
      ),
    );
  }
}

