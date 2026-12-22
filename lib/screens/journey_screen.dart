// The five steps with one match, from the first salam to a decision. One step is
// open at a time and shows the one thing to do next. The first three tick by
// themselves; istikhara and the decision are private (functions/src/journey.ts).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../models/match_profile.dart';
import '../models/nikah_journey.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_snacks.dart';
import '../widgets/chat_limit_sheet.dart';
import '../widgets/empty_state.dart';
import '../widgets/frames.dart';

/// The icon of each step, here and on the cards of the Journey tab.
IconData journeyIcon(JourneyStep step) => switch (step) {
      JourneyStep.talking => Icons.forum_outlined,
      JourneyStep.questions => Icons.quiz_outlined,
      JourneyStep.families => Icons.family_restroom_rounded,
      JourneyStep.istikhara => Icons.nights_stay_outlined,
      JourneyStep.decision => Icons.favorite_rounded,
    };

class JourneyScreen extends StatefulWidget {
  const JourneyScreen({super.key, required this.matchId});

  final String matchId;

  @override
  State<JourneyScreen> createState() => _JourneyScreenState();
}

class _JourneyScreenState extends State<JourneyScreen> {
  /// The step the member opened. Null follows the current one.
  JourneyStep? _open;
  bool _busy = false;

  String get _id => widget.matchId;

  @override
  void initState() {
    super.initState();
    // Answers given in an older build are not marked on the match; reading them marks them here.
    final AppStore store = context.read<AppStore>();
    if (!store.journey(_id).answered) unawaited(store.myAnswers(_id).then((_) {}, onError: (_) {}));
  }

  Future<void> _run(Future<void> Function(AppStore store) call) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await call(context.read<AppStore>());
      if (mounted) setState(() => _open = null);
    } on Object catch (e) {
      if (mounted) {
        showAppSnack(
          context,
          e is BackendException ? e.message : tr('Something went wrong. Please try again.'),
          icon: Icons.warning_amber_rounded,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// A yes may reveal itself at once, so it is asked twice.
  Future<void> _sayYes(MatchProfile match) async {
    final Map<String, Object> name = <String, Object>{'name': match.firstName};
    final bool? sure = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(trArgs('Say yes to {name}?', name)),
        content: Text(trArgs(
          'If {name} has said yes too, you will both be told now. If not, your yes stays private.',
          name,
        )),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('Cancel'))),
          TextButton(
            key: const Key('confirm_yes'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('Yes, go ahead')),
          ),
        ],
      ),
    );
    if (sure == true && mounted) await _run((AppStore s) => s.saveDecision(_id, JourneyDecision.yes));
  }

  Future<void> _end(MatchProfile match) async {
    if (await confirmEndChat(context, match) && mounted) context.go(AppRoutes.homeMatches);
  }

  Widget _main(String key, String label, IconData icon, VoidCallback onPressed) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: PrimaryButton(key: Key(key), label: label, icon: icon, progress: _busy, onPressed: onPressed),
      );

  Widget _quiet(String key, String label, VoidCallback onPressed) => Align(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: 1,
        child: TextButton(
          key: Key(key),
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          onPressed: _busy ? null : onPressed,
          child: Text(label),
        ),
      );

  Widget _text(String text) => Text(text, style: AppTheme.body);

  Widget _private(String text) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Icon(Icons.lock_outline_rounded, size: 15, color: AppTheme.brand),
            const SizedBox(width: 6),
            Expanded(child: Text(text, style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.goldDeep, height: 1.4))),
          ],
        ),
      );

  /// What an open step says, and the one thing to do in it.
  List<Widget> _body(JourneyStep step, NikahJourney j, MatchProfile match) {
    final Map<String, Object> name = <String, Object>{'name': match.firstName};
    final bool done = j.isDone(step);
    void chat() => context.push(AppRoutes.chat(_id));
    void questions() => context.push(AppRoutes.journeyQuestions(_id));
    void meeting() => context.push(AppRoutes.schedule(_id));
    switch (step) {
      case JourneyStep.talking:
        return <Widget>[
          _text(done ? tr('You have both written to each other.') : tr(step.next)),
          if (!done) _main('journey_open_chat', tr('Open the chat'), Icons.chat_bubble_outline_rounded, chat),
        ];
      case JourneyStep.questions:
        if (j.answered) {
          return <Widget>[
            _text(j.theyAnswered
                ? tr('You have both answered. Use the answers to talk, with your families where it helps.')
                : trArgs('Your answers are saved. {name} has not answered yet.', name)),
            _quiet('journey_answers', j.theyAnswered ? tr('See both answers') : tr('See my answers'), questions),
          ];
        }
        return <Widget>[
          _text(j.theyAnswered
              ? trArgs('{name} has answered. You will see the answers after you give yours.', name)
              : tr(step.next)),
          _main('journey_answers', tr('Answer the questions'), Icons.edit_outlined, questions),
        ];
      case JourneyStep.families:
        if (done) {
          return <Widget>[
            _text(tr('Your families have spoken.')),
            if (j.familiesSpoke)
              _quiet('journey_families_undo', tr('Not yet? Undo'),
                  () => _run((AppStore s) => s.markFamiliesSpoke(_id, spoke: false))),
          ];
        }
        final DateTime? at = j.meetingAhead ? j.meetingAt : null;
        return <Widget>[
          _text(at == null
              ? tr(step.next)
              : trArgs('You meet on {date} at {time}. This step is done after that.',
                  <String, Object>{'date': AppStore.fmtDate(at), 'time': AppStore.fmtTime(at)})),
          _main('journey_meeting', at == null ? tr('Plan a family meeting') : tr('See the meeting'),
              Icons.event_outlined, meeting),
          _quiet('journey_families_spoke', tr('Our families have already spoken'),
              () => _run((AppStore s) => s.markFamiliesSpoke(_id))),
        ];
      case JourneyStep.istikhara:
        return <Widget>[
          _text(done ? tr('You have done istikhara.') : tr(step.next)),
          _private(trArgs('Only you can see this. {name} cannot.', name)),
          if (!done)
            _main('journey_istikhara_done', tr('I have done istikhara'), Icons.check_rounded,
                () => _run((AppStore s) => s.saveIstikhara(_id)))
          else
            _quiet('journey_istikhara_undo', tr('Not yet? Undo'),
                () => _run((AppStore s) => s.saveIstikhara(_id, done: false))),
        ];
      case JourneyStep.decision:
        final JourneyDecision? mine = j.note.decision;
        return <Widget>[
          _text(switch (mine) {
            null => tr('Do you want to go ahead with this nikah? Decide with your family.'),
            JourneyDecision.yes => tr('You said yes.'),
            JourneyDecision.no => tr('You said no. You can end the conversation, or keep it open for now.'),
          }),
          _private(switch (mine) {
            null => trArgs('{name} does not see your answer. Only if you both say yes, we tell you both.', name),
            JourneyDecision.yes => trArgs('{name} does not know. If {name} says yes too, we tell you both.', name),
            JourneyDecision.no => trArgs('{name} does not know.', name),
          }),
          if (mine == null) ...<Widget>[
            _main('journey_yes', tr('Yes, I want to go ahead'), Icons.favorite_rounded, () => _sayYes(match)),
            const SizedBox(height: 8),
            PositiveOutlinedButton(
              key: const Key('journey_no'),
              label: tr('No'),
              gold: true,
              onPressed: _busy ? null : () => _run((AppStore s) => s.saveDecision(_id, JourneyDecision.no)),
            ),
          ] else ...<Widget>[
            if (mine == JourneyDecision.no)
              _main('journey_end', tr('End conversation'), Icons.close_rounded, () => _end(match)),
            _quiet('journey_change', tr('Change my answer'), () => _run((AppStore s) => s.saveDecision(_id, null))),
          ],
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.chat, StoreArea.discovery});
    final MatchProfile match = store.profileById(_id);
    final NikahJourney j = store.journey(_id);
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(trArgs('Journey with {name}', <String, Object>{'name': match.firstName}))),
      body: store.chatEnd(_id) != null
          ? EmptyState(
              icon: Icons.route_outlined,
              title: tr('This journey has ended'),
              body: tr('The conversation is not open any more.'),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
              children: <Widget>[
                // Once both said yes there is nothing left to do here.
                if (j.agreed) ...<Widget>[
                  _BothSaidYes(match: match),
                  if (j.answered && j.theyAnswered)
                    Center(
                      child: _quiet('agreed_answers', tr('See both answers'),
                          () => context.push(AppRoutes.journeyQuestions(_id))),
                    ),
                ] else ...<Widget>[
                  _Progress(match: match, journey: j),
                  const SizedBox(height: 18),
                  for (final JourneyStep step in JourneyStep.values)
                    _StepCard(
                      key: Key('journey_${step.name}'),
                      step: step,
                      done: j.isDone(step),
                      current: step == j.current,
                      open: step == (_open ?? j.current),
                      onTap: () => setState(() => _open = step),
                      children: step == (_open ?? j.current) ? _body(step, j, match) : const <Widget>[],
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      tr('This is only a guide. You can open any step, in any order.'),
                      textAlign: TextAlign.center,
                      style: AppTheme.bodySmall,
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

/// Who, and how far.
class _Progress extends StatelessWidget {
  const _Progress({required this.match, required this.journey});

  final MatchProfile match;
  final NikahJourney journey;

  @override
  Widget build(BuildContext context) {
    final int total = JourneyStep.values.length;
    final int done = JourneyStep.values.where(journey.isDone).length;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppTheme.night, borderRadius: BorderRadius.circular(24)),
      child: Row(
        children: <Widget>[
          PersonCircle(
            name: match.name,
            url: match.photosHidden ? '' : match.imageUrl,
            size: 56,
            ring: AppTheme.goldAccent,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(tr(journey.current.title), style: AppTheme.serif(20, color: Colors.white, height: 1.2)),
                const SizedBox(height: 3),
                Text(
                  trArgs('{done} of {total} steps done', <String, Object>{'done': done, 'total': total}),
                  style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.moonlight),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: done / total,
                    minHeight: 6,
                    color: AppTheme.goldAccent,
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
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

/// Shown to both, and only when both said yes.
class _BothSaidYes extends StatelessWidget {
  const _BothSaidYes({required this.match});

  final MatchProfile match;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: const Key('journey_agreed'),
      tween: Tween<double>(begin: 0.92, end: 1),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutBack,
      builder: (_, double scale, Widget? child) => Transform.scale(scale: scale, child: child),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
        decoration: BoxDecoration(gradient: AppTheme.brandWash, borderRadius: BorderRadius.circular(28)),
        child: Column(
          children: <Widget>[
            PersonCircle(
              name: match.name,
              url: match.photosHidden ? '' : match.imageUrl,
              size: 84,
              ring: AppTheme.gold,
              ringWidth: 3,
            ),
            const SizedBox(height: 16),
            Text(tr('Alhamdulillah'), style: AppTheme.serif(32, color: Colors.white, height: 1.15)),
            const SizedBox(height: 6),
            Text(
              trArgs('You and {name} have both said yes.', <String, Object>{'name': match.firstName}),
              textAlign: TextAlign.center,
              style: AppTheme.ts(15.5, FontWeight.w700, color: AppTheme.moonlight, height: 1.4),
            ),
            const SizedBox(height: 14),
            const StarRule(color: AppTheme.gold),
            const SizedBox(height: 14),
            Text(
              tr('Next, let your families settle the date, the mahr and the nikah.'),
              textAlign: TextAlign.center,
              style: AppTheme.ts(13.5, FontWeight.w500, color: Colors.white, height: 1.5),
            ),
            const SizedBox(height: 18),
            PrimaryButton(
              key: const Key('agreed_meeting'),
              label: tr('Plan a family meeting'),
              icon: Icons.event_outlined,
              onPressed: () => context.push(AppRoutes.schedule(match.id)),
            ),
            const SizedBox(height: 8),
            PositiveOutlinedButton(
              key: const Key('agreed_chat'),
              label: tr('Open the chat'),
              icon: Icons.chat_bubble_outline_rounded,
              onPressed: () => context.push(AppRoutes.chat(match.id)),
            ),
          ],
        ),
      ),
    );
  }
}

/// One step. Shut, it is a line; open, it is a card with what to do.
class _StepCard extends StatelessWidget {
  const _StepCard({
    super.key,
    required this.step,
    required this.done,
    required this.current,
    required this.open,
    required this.onTap,
    required this.children,
  });

  final JourneyStep step;
  final bool done;
  final bool current;
  final bool open;
  final VoidCallback onTap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: open ? Colors.white : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: open ? AppTheme.goldAccent : AppTheme.slate200, width: open ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: open ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Semantics(
                        label: done ? tr('Done') : null,
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: done
                                ? AppTheme.goldAccent
                                : current
                                    ? AppTheme.night
                                    : AppTheme.slate100,
                          ),
                          child: Icon(
                            done ? Icons.check_rounded : journeyIcon(step),
                            key: done ? Key('done_${step.name}') : null,
                            size: 18,
                            color: done
                                ? Colors.white
                                : current
                                    ? AppTheme.moonlight
                                    : AppTheme.slate500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          tr(step.title),
                          style: AppTheme.ts(15, FontWeight.w700, color: done || current || open ? AppTheme.night : AppTheme.slate600),
                        ),
                      ),
                      if (!open) const Icon(Icons.expand_more_rounded, color: AppTheme.slate400),
                    ],
                  ),
                  if (open) ...<Widget>[const SizedBox(height: 12), ...children],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
