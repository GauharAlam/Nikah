// The Community tab: questions and answers on one side, the people who answer
// on the other. Asking is one pencil. The chat with the Nikah team is in the Me
// tab.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../l10n/app_strings.dart';
import '../models/qa.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_card.dart';
import '../widgets/create_profile_gate.dart';
import '../widgets/frames.dart';
import '../widgets/load_states.dart';
import '../widgets/qa_parts.dart';
import '../widgets/tab_bar_inset.dart';

class CommunityScreen extends StatelessWidget {
  const CommunityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final bool explorer = context.watchStore(const <StoreArea>{StoreArea.profile, StoreArea.session}).isExplorer;
    if (!explorer) return const _Community();
    // Answers are for approved members, as on the server. Someone looking
    // around sees what this is and how to join.
    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 18, 16, 32 + tabBarInset(context)),
          children: <Widget>[
            const _Title(),
            const SizedBox(height: 16),
            CreateProfileBanner(
              title: tr('Answers from verified scholars'),
              body: tr('Ask about nikah, married life and deen. A scholar of your madhab answers with references from the Quran, Hadith and fiqh. Your name is never shown.'),
            ),
            const SizedBox(height: 14),
            const AppCard(radius: 20, child: _HowSteps()),
          ],
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title();

  @override
  Widget build(BuildContext context) =>
      Text(tr('Community'), style: AppTheme.serif(30, color: AppTheme.night, height: 1.1));
}

class _Community extends StatefulWidget {
  const _Community();

  @override
  State<_Community> createState() => _CommunityState();
}

class _CommunityState extends State<_Community> {
  /// The people who answer, instead of the questions.
  bool _people = false;
  ExpertKind _kind = ExpertKind.scholar;

  final TextEditingController _search = TextEditingController();
  String? _madhab;
  String? _topic;
  List<QaItem>? _items;
  String? _error;
  int _request = 0;

  List<QaExpert>? _experts;
  String? _expertsError;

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
    setState(() => _expertsError = null);
    try {
      final List<QaExpert> experts = await context.read<AppStore>().qaExperts();
      if (mounted) setState(() => _experts = experts);
    } on Object catch (e) {
      if (mounted) setState(() => _expertsError = qaFailure(e));
    }
  }

  void _filter(VoidCallback change) {
    setState(() {
      change();
      _items = null;
    });
    unawaited(_load());
  }

  /// The kinds somebody is there for. Scholars always.
  Set<ExpertKind> get _present =>
      <ExpertKind>{ExpertKind.scholar, for (final QaExpert e in _experts ?? const <QaExpert>[]) e.kind};

  Future<void> _openFilters() async {
    final _Chosen? chosen = await showModalBottomSheet<_Chosen>(
      context: context,
      // Over the tab bar, not behind it.
      useRootNavigator: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _FilterSheet(topic: _topic, madhab: _madhab, kinds: _present),
    );
    if (chosen == null || !mounted || (chosen.topic == _topic && chosen.madhab == _madhab)) return;
    _filter(() {
      _topic = chosen.topic;
      _madhab = chosen.madhab;
    });
  }

  void _openMenu(String choice) {
    switch (choice) {
      case 'mine':
        unawaited(context.push(AppRoutes.qaMine));
      case 'saved':
        unawaited(context.push(AppRoutes.qaSaved));
      default:
        unawaited(showModalBottomSheet<void>(
          context: context,
          useRootNavigator: true,
          showDragHandle: true,
          isScrollControlled: true,
          builder: (_) => const SafeArea(
            child: SingleChildScrollView(padding: EdgeInsets.fromLTRB(20, 0, 20, 24), child: _HowSteps()),
          ),
        ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 6, 6),
              child: Row(
                children: <Widget>[
                  const Expanded(child: _Title()),
                  PopupMenuButton<String>(
                    key: const Key('qa_menu'),
                    tooltip: tr('More'),
                    icon: const Icon(Icons.more_vert_rounded, color: AppTheme.slate800),
                    onSelected: _openMenu,
                    itemBuilder: (_) => <PopupMenuEntry<String>>[
                      _menuItem('mine', Icons.chat_outlined, tr('My questions')),
                      _menuItem('saved', Icons.bookmark_border_rounded, tr('Saved answers')),
                      _menuItem('how', Icons.help_outline_rounded, tr('How it works')),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _Switch(people: _people, onChanged: (bool people) => setState(() => _people = people)),
            ),
            Expanded(child: _people ? _peoplePage() : _questionsPage()),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _menuItem(String value, IconData icon, String label) => PopupMenuItem<String>(
        key: Key('qa_menu_$value'),
        value: value,
        child: Row(
          children: <Widget>[
            Icon(icon, size: 20, color: AppTheme.brand),
            const SizedBox(width: 12),
            Flexible(child: Text(label, style: AppTheme.ts(14, FontWeight.w600, color: AppTheme.slate900))),
          ],
        ),
      );

  // ─── Questions ─────────────────────────────────────────────────────────────

  Widget _questionsPage() {
    return Stack(
      children: <Widget>[
        RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            key: const PageStorageKey<String>('qa_questions'),
            // The last card scrolls clear of the pencil.
            padding: EdgeInsets.fromLTRB(16, 14, 16, 96 + tabBarInset(context)),
            children: <Widget>[
              _searchBox(),
              if (_topic != null || _madhab != null) _chosen(),
              const SizedBox(height: 14),
              _list(),
            ],
          ),
        ),
        Positioned(
          right: 16,
          bottom: 16 + tabBarInset(context),
          child: FloatingActionButton(
            key: const Key('qa_ask'),
            heroTag: 'qa_ask',
            tooltip: tr('Ask a question'),
            backgroundColor: AppTheme.brand,
            foregroundColor: Colors.white,
            shape: const CircleBorder(),
            onPressed: () => context.push(AppRoutes.qaAsk),
            child: const Icon(Icons.edit_rounded, size: 26),
          ),
        ),
      ],
    );
  }

  Widget _searchBox() => TextField(
        key: const Key('qa_search'),
        controller: _search,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _filter(() {}),
        decoration: InputDecoration(
          hintText: tr('Search answers, e.g. mahr'),
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ListenableBuilder(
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
              IconButton(
                key: const Key('qa_filter'),
                tooltip: tr('Filters'),
                icon: const Icon(Icons.tune_rounded, color: AppTheme.brand),
                onPressed: _openFilters,
              ),
            ],
          ),
        ),
      );

  /// What the answers are narrowed to. The cross takes one away.
  Widget _chosen() => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          children: <Widget>[
            if (_topic != null)
              InputChip(
                key: const Key('qa_chosen_topic'),
                label: Text(categoryName(_topic!)),
                onDeleted: () => _filter(() => _topic = null),
              ),
            if (_madhab != null)
              InputChip(
                key: const Key('qa_chosen_madhab'),
                label: Text(madhabName(_madhab!)),
                onDeleted: () => _filter(() => _madhab = null),
              ),
          ],
        ),
      );

  Widget _list() {
    if (_error != null) {
      return ErrorState(message: _error!, onRetry: () => _filter(() {}));
    }
    final List<QaItem>? items = _items;
    if (items == null) return const _Waiting();
    if (items.isEmpty) {
      final bool filtered = _topic != null || _madhab != null || _search.text.trim().isNotEmpty;
      return QaEmpty(
        key: const Key('qa_empty'),
        icon: Icons.forum_outlined,
        text: filtered
            ? tr('Nothing found. Try another topic, or ask this question yourself.')
            : tr('No answers here yet. Tap the pencil to ask the first question.'),
      );
    }
    return QaPostList(items: items, onOpen: (QaItem q) => context.push(AppRoutes.qaItem(q.id)));
  }

  // ─── Experts ───────────────────────────────────────────────────────────────

  static (String, String) _kindText(ExpertKind kind) => switch (kind) {
        ExpertKind.scholar => ('Scholars', 'They answer on deen and marriage, with references.'),
        ExpertKind.legal => ('Lawyers', 'They explain marriage law in India.'),
        ExpertKind.advisor => ('Relationship advisors', 'They help with choosing a partner and living well together.'),
      };

  Widget _peoplePage() {
    final List<QaExpert> shown =
        <QaExpert>[for (final QaExpert e in _experts ?? const <QaExpert>[]) if (e.kind == _kind) e];
    return RefreshIndicator(
      onRefresh: _loadExperts,
      child: ListView(
        key: const PageStorageKey<String>('qa_people'),
        padding: EdgeInsets.fromLTRB(16, 14, 16, 32 + tabBarInset(context)),
        children: <Widget>[
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final ExpertKind k in ExpertKind.values) ...<Widget>[
                  if (k.index > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _KindTile(
                      key: Key('qa_kind_${k.name}'),
                      icon: expertKindIcon(k),
                      label: tr(_kindText(k).$1),
                      selected: _kind == k,
                      onTap: () => setState(() => _kind = k),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            tr(_kindText(_kind).$2),
            style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.slate600, height: 1.4),
          ),
          const SizedBox(height: 12),
          if (_expertsError != null && _experts == null)
            ErrorState(message: _expertsError!, onRetry: _loadExperts)
          else if (_experts == null)
            const _Waiting()
          else if (shown.isEmpty)
            QaEmpty(
              key: const Key('qa_kind_empty'),
              icon: expertKindIcon(_kind),
              text: tr('Nobody here yet. We add people only after our team has checked them.'),
            )
          else
            AppCard(
              radius: 20,
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  for (int i = 0; i < shown.length; i++) ...<Widget>[
                    if (i > 0) const Divider(height: 1, indent: 76, color: AppTheme.slate200),
                    _ExpertTile(expert: shown[i]),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) =>
      const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
}

/// Questions or Experts.
class _Switch extends StatelessWidget {
  const _Switch({required this.people, required this.onChanged});

  final bool people;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget side(bool value, String key, String label) => Expanded(
          child: Semantics(
            button: true,
            selected: people == value,
            child: GestureDetector(
              key: Key(key),
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(value),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                constraints: const BoxConstraints(minHeight: 44),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: people == value ? AppTheme.brand : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: AppTheme.ts(14.5, FontWeight.w800, color: people == value ? Colors.white : AppTheme.slate600),
                ),
              ),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: Row(
        children: <Widget>[
          side(false, 'qa_tab_questions', tr('Questions')),
          side(true, 'qa_tab_experts', tr('Experts')),
        ],
      ),
    );
  }
}

typedef _Chosen = ({String? topic, String? madhab});

/// The topic and the madhab to read answers of.
class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.topic, required this.madhab, required this.kinds});

  final String? topic;
  final String? madhab;
  final Set<ExpertKind> kinds;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String? _topic = widget.topic;
  late String? _madhab = widget.madhab;

  @override
  Widget build(BuildContext context) {
    Widget chips(List<Widget> children) => Wrap(spacing: 8, runSpacing: 4, children: children);
    Text heading(String text) => Text(text, style: AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.slate900));
    // The choices scroll; the button to use them always shows.
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    heading(tr('What is it about?')),
                    const SizedBox(height: 8),
                    chips(<Widget>[
                      for (final ExpertKind k in ExpertKind.values)
                        if (widget.kinds.contains(k))
                          for (final String c in k.topics)
                            ChoiceChip(
                              key: Key('qa_topic_$c'),
                              label: Text(categoryName(c)),
                              selected: _topic == c,
                              showCheckmark: false,
                              onSelected: (_) => setState(() => _topic = _topic == c ? null : c),
                            ),
                    ]),
                    const SizedBox(height: 18),
                    heading(tr('Madhab')),
                    const SizedBox(height: 8),
                    chips(<Widget>[
                      for (final String m in qaMadhabs)
                        ChoiceChip(
                          key: Key('qa_madhab_$m'),
                          label: Text(madhabName(m)),
                          selected: _madhab == m,
                          showCheckmark: false,
                          onSelected: (_) => setState(() => _madhab = _madhab == m ? null : m),
                        ),
                    ]),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              key: const Key('qa_filter_apply'),
              label: tr('Show answers'),
              onPressed: () => Navigator.of(context).pop((topic: _topic, madhab: _madhab)),
            ),
            TextButton(
              key: const Key('qa_filter_clear'),
              onPressed: () => Navigator.of(context).pop((topic: null, madhab: null)),
              child: Text(tr('Clear')),
            ),
          ],
        ),
      ),
    );
  }
}

/// One of the three kinds of people.
class _KindTile extends StatelessWidget {
  const _KindTile({super.key, required this.icon, required this.label, required this.selected, required this.onTap});

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppTheme.brandSoft : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: selected ? AppTheme.brand : AppTheme.slate200, width: selected ? 1.6 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 14, 6, 12),
            child: Column(
              children: <Widget>[
                Icon(icon, size: 26, color: selected ? AppTheme.brand : AppTheme.slate500),
                const SizedBox(height: 8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: AppTheme.ts(12.5, FontWeight.w700, color: selected ? AppTheme.slate900 : AppTheme.slate600, height: 1.25),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One person on the list. A tap opens their page.
class _ExpertTile extends StatelessWidget {
  const _ExpertTile({required this.expert});

  final QaExpert expert;

  @override
  Widget build(BuildContext context) {
    final QaExpert e = expert;
    final String under = <String>[
      if (e.city.isNotEmpty) e.city,
      if (e.languages.isNotEmpty) e.languages.take(3).map((String l) => tr(l)).join(', '),
    ].join(' · ');
    return Material(
      key: Key('qa_expert_${e.id}'),
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => context.push(AppRoutes.expert(e.id)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 8, 13),
          child: Row(
            children: <Widget>[
              PersonCircle(name: e.name, size: 50),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    VerifiedName(e.fullName, size: 15.5),
                    const SizedBox(height: 2),
                    Text(expertRole(e.madhab), style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.brand)),
                    if (under.isNotEmpty)
                      Text(
                        under,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500, height: 1.4),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppTheme.slate400),
            ],
          ),
        ),
      ),
    );
  }
}

/// You ask, the team checks, somebody answers.
class _HowSteps extends StatelessWidget {
  const _HowSteps();

  @override
  Widget build(BuildContext context) {
    const List<(String, String)> steps = <(String, String)>[
      ('You write your question', 'Pick a topic and your madhab. Your name is never shown to anyone.'),
      ('Our team checks it', 'We make sure it has no names or numbers and fits the topic.'),
      ('A verified scholar answers', 'The answer comes with references from the Quran, Hadith and fiqh. Questions on law go to a lawyer, and on getting along to a relationship advisor, when one is here.'),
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
