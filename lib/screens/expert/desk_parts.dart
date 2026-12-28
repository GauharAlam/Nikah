/// Pieces the pages of the expert's desk share.
library;

import 'package:flutter/material.dart';

import '../../l10n/app_strings.dart';
import '../../models/expert_desk.dart';
import '../../models/qa.dart';
import '../../providers/app_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/load_states.dart';
import '../../widgets/qa_parts.dart';

/// Builds [builder] once the desk is loaded. Until then a placeholder, or what
/// went wrong with a way to try again.
class DeskLoader extends StatelessWidget {
  const DeskLoader({super.key, required this.builder});

  final Widget Function(BuildContext context, AppStore store, ExpertDesk desk) builder;

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.expert, StoreArea.inbox, StoreArea.session});
    final ExpertDesk? desk = store.expertDesk;
    if (desk != null) return builder(context, store, desk);
    final String? error = store.expertDeskError;
    return SafeArea(
      child: error == null
          ? const AppSkeleton(rows: 4)
          : Column(
              children: <Widget>[
                Expanded(child: ErrorState(message: tr(error), onRetry: store.refreshExpertDesk)),
                TextButton(key: const Key('desk_sign_out'), onPressed: store.signOut, child: Text(tr('Sign out'))),
                const SizedBox(height: 90),
              ],
            ),
    );
  }
}

/// "Hanafi scholar", "Lawyer" or "Relationship advisor", said to themselves.
String deskRole(QaExpert me) => expertRole(me.madhab);

/// How long a question has waited, in days: people asked, so it is said plainly.
String waitedSince(DateTime? askedAt) {
  if (askedAt == null) return '';
  final int days = DateTime.now().difference(askedAt).inDays;
  return switch (days) {
    <= 0 => tr('The oldest one came today'),
    1 => tr('The oldest one has waited 1 day'),
    _ => trArgs('The oldest one has waited {n} days', <String, Object>{'n': days}),
  };
}

/// How long they still have for a question they took.
String timeLeft(DateTime? dueAt) {
  if (dueAt == null) return '';
  final Duration left = dueAt.difference(DateTime.now());
  if (left.isNegative) return tr('Time is over');
  final int days = (left.inHours / 24).ceil();
  return days <= 1 ? tr('1 day left') : trArgs('{n} days left', <String, Object>{'n': days});
}

/// A calm note on a soft panel. [warn] is for something that needs care.
class DeskNote extends StatelessWidget {
  const DeskNote(this.text, {super.key, this.icon = Icons.info_outline_rounded, this.warn = false});

  final String text;
  final IconData icon;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final Color ink = warn ? AppTheme.warning : AppTheme.goldDeep;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: warn ? AppTheme.warningBg : AppTheme.brandSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 19, color: ink),
          const SizedBox(width: 11),
          Expanded(child: Text(text, style: AppTheme.ts(13, FontWeight.w600, color: ink, height: 1.45))),
        ],
      ),
    );
  }
}

/// The quieter button of these pages, in green on a light surface.
final ButtonStyle deskOutlined = OutlinedButton.styleFrom(
  foregroundColor: AppTheme.goldDeep,
  minimumSize: const Size.fromHeight(48),
);

/// The topic, whether it is private, and one short word on the right.
class QuestionLine extends StatelessWidget {
  const QuestionLine(this.question, {super.key, this.trailing = '', this.trailingColor = AppTheme.slate500, this.showPrivate = true});

  final ExpertQuestion question;
  final String trailing;
  final Color trailingColor;

  /// Off where the page already says it in full.
  final bool showPrivate;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      // The word on the right goes under the topic when both do not fit.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 6,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(child: QaPill(categoryName(question.category))),
              if (showPrivate && !question.public) ...<Widget>[
                const SizedBox(width: 9),
                const Icon(Icons.lock_outline_rounded, size: 14, color: AppTheme.slate600),
                const SizedBox(width: 3),
                Text(tr('Private'), style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.slate600)),
              ],
            ],
          ),
          if (trailing.isNotEmpty) Text(trailing, style: AppTheme.ts(12.5, FontWeight.w700, color: trailingColor)),
        ],
      ),
    );
  }
}

/// What this kind of expert must keep in mind while answering.
String deskReminder(ExpertKind kind) => switch (kind) {
      ExpertKind.scholar => tr("For someone's own talaq or khula, ask them to meet a local mufti or Darul Qaza."),
      ExpertKind.legal =>
        tr('Explain the law in general. Do not offer your services or give your number: the Bar Council does not allow it.'),
      ExpertKind.advisor =>
        tr("If someone may be in danger, write the women's helpline 181 and the police 112 in your answer."),
    };

IconData deskReminderIcon(ExpertKind kind) =>
    kind == ExpertKind.advisor ? Icons.health_and_safety_outlined : Icons.info_outline_rounded;
