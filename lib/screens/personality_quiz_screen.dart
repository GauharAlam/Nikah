// Personality quiz: eight quick questions, one at a time. The server scores
// the answers; only the result is shown to others, on the profile and in chat.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/personality.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/arch.dart';

/// The quiz page. Opens on the member's result if they took it before.
class PersonalityQuizScreen extends StatefulWidget {
  const PersonalityQuizScreen({super.key});

  @override
  State<PersonalityQuizScreen> createState() => _PersonalityQuizScreenState();
}

enum _Stage { intro, questions, result }

class _PersonalityQuizScreenState extends State<PersonalityQuizScreen> {
  late _Stage _stage;
  Personality? _result;
  final List<int?> _answers = List<int?>.filled(personalityQuestions.length, null);
  int _index = 0;
  bool _saving = false;

  /// Which way the question slides in: forward or back.
  bool _forward = true;

  @override
  void initState() {
    super.initState();
    _result = context.read<AppStore>().personality;
    _stage = _result == null ? _Stage.intro : _Stage.result;
  }

  void _start() => setState(() {
        _answers.fillRange(0, _answers.length, null);
        _index = 0;
        _forward = true;
        _stage = _Stage.questions;
      });

  Future<void> _choose(int answer) async {
    if (_saving) return;
    setState(() => _answers[_index] = answer);
    if (_index < personalityQuestions.length - 1) {
      setState(() {
        _forward = true;
        _index++;
      });
      return;
    }
    setState(() => _saving = true);
    try {
      final Personality result =
          await context.read<AppStore>().savePersonality(<int>[for (final int? a in _answers) a ?? 0]);
      if (!mounted) return;
      setState(() {
        _result = result;
        _stage = _Stage.result;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Your result could not be saved. Please try again.'))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _back() {
    if (_stage == _Stage.questions && _index > 0) {
      setState(() {
        _forward = false;
        _index--;
      });
    } else if (_stage == _Stage.questions) {
      setState(() => _stage = _result == null ? _Stage.intro : _Stage.result);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget body = switch (_stage) {
      _Stage.intro => _Intro(key: const ValueKey<String>('intro'), onStart: _start),
      _Stage.questions => _QuestionPage(
          key: ValueKey<String>('q$_index'),
          index: _index,
          chosen: _answers[_index],
          saving: _saving,
          onChoose: _choose,
        ),
      _Stage.result => _Result(
          key: const ValueKey<String>('result'),
          result: _result!,
          onRetake: _start,
          onDone: () => Navigator.of(context).maybePop(),
        ),
    };
    return PopScope(
      canPop: _stage != _Stage.questions,
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: AppTheme.paper,
        appBar: AppBar(
          title: Text(tr('Personality quiz')),
          leading: IconButton(
            key: const Key('quiz_back'),
            tooltip: tr('Back'),
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _back,
          ),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: <Widget>[
              if (_stage == _Stage.questions) _Progress(index: _index, total: personalityQuestions.length),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (Widget child, Animation<double> animation) {
                    final bool incoming = child.key == body.key;
                    final double from = (_forward == incoming) ? 0.12 : -0.12;
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(begin: Offset(from, 0), end: Offset.zero).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: body,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.index, required this.total});

  final int index;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            trArgs('Question {n} of {total}', <String, Object>{'n': index + 1, 'total': total}),
            key: const Key('quiz_progress_label'),
            style: AppTheme.ts(12.5, FontWeight.w700, color: AppTheme.slate500),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: (index + 1) / total),
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              builder: (_, double v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 7,
                backgroundColor: AppTheme.slate200,
                valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.brand),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({super.key, required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
          decoration: BoxDecoration(gradient: AppTheme.brandWash, borderRadius: BorderRadius.circular(28)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(tr('How do you see the world?'), style: AppTheme.serif(26, color: Colors.white)),
              const SizedBox(height: 6),
              Text(
                tr('8 quick questions about your days, plans and people. Your result shows on your profile and in your chats, so a match can see how you fit together.'),
                style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.moonlight, height: 1.45),
              ),
              const SizedBox(height: 16),
              const StarRule(width: 140),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 2.4,
                children: <Widget>[
                  for (final PersonalityType t in PersonalityType.values)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(t.icon, size: 18, color: AppTheme.goldAccent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              t.label,
                              maxLines: 2,
                              style: AppTheme.ts(12, FontWeight.w700, color: Colors.white, height: 1.2),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: <Widget>[
            const Icon(Icons.lock_outline_rounded, size: 18, color: AppTheme.slate500),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                tr('Your answers stay private. Only the result is shown.'),
                style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        FilledButton(
          key: const Key('quiz_start'),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 52), shape: const StadiumBorder()),
          onPressed: onStart,
          child: Text(tr('Start the quiz')),
        ),
      ],
    );
  }
}

class _QuestionPage extends StatelessWidget {
  const _QuestionPage({
    super.key,
    required this.index,
    required this.chosen,
    required this.saving,
    required this.onChoose,
  });

  final int index;
  final int? chosen;
  final bool saving;
  final ValueChanged<int> onChoose;

  @override
  Widget build(BuildContext context) {
    final PersonalityQuestion q = personalityQuestions[index];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
      children: <Widget>[
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(color: AppTheme.brandSoft, borderRadius: BorderRadius.circular(16)),
          child: Icon(q.icon, color: AppTheme.brand, size: 26),
        ),
        const SizedBox(height: 14),
        Text(tr(q.text), key: const Key('quiz_question'), style: AppTheme.serif(24, color: AppTheme.night, height: 1.25)),
        const SizedBox(height: 18),
        for (int i = 0; i < q.answers.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _AnswerCard(
              key: Key('quiz_answer_$i'),
              text: tr(q.answers[i]),
              selected: chosen == i,
              busy: saving && chosen == i,
              onTap: () => onChoose(i),
            ),
          ),
      ],
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({super.key, required this.text, required this.selected, required this.busy, required this.onTap});

  final String text;
  final bool selected;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: selected ? AppTheme.brandSoft : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: selected ? AppTheme.brand : AppTheme.slate200, width: selected ? 1.6 : 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Row(
              children: <Widget>[
                Expanded(child: Text(text, style: AppTheme.ts(14.5, FontWeight.w600, color: AppTheme.slate800, height: 1.35))),
                const SizedBox(width: 10),
                if (busy)
                  const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                else
                  Icon(
                    selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                    size: 20,
                    color: selected ? AppTheme.brand : AppTheme.slate300,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({super.key, required this.result, required this.onRetake, required this.onDone});

  final Personality result;
  final VoidCallback onRetake;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: <Widget>[
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.85, end: 1),
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOutBack,
          builder: (_, double v, Widget? child) => Transform.scale(scale: v, child: child),
          child: Container(
            key: const Key('quiz_result'),
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
            decoration: BoxDecoration(gradient: AppTheme.brandWash, borderRadius: BorderRadius.circular(28)),
            child: Column(
              children: <Widget>[
                ArchFrame(
                  point: 0.3,
                  borderColor: AppTheme.goldAccent,
                  child: Container(
                    width: 64,
                    height: 80,
                    color: AppTheme.midnight,
                    alignment: const Alignment(0, 0.4),
                    child: Icon(result.type.icon, color: AppTheme.goldAccent, size: 30),
                  ),
                ),
                const SizedBox(height: 14),
                Text(tr('You are a'), style: AppTheme.ts(13, FontWeight.w700, color: AppTheme.moonlight)),
                const SizedBox(height: 2),
                Text(result.type.label, textAlign: TextAlign.center, style: AppTheme.serif(30, color: Colors.white)),
                const SizedBox(height: 8),
                Text(
                  result.type.blurb,
                  textAlign: TextAlign.center,
                  style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.moonlight, height: 1.45),
                ),
                const SizedBox(height: 16),
                const StarRule(width: 140),
                const SizedBox(height: 14),
                _Scale(left: tr('Reflective'), right: tr('Outgoing'), value: result.e),
                const SizedBox(height: 12),
                _Scale(left: tr('Free-spirited'), right: tr('Planner'), value: result.p),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          tr('Shown on your profile and in your chats. Matches who took the quiz see how well you fit.'),
          textAlign: TextAlign.center,
          style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate600, height: 1.4),
        ),
        const SizedBox(height: 18),
        FilledButton(
          key: const Key('quiz_done'),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 52), shape: const StadiumBorder()),
          onPressed: onDone,
          child: Text(tr('Done')),
        ),
        const SizedBox(height: 8),
        TextButton(key: const Key('quiz_retake'), onPressed: onRetake, child: Text(tr('Take it again'))),
      ],
    );
  }
}

/// One scale from -8 to 8, with a dot that slides to the member's place.
class _Scale extends StatelessWidget {
  const _Scale({required this.left, required this.right, required this.value});

  final String left;
  final String right;
  final int value;

  @override
  Widget build(BuildContext context) {
    final double at = ((value + 8) / 16).clamp(0, 1);
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(left, style: AppTheme.ts(11.5, FontWeight.w700, color: AppTheme.moonlight)),
            const Spacer(),
            Text(right, style: AppTheme.ts(11.5, FontWeight.w700, color: AppTheme.moonlight)),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 14,
          child: LayoutBuilder(
            builder: (_, BoxConstraints c) => Stack(
              alignment: Alignment.centerLeft,
              children: <Widget>[
                Container(
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0.5, end: at),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (_, double v, _) => Positioned(
                    left: (c.maxWidth - 14) * v,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: const BoxDecoration(color: AppTheme.goldAccent, shape: BoxShape.circle),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
