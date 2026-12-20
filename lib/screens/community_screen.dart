// The Community tab: ask a question without a name, read what scholars and
// legal experts answered, see who they are, or write to the Nikah team.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../models/qa.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_brand.dart';
import '../widgets/app_card.dart';
import '../widgets/create_profile_gate.dart';
import '../widgets/load_states.dart';
import '../widgets/qa_parts.dart';
import '../widgets/skyline.dart';
import '../widgets/tab_bar_inset.dart';

class CommunityScreen extends StatelessWidget {
  const CommunityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final bool explorer = context.watchStore(const <StoreArea>{StoreArea.profile, StoreArea.session}).isExplorer;
    if (!explorer) return const _Community();
    // Answers are for approved members, as on the server. Someone looking
    // around sees what this is, how to join, and can already write to the team.
    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 32 + tabBarInset(context)),
          children: <Widget>[
            const _Title(),
            CreateProfileBanner(
              title: tr('Answers from verified scholars'),
              body: tr('Ask about nikah, married life and deen. A scholar of your madhab answers with references from the Quran, Hadith and fiqh. Your name is never shown.'),
            ),
            const SizedBox(height: 14),
            const AppCard(radius: 20, child: _HowSteps()),
            const SizedBox(height: 14),
            const _TeamCard(),
          ],
        ),
      ),
    );
  }
}

class _Community extends StatefulWidget {
  const _Community();

  @override
  State<_Community> createState() => _CommunityState();
}

class _CommunityState extends State<_Community> {
  final TextEditingController _search = TextEditingController();
  String? _madhab;
  String? _topic;
  List<QaItem>? _items;
  List<QaExpert> _experts = const <QaExpert>[];
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    unawaited(_loadExperts());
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
      final List<QaItem> items =
          await context.read<AppStore>().qaList(madhab: _madhab, category: _topic, query: _search.text.trim());
      if (!mounted || request != _request) return;
      setState(() => _items = items);
    } on Object catch (e) {
      if (!mounted || request != _request) return;
      setState(() => _error = qaFailure(e));
    }
  }

  Future<void> _loadExperts() async {
    try {
      final List<QaExpert> experts = await context.read<AppStore>().qaExperts();
      if (mounted) setState(() => _experts = experts);
    } on Object {
      // The answers below still show, with their own message if they fail too.
    }
  }

  Future<void> _refresh() => Future.wait(<Future<void>>[_load(), _loadExperts()]);

  void _filter(VoidCallback change) {
    setState(() {
      change();
      _items = null;
    });
    unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final List<QaExpert> scholars = _experts.where((QaExpert e) => !e.isLegal).toList();
    final List<QaExpert> legal = _experts.where((QaExpert e) => e.isLegal).toList();
    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: EdgeInsets.fromLTRB(0, 0, 0, 40 + tabBarInset(context)),
            children: <Widget>[
              _pad(const _Title()),
              _pad(_AskCard(onAsk: () => context.push(AppRoutes.qaAsk))),
              const SizedBox(height: 12),
              _pad(IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(
                      child: _Shortcut(
                        key: const Key('qa_mine'),
                        icon: Icons.chat_outlined,
                        label: tr('My questions'),
                        onTap: () => context.push(AppRoutes.qaMine),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Shortcut(
                        key: const Key('qa_tile_saved'),
                        icon: Icons.bookmark_border_rounded,
                        label: tr('Saved answers'),
                        onTap: () => context.push(AppRoutes.qaSaved),
                      ),
                    ),
                  ],
                ),
              )),
              if (scholars.isNotEmpty) _ExpertRow(title: tr('Our scholars'), note: tr('Verified by our team'), experts: scholars),
              if (legal.isNotEmpty) _ExpertRow(title: tr('Legal experts'), note: tr('Marriage law in India'), experts: legal),
              const SizedBox(height: 22),
              _pad(const _TeamCard()),
              const SizedBox(height: 26),
              _pad(_Heading(tr('Questions and answers'))),
              const SizedBox(height: 12),
              _pad(TextField(
                key: const Key('qa_search'),
                controller: _search,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _filter(() {}),
                decoration: InputDecoration(
                  hintText: tr('Search answers, e.g. mahr'),
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: ListenableBuilder(
                    listenable: _search,
                    builder: (_, _) => _search.text.isEmpty
                        ? const SizedBox.shrink()
                        : IconButton(
                            key: const Key('qa_search_clear'),
                            tooltip: tr('Clear'),
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => _filter(_search.clear),
                          ),
                  ),
                ),
              )),
              const SizedBox(height: 12),
              _filters(showLegal: legal.isNotEmpty),
              const SizedBox(height: 14),
              _pad(_list()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pad(Widget child) => Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: child);

  /// One line: the madhab, then the topics.
  Widget _filters({required bool showLegal}) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: <Widget>[
          PopupMenuButton<String>(
            key: const Key('qa_madhab_menu'),
            tooltip: tr('Madhab'),
            onSelected: (String m) => _filter(() => _madhab = m.isEmpty ? null : m),
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              for (final String m in <String>['', ...qaMadhabs])
                CheckedPopupMenuItem<String>(
                  key: Key('qa_madhab_${m.isEmpty ? 'all' : m}'),
                  value: m,
                  checked: (_madhab ?? '') == m,
                  child: Text(m.isEmpty ? tr('All madhabs') : madhabName(m)),
                ),
            ],
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
              decoration: BoxDecoration(
                color: _madhab == null ? Colors.white : AppTheme.brandSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _madhab == null ? AppTheme.slate300 : AppTheme.brand),
              ),
              child: Row(
                children: <Widget>[
                  Text(_madhab == null ? tr('All madhabs') : madhabName(_madhab!),
                      style: AppTheme.ts(13, FontWeight.w700, color: AppTheme.slate900)),
                  const Icon(Icons.arrow_drop_down_rounded, color: AppTheme.slate600),
                ],
              ),
            ),
          ),
          for (final String c in <String>[...qaCategories, if (showLegal) ...legalCategories])
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: ChoiceChip(
                key: Key('qa_topic_$c'),
                label: Text(categoryName(c)),
                selected: _topic == c,
                showCheckmark: false,
                onSelected: (_) => _filter(() => _topic = _topic == c ? null : c),
              ),
            ),
        ],
      ),
    );
  }

  Widget _list() {
    if (_error != null) {
      return ErrorState(message: _error!, onRetry: () => _filter(() {}));
    }
    final List<QaItem>? items = _items;
    if (items == null) {
      return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
    }
    if (items.isEmpty) {
      final bool filtered = _topic != null || _madhab != null || _search.text.trim().isNotEmpty;
      return QaEmpty(
        key: const Key('qa_empty'),
        icon: Icons.forum_outlined,
        text: filtered
            ? tr('Nothing found. Try another topic, or ask this question yourself.')
            : tr('No answers here yet. Be the first to ask.'),
      );
    }
    return QaPostList(items: items, onOpen: (QaItem q) => context.push(AppRoutes.qaItem(q.id)));
  }
}

class _Title extends StatelessWidget {
  const _Title();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 18, 0, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(tr('Community'), style: AppTheme.serif(32, color: AppTheme.night, height: 1.1)),
          const SizedBox(height: 4),
          Text(
            tr('Trusted answers on deen, marriage and family'),
            style: AppTheme.ts(14, FontWeight.w500, color: AppTheme.slate600, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.note});

  final String text;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(text, style: AppTheme.ts(18, FontWeight.w800, color: AppTheme.slate900)),
        if (note != null) Text(note!, style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500)),
      ],
    );
  }
}

/// The one thing this page is for, with how it goes.
class _AskCard extends StatelessWidget {
  const _AskCard({required this.onAsk});

  final VoidCallback onAsk;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppTheme.brandWash),
        child: Stack(
          children: <Widget>[
            Positioned(
              right: -30,
              top: 8,
              width: 210,
              child: ExcludeSemantics(child: MosqueSkyline(color: AppTheme.gold.withValues(alpha: 0.1))),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(tr('Have a question?'), style: AppTheme.serif(25, color: Colors.white, height: 1.15)),
                  const SizedBox(height: 4),
                  Text(
                    tr('Ask without your name. Get an answer you can trust.'),
                    style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.moonlight, height: 1.4),
                  ),
                  const SizedBox(height: 18),
                  const _MiniSteps(),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    key: const Key('qa_ask'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.gold,
                      foregroundColor: AppTheme.night,
                      minimumSize: const Size.fromHeight(50),
                      textStyle: AppTheme.ts(15, FontWeight.w800),
                    ),
                    onPressed: onAsk,
                    icon: const Icon(Icons.edit_rounded, size: 19),
                    label: Text(tr('Ask a question')),
                  ),
                  TextButton(
                    key: const Key('qa_how'),
                    style: TextButton.styleFrom(foregroundColor: AppTheme.moonlight, minimumSize: const Size(48, 44)),
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      showDragHandle: true,
                      isScrollControlled: true,
                      builder: (_) => const SafeArea(
                        child: SingleChildScrollView(padding: EdgeInsets.fromLTRB(20, 0, 20, 24), child: _HowSteps()),
                      ),
                    ),
                    child: Text(tr('How it works'), style: AppTheme.ts(13.5, FontWeight.w700, color: AppTheme.moonlight)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// You ask, the team checks, a scholar answers.
class _MiniSteps extends StatelessWidget {
  const _MiniSteps();

  @override
  Widget build(BuildContext context) {
    const List<(IconData, String)> steps = <(IconData, String)>[
      (Icons.edit_note_rounded, 'You ask'),
      (Icons.fact_check_outlined, 'Our team checks'),
      (Icons.verified_outlined, 'A scholar answers'),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int i = 0; i < steps.length; i++) ...<Widget>[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.only(top: 11),
              child: Icon(Icons.chevron_right_rounded, size: 18, color: AppTheme.goldAccent),
            ),
          Expanded(
            child: Column(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.14)),
                  child: Icon(steps[i].$1, size: 20, color: AppTheme.gold),
                ),
                const SizedBox(height: 7),
                Text(
                  tr(steps[i].$2),
                  textAlign: TextAlign.center,
                  style: AppTheme.ts(12, FontWeight.w700, color: Colors.white, height: 1.25),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// The same steps in full.
class _HowSteps extends StatelessWidget {
  const _HowSteps();

  @override
  Widget build(BuildContext context) {
    const List<(String, String)> steps = <(String, String)>[
      ('You write your question', 'Pick a topic and your madhab. Your name is never shown to anyone.'),
      ('Our team checks it', 'We make sure it has no names or numbers and fits the topic.'),
      ('A verified scholar answers', 'The answer comes with references from the Quran, Hadith and fiqh. Questions on marriage law go to a legal expert, when one is available.'),
      ('You get a notification', 'You choose if others can read the answer, or only you.'),
    ];
    return Column(
      key: const Key('qa_how_steps'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(tr('How it works'), style: AppTheme.serif(22, color: AppTheme.night)),
        const SizedBox(height: 14),
        for (int i = 0; i < steps.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Column(
                  children: <Widget>[
                    Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: AppTheme.night),
                      child: Text('${i + 1}', style: AppTheme.ts(14, FontWeight.w800, color: AppTheme.gold)),
                    ),
                    if (i < steps.length - 1) Expanded(child: Container(width: 2, color: AppTheme.gold)),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: 4, bottom: i < steps.length - 1 ? 18 : 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(tr(steps[i].$1), style: AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.slate900)),
                        const SizedBox(height: 3),
                        Text(tr(steps[i].$2), style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate600, height: 1.45)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({super.key, required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.slate200),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 20, color: AppTheme.brand),
              const SizedBox(width: 10),
              Expanded(child: Text(label, style: AppTheme.ts(13.5, FontWeight.w700, color: AppTheme.slate900, height: 1.25))),
            ],
          ),
        ),
      ),
    );
  }
}

/// The people who answer, side by side.
class _ExpertRow extends StatelessWidget {
  const _ExpertRow({required this.title, required this.note, required this.experts});

  final String title;
  final String note;
  final List<QaExpert> experts;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _Heading(title, note: note)),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (int i = 0; i < experts.length; i++)
                    Padding(
                      padding: EdgeInsets.only(left: i == 0 ? 0 : 12),
                      child: _ExpertCard(expert: experts[i]),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpertCard extends StatelessWidget {
  const _ExpertCard({required this.expert});

  final QaExpert expert;

  @override
  Widget build(BuildContext context) {
    final QaExpert e = expert;
    final String under = e.isLegal ? e.city : e.languages.take(2).map((String l) => tr(l)).join(', ');
    return SizedBox(
      width: 168,
      child: Material(
        key: Key('qa_expert_${e.id}'),
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: AppTheme.slate200),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(AppRoutes.expert(e.id)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
            child: Column(
              children: <Widget>[
                ExpertArch(name: e.name, width: 62, legal: e.isLegal),
                const SizedBox(height: 10),
                Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      TextSpan(text: e.fullName),
                      const WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Padding(
                          padding: EdgeInsets.only(left: 4),
                          child: Icon(Icons.verified_rounded, size: 14, color: AppTheme.brand),
                        ),
                      ),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: AppTheme.ts(13.5, FontWeight.w800, color: AppTheme.slate900, height: 1.3),
                ),
                const SizedBox(height: 3),
                Text(
                  expertRole(e.madhab),
                  textAlign: TextAlign.center,
                  style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.brand),
                ),
                if (under.isNotEmpty)
                  Text(
                    under,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Straight to the Nikah team, with a number when they have replied.
class _TeamCard extends StatelessWidget {
  const _TeamCard();

  @override
  Widget build(BuildContext context) {
    final int unread = context.watchStore(const <StoreArea>{StoreArea.inbox}).supportUnread;
    return Material(
      key: const Key('open_support'),
      color: AppTheme.brandSoft,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(AppRoutes.support),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: <Widget>[
              const NikahLogoMark(size: 46),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(tr('Chat with our team'), style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.night)),
                    const SizedBox(height: 2),
                    Text(
                      unread > 0 ? tr('You have a new reply') : tr('Help with the app, your profile or a problem'),
                      style: AppTheme.ts(12.5, unread > 0 ? FontWeight.w700 : FontWeight.w500,
                          color: unread > 0 ? AppTheme.brand : AppTheme.slate600, height: 1.35),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (unread > 0)
                Container(
                  key: const Key('support_unread'),
                  constraints: const BoxConstraints(minWidth: 24),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(color: AppTheme.brand, borderRadius: BorderRadius.circular(99)),
                  child: Text('$unread', textAlign: TextAlign.center, style: AppTheme.ts(12, FontWeight.w800, color: Colors.white)),
                )
              else
                const Icon(Icons.chevron_right_rounded, color: AppTheme.goldDeep),
            ],
          ),
        ),
      ),
    );
  }
}
