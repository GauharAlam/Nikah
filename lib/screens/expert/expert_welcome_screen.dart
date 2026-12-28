import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../app_router.dart';
import '../../l10n/app_strings.dart';
import '../../models/expert_desk.dart';
import '../../models/qa.dart';
import '../../providers/app_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_buttons.dart';
import '../../widgets/frames.dart';
import '../../widgets/qa_parts.dart';
import 'desk_parts.dart';

/// The first page an expert sees, once: who added them, and their work in
/// three steps. It opens again from their page.
class ExpertWelcomeScreen extends StatelessWidget {
  const ExpertWelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppTheme.paper,
        body: DeskLoader(
          builder: (BuildContext context, AppStore store, ExpertDesk desk) => Column(
            children: <Widget>[
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _Top(desk.me),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text(tr('Your work, in three steps'),
                                style: AppTheme.ts(18, FontWeight.w800, color: AppTheme.slate900)),
                            const SizedBox(height: 16),
                            for (final (int i, (String title, String body)) in _steps(desk).indexed) _Step(i + 1, title, body),
                            const SizedBox(height: 6),
                            DeskNote(tr('You will not see matches or members here. This is only a place to answer.')),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(22, 8, 22, 18),
                child: PrimaryButton(
                  key: const Key('desk_begin'),
                  label: store.expertWelcomed ? 'Done' : "Let's begin",
                  onPressed: () {
                    store.finishExpertWelcome();
                    context.canPop() ? context.pop() : context.go(AppRoutes.expertHome);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static List<(String, String)> _steps(ExpertDesk desk) => <(String, String)>[
        (
          tr('Choose a question'),
          switch (desk.me.kind) {
            ExpertKind.scholar => tr('Only questions of your madhab come to you. You never see who asked.'),
            ExpertKind.legal => tr('Only questions about the law come to you. You never see who asked.'),
            ExpertKind.advisor => tr('Only questions about relationships come to you. You never see who asked.'),
          },
        ),
        switch (desk.me.kind) {
          ExpertKind.scholar => (tr('Answer with a reference'), tr('Quran, Hadith, a book or a fatwa. At least one.')),
          ExpertKind.legal => (tr('Answer with a reference'), tr('The Act and section, or the judgment. At least one.')),
          ExpertKind.advisor => (tr('Answer in simple words'), tr('From your training and work. A reference helps, but is not needed.')),
        },
        (
          tr('It reaches the members'),
          desk.trusted
              ? tr('Your answer goes out as soon as you send it.')
              : tr('In the beginning our team reads your answer first, then publishes it.'),
        ),
      ];
}

class _Top extends StatelessWidget {
  const _Top(this.me);

  final QaExpert me;

  @override
  Widget build(BuildContext context) {
    Widget chip(String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: AppTheme.midnight, borderRadius: BorderRadius.circular(99)),
          child: Text(text, style: AppTheme.ts(12.5, FontWeight.w700, color: AppTheme.moonlight)),
        );
    return Container(
      padding: EdgeInsets.fromLTRB(22, MediaQuery.paddingOf(context).top + 26, 22, 26),
      decoration: const BoxDecoration(
        gradient: AppTheme.brandWash,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          PersonCircle(name: me.name, size: 76, ring: AppTheme.moonlight),
          const SizedBox(height: 16),
          Text(tr('Assalamu alaikum'), style: AppTheme.ts(14, FontWeight.w700, color: AppTheme.moonlight)),
          const SizedBox(height: 4),
          Text(me.fullName, key: const Key('desk_name'), style: AppTheme.serif(30, color: Colors.white, height: 1.15)),
          const SizedBox(height: 10),
          Text(
            switch (me.kind) {
              ExpertKind.scholar => tr('The Nikah team has added you as a scholar.'),
              ExpertKind.legal => tr('The Nikah team has added you as a legal expert.'),
              ExpertKind.advisor => tr('The Nikah team has added you as a relationship advisor.'),
            },
            style: AppTheme.ts(15, FontWeight.w500, color: Colors.white, height: 1.45),
          ),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: <Widget>[
            if (me.title.isNotEmpty) chip(me.title),
            chip(madhabName(me.madhab)),
          ]),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.number, this.title, this.body);

  final int number;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: AppTheme.gold, shape: BoxShape.circle),
              child: Text('$number', style: AppTheme.ts(14, FontWeight.w800, color: AppTheme.goldDeep)),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900)),
                  const SizedBox(height: 2),
                  Text(body, style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.slate600, height: 1.45)),
                ],
              ),
            ),
          ],
        ),
      );
}
