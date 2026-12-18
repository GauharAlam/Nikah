import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../models/qa.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_card.dart';
import '../widgets/app_snacks.dart';
import '../widgets/create_profile_gate.dart';
import '../widgets/empty_state.dart';
import '../widgets/load_states.dart';
import '../widgets/skyline.dart';
import '../widgets/tab_bar_inset.dart';

// Community: questions about deen, marriage and family. Members ask without
// their name; scholars the team verified answer with references.

String _madhab(String key) => tr(qaMadhabLabels[key] ?? key);
String _category(String key) => tr(qaCategoryLabels[key] ?? key);
String _failure(Object e) => e is BackendException ? tr(e.message) : tr('Something went wrong. Please try again.');

IconData _referenceIcon(String type) => switch (type) {
      'quran' => Icons.menu_book_rounded,
      'hadith' => Icons.format_quote_rounded,
      'book' => Icons.library_books_outlined,
      _ => Icons.gavel_rounded,
    };

/// "3h ago", "2d ago", or the date for anything older than a week.
String _ago(DateTime? at) {
  if (at == null) return '';
  final Duration d = DateTime.now().difference(at);
  if (d.inMinutes < 1) return tr('Just now');
  if (d.inHours < 1) return trArgs('{n}m ago', <String, Object>{'n': d.inMinutes});
  if (d.inDays < 1) return trArgs('{n}h ago', <String, Object>{'n': d.inHours});
  if (d.inDays < 7) return trArgs('{n}d ago', <String, Object>{'n': d.inDays});
  const List<String> months = <String>['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${at.day} ${tr(months[at.month - 1])}';
}

/// Asks why an answer is wrong and sends the report. Shared by the card menu
/// and the question page.
Future<void> _reportQa(BuildContext context, String id) async {
  const List<String> reasons = <String>[
    'The reference looks wrong',
    'The answer does not fit the question',
    'Something here is not appropriate',
  ];
  final String? reason = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (BuildContext context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(tr('What is wrong with this answer?'),
                style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900)),
          ),
          for (final String r in reasons)
            ListTile(
              key: Key('qa_report_${reasons.indexOf(r)}'),
              title: Text(tr(r)),
              onTap: () => Navigator.of(context).pop(r),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (reason == null || !context.mounted) return;
  try {
    await context.read<AppStore>().qaReport(id, reason);
    if (context.mounted) showSuccessSnack(context, tr('Thank you. Our team will look at it.'));
  } on Object catch (e) {
    if (context.mounted) showAppSnack(context, _failure(e));
  }
}

/// The Community tab. Someone looking around without a profile sees what it
/// is and how to join; the answers are for approved members, as on the server.
class QaHomeScreen extends StatelessWidget {
  const QaHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final bool explorer = context.watchStore(const <StoreArea>{StoreArea.profile, StoreArea.session}).isExplorer;
    if (!explorer) return const _Community();
    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(0, 0, 0, 32 + tabBarInset(context)),
          children: <Widget>[
            const _Header(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: CreateProfileBanner(
                title: tr('Answers from verified scholars'),
                body: tr('Ask about nikah, married life and deen. A scholar of your madhab answers with references from the Quran, Hadith and fiqh. Your name is never shown.'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What the page lists: every answer, the scholars who wrote them, or the
/// answers this member saved.
enum _View { questions, experts, saved }

class _Community extends StatefulWidget {
  const _Community();

  @override
  State<_Community> createState() => _CommunityState();
}

class _CommunityState extends State<_Community> {
  static const String _kSaved = 'bk_qa_saved';

  final TextEditingController _search = TextEditingController();
  bool _searching = false;
  bool _allTopics = false;
  _View _view = _View.questions;
  String? _madhabFilter;
  String? _categoryFilter;

  /// Answers by one scholar only, picked from Experts.
  String? _scholarFilter;
  List<QaItem>? _items;
  List<QaItem>? _savedItems;
  String? _error;
  int _request = 0;
  late Set<String> _saved;

  /// Helpful marks changed on this page, by question id.
  final Map<String, QaItem> _changed = <String, QaItem>{};

  @override
  void initState() {
    super.initState();
    _saved = (context.read<AppStore>().prefs.getStringList(_kSaved) ?? const <String>[]).toSet();
    unawaited(_load());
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
      final List<QaItem> items = await context
          .read<AppStore>()
          .qaList(madhab: _madhabFilter, category: _categoryFilter, query: _search.text.trim());
      if (!mounted || request != _request) return;
      setState(() {
        _items = items;
        _changed.clear();
      });
    } on Object catch (e) {
      if (!mounted || request != _request) return;
      setState(() => _error = _failure(e));
    }
  }

  Future<void> _loadSaved() async {
    final AppStore store = context.read<AppStore>();
    final List<QaItem> found = <QaItem>[];
    for (final String id in _saved.take(30)) {
      try {
        found.add(await store.qaGet(id));
      } on Object {
        // Taken down since it was saved: left out.
      }
    }
    if (mounted) setState(() => _savedItems = found);
  }

  void _filter({String? madhab, String? category, bool clearMadhab = false, bool clearCategory = false}) {
    setState(() {
      if (clearMadhab || madhab != null) _madhabFilter = madhab;
      if (clearCategory || category != null) _categoryFilter = category;
      _items = null;
      _view = _View.questions;
    });
    unawaited(_load());
  }

  void _show(_View view) {
    setState(() {
      _view = view;
      if (view == _View.saved) _savedItems = null;
    });
    if (view == _View.saved) unawaited(_loadSaved());
  }

  void _toggleSaved(QaItem item) {
    final bool on = !_saved.contains(item.id);
    setState(() {
      on ? _saved.add(item.id) : _saved.remove(item.id);
      if (!on) _savedItems?.removeWhere((QaItem q) => q.id == item.id);
    });
    unawaited(context.read<AppStore>().prefs.setStringList(_kSaved, _saved.toList()));
    showAppSnack(context, on ? tr('Saved') : tr('Removed from saved'));
  }

  Future<void> _toggleHelpful(QaItem item) async {
    final bool on = !item.helpfulByMe;
    setState(() => _changed[item.id] = item.copyWith(helpfulByMe: on, helpful: item.helpful + (on ? 1 : -1)));
    try {
      final int count = await context.read<AppStore>().qaHelpful(item.id, on: on);
      if (mounted) setState(() => _changed[item.id] = _changed[item.id]!.copyWith(helpful: count));
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _changed.remove(item.id));
      showAppSnack(context, _failure(e));
    }
  }

  QaItem _latest(QaItem q) => _changed[q.id] ?? q;

  /// The scholars who answered, with how many answers each, most first.
  List<(QaAnswer, int)> _experts(List<QaItem> items) {
    final Map<String, (QaAnswer, int)> by = <String, (QaAnswer, int)>{};
    for (final QaItem q in items) {
      final QaAnswer? a = q.answer;
      if (a == null || a.scholar.isEmpty) continue;
      final (QaAnswer, int)? seen = by[a.scholar];
      by[a.scholar] = (seen?.$1 ?? a, (seen?.$2 ?? 0) + 1);
    }
    return by.values.toList()..sort(((QaAnswer, int) x, (QaAnswer, int) y) => y.$2.compareTo(x.$2));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.paper,
      floatingActionButton: Padding(
        padding: EdgeInsets.only(bottom: tabBarInset(context)),
        child: FloatingActionButton(
          key: const Key('qa_write'),
          tooltip: tr('Ask a question'),
          backgroundColor: AppTheme.brand,
          foregroundColor: Colors.white,
          shape: const CircleBorder(),
          onPressed: () => context.push(AppRoutes.qaAsk),
          child: const Icon(Icons.edit_rounded),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _view == _View.saved ? _loadSaved : _load,
          child: ListView(
            padding: EdgeInsets.fromLTRB(0, 0, 0, 96 + tabBarInset(context)),
            children: <Widget>[
              _Header(
                searching: _searching,
                onSearch: () => setState(() => _searching = !_searching),
              ),
              if (_searching)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: TextField(
                    key: const Key('qa_search'),
                    controller: _search,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _filter(),
                    decoration: InputDecoration(
                      hintText: tr('Search answers, e.g. mahr'),
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: IconButton(
                        tooltip: tr('Search'),
                        icon: const Icon(Icons.arrow_forward_rounded),
                        onPressed: _filter,
                      ),
                    ),
                  ),
                ),
              _Tiles(
                view: _view,
                onQuestions: () => _show(_View.questions),
                onAsk: () => context.push(AppRoutes.qaAsk),
                onExperts: () => _show(_View.experts),
                onMine: () => context.push(AppRoutes.qaMine),
                onSaved: () => _show(_View.saved),
              ),
              const SizedBox(height: 8),
              _TrendingTopics(
                selected: _categoryFilter,
                expanded: _allTopics,
                onToggle: () => setState(() => _allTopics = !_allTopics),
                onSelect: (String c) => _filter(category: _categoryFilter == c ? null : c, clearCategory: _categoryFilter == c),
              ),
              const SizedBox(height: 16),
              if (_view != _View.saved) ...<Widget>[
                _MadhabFilter(
                  selected: _madhabFilter,
                  onSelect: (String? m) => _filter(madhab: m, clearMadhab: m == null),
                ),
                const SizedBox(height: 14),
              ],
              if (_scholarFilter != null && _view == _View.questions)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: InputChip(
                      key: const Key('qa_scholar_filter'),
                      label: Text(trArgs('Answers by {scholar}', <String, Object>{'scholar': _scholarFilter!})),
                      onDeleted: () => setState(() => _scholarFilter = null),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _body(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body() {
    if (_view == _View.saved) {
      final List<QaItem>? saved = _savedItems;
      if (saved == null) return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
      if (saved.isEmpty) {
        return _Empty(
          key: const Key('qa_saved_empty'),
          icon: Icons.bookmark_border_rounded,
          text: tr('Nothing saved yet. Tap Save on an answer to keep it here.'),
        );
      }
      return _cards(saved);
    }
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);
    final List<QaItem>? items = _items;
    if (items == null) return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
    if (_view == _View.experts) {
      final List<(QaAnswer, int)> experts = _experts(items);
      if (experts.isEmpty) {
        return _Empty(icon: Icons.verified_outlined, text: tr('Scholars show here once they have answered.'));
      }
      return Column(
        children: <Widget>[
          for (final (QaAnswer a, int count) in experts) ...<Widget>[
            _ExpertCard(
              answer: a,
              count: count,
              onTap: () => setState(() {
                _scholarFilter = a.scholar;
                _view = _View.questions;
              }),
            ),
            const SizedBox(height: 10),
          ],
        ],
      );
    }
    final List<QaItem> shown =
        _scholarFilter == null ? items : items.where((QaItem q) => q.answer?.scholar == _scholarFilter).toList();
    if (shown.isEmpty) {
      return _Empty(
        icon: Icons.forum_outlined,
        text: tr('No answers here yet. Ask your question and a scholar will answer it.'),
      );
    }
    return _cards(shown);
  }

  Widget _cards(List<QaItem> items) => Column(
        children: <Widget>[
          for (final QaItem raw in items) ...<Widget>[
            Builder(builder: (BuildContext context) {
              final QaItem q = _latest(raw);
              return _PostCard(
                item: q,
                saved: _saved.contains(q.id),
                onTap: () => context.push(AppRoutes.qaItem(q.id)),
                onHelpful: () => _toggleHelpful(q),
                onSave: () => _toggleSaved(q),
                onReport: () => _reportQa(context, q.id),
              );
            }),
            const SizedBox(height: 12),
          ],
        ],
      );
}

/// The big title, a line on what the page is for, and a faint mosque.
class _Header extends StatelessWidget {
  const _Header({this.searching = false, this.onSearch});

  final bool searching;
  final VoidCallback? onSearch;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 140),
      child: Stack(
        children: <Widget>[
          Positioned(
            right: -24,
            bottom: 0,
            width: 230,
            child: ExcludeSemantics(child: MosqueSkyline(color: AppTheme.mist.withValues(alpha: 0.45))),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[AppTheme.paper.withValues(alpha: 0), AppTheme.paper.withValues(alpha: 0.9)],
                  stops: const <double>[0.55, 1],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 8, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(child: Text(tr('Community'), style: AppTheme.serif(36, color: AppTheme.night, height: 1.1))),
                    if (onSearch != null)
                      IconButton(
                        key: const Key('qa_search_open'),
                        tooltip: tr('Search'),
                        onPressed: onSearch,
                        icon: Icon(searching ? Icons.close_rounded : Icons.search_rounded, color: AppTheme.night, size: 26),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 290),
                  child: Text(
                    tr('Learn and get guidance on marriage, relationships and family.'),
                    style: AppTheme.ts(14.5, FontWeight.w500, color: AppTheme.slate700, height: 1.4),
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

/// The row of large tiles under the title.
class _Tiles extends StatelessWidget {
  const _Tiles({
    required this.view,
    required this.onQuestions,
    required this.onAsk,
    required this.onExperts,
    required this.onMine,
    required this.onSaved,
  });

  final _View view;
  final VoidCallback onQuestions;
  final VoidCallback onAsk;
  final VoidCallback onExperts;
  final VoidCallback onMine;
  final VoidCallback onSaved;

  @override
  Widget build(BuildContext context) {
    final List<(String, IconData, String, bool, VoidCallback)> tiles = <(String, IconData, String, bool, VoidCallback)>[
      ('qa_tile_questions', Icons.chat_bubble_outline_rounded, tr('Questions'), view == _View.questions, onQuestions),
      ('qa_ask', Icons.privacy_tip_outlined, tr('Ask anonymously'), false, onAsk),
      ('qa_tile_experts', Icons.verified_outlined, tr('Experts'), view == _View.experts, onExperts),
      ('qa_mine', Icons.inbox_outlined, tr('My questions'), false, onMine),
      ('qa_tile_saved', Icons.bookmark_border_rounded, tr('Saved'), view == _View.saved, onSaved),
    ];
    // Every tile is built, and all share the height of the tallest label.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (int i = 0; i < tiles.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 10),
              _Tile(key: Key(tiles[i].$1), icon: tiles[i].$2, label: tiles[i].$3, selected: tiles[i].$4, onTap: tiles[i].$5),
            ],
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.icon, required this.label, required this.selected, required this.onTap});

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: 104,
      constraints: const BoxConstraints(minHeight: 100),
      decoration: BoxDecoration(
        color: selected ? AppTheme.brand : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: selected ? AppTheme.brand : AppTheme.slate200),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: (selected ? AppTheme.brand : AppTheme.night).withValues(alpha: selected ? 0.25 : 0.05),
            blurRadius: selected ? 14 : 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(icon, size: 28, color: selected ? Colors.white : AppTheme.brand),
                const SizedBox(height: 8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.ts(12.5, FontWeight.w700, color: selected ? Colors.white : AppTheme.slate900, height: 1.2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Topics as # chips, in one row, or all of them after See all.
class _TrendingTopics extends StatelessWidget {
  const _TrendingTopics({required this.selected, required this.expanded, required this.onToggle, required this.onSelect});

  final String? selected;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final List<Widget> chips = <Widget>[
      for (final String c in qaCategories)
        _HashChip(key: Key('qa_topic_$c'), label: _category(c), selected: selected == c, onTap: () => onSelect(c)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 8, 6),
          child: Row(
            children: <Widget>[
              Expanded(child: Text(tr('Trending topics'), style: AppTheme.ts(19, FontWeight.w800, color: AppTheme.night))),
              TextButton(
                key: const Key('qa_topics_all'),
                onPressed: onToggle,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(expanded ? tr('Show less') : tr('See all'),
                        style: AppTheme.ts(14, FontWeight.w800, color: AppTheme.brand)),
                    Icon(expanded ? Icons.expand_less_rounded : Icons.chevron_right_rounded, size: 20, color: AppTheme.brand),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (expanded)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(spacing: 8, runSpacing: 8, children: chips),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: <Widget>[
                for (int i = 0; i < chips.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: 8),
                  chips[i],
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _HashChip extends StatelessWidget {
  const _HashChip({super.key, required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppTheme.brandSoft : Colors.white,
      shape: StadiumBorder(side: BorderSide(color: selected ? AppTheme.brand : AppTheme.slate200)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text('#', style: AppTheme.ts(14, FontWeight.w800, color: AppTheme.brand)),
              const SizedBox(width: 6),
              Text(label, style: AppTheme.ts(13.5, FontWeight.w600, color: AppTheme.slate900)),
            ],
          ),
        ),
      ),
    );
  }
}

/// All, or one madhab, as pills.
class _MadhabFilter extends StatelessWidget {
  const _MadhabFilter({required this.selected, required this.onSelect});

  final String? selected;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    final List<(String, String?, String)> pills = <(String, String?, String)>[
      ('qa_madhab_all', null, tr('All')),
      for (final String m in qaMadhabs) ('qa_madhab_$m', m, _madhab(m)),
    ];
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        itemCount: pills.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, int i) {
          final (String key, String? value, String label) = pills[i];
          final bool on = selected == value;
          return AnimatedContainer(
            key: Key(key),
            duration: const Duration(milliseconds: 200),
            constraints: const BoxConstraints(minWidth: 84),
            decoration: BoxDecoration(
              color: on ? AppTheme.brand : Colors.white,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: on ? AppTheme.brand : AppTheme.slate200),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(99),
                onTap: () => onSelect(value),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Center(
                    child: Text(label, style: AppTheme.ts(14, FontWeight.w700, color: on ? Colors.white : AppTheme.slate900)),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A round letter for a scholar or an unanswered question.
class _Initial extends StatelessWidget {
  const _Initial(this.name);
  final String name;

  @override
  Widget build(BuildContext context) {
    final List<String> words = name.trim().split(RegExp(r'\s+')).where((String w) => w.isNotEmpty).toList();
    final String letter = words.isEmpty ? '?' : words.first.substring(0, 1).toUpperCase();
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: AppTheme.brandSoft, shape: BoxShape.circle),
      child: Text(letter, style: AppTheme.ts(18, FontWeight.w800, color: AppTheme.night)),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(color: AppTheme.brandSoft, borderRadius: BorderRadius.circular(99)),
      child: Text(text, style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.night)),
    );
  }
}

/// One answered question, as a post: who answered, the question, its topics,
/// helpful marks, references and Save.
class _PostCard extends StatelessWidget {
  const _PostCard({
    required this.item,
    required this.saved,
    required this.onTap,
    required this.onHelpful,
    required this.onSave,
    required this.onReport,
  });

  final QaItem item;
  final bool saved;
  final VoidCallback onTap;
  final VoidCallback onHelpful;
  final VoidCallback onSave;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final QaAnswer? a = item.answer;
    final String who = a == null || a.scholar.isEmpty ? tr('A member asked') : a.scholar;
    final String role = a == null
        ? tr('Waiting for a scholar')
        : trArgs('{madhab} scholar', <String, Object>{'madhab': _madhab(a.madhab.isEmpty ? item.madhab : a.madhab)});
    final String when = _ago(item.publishedAt ?? a?.at ?? item.askedAt);
    return Material(
      key: Key('qa_${item.id}'),
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppTheme.slate200.withValues(alpha: 0.8)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 14, 6, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  _Initial(a?.name.isNotEmpty == true ? a!.name : who),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(who,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900)),
                            ),
                            if (a != null) ...<Widget>[
                              const SizedBox(width: 5),
                              const Icon(Icons.verified_rounded, size: 17, color: AppTheme.brand),
                            ],
                          ],
                        ),
                        const SizedBox(height: 1),
                        Text(
                          when.isEmpty ? role : '$role · $when',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    key: Key('qa_menu_${item.id}'),
                    tooltip: tr('More'),
                    icon: const Icon(Icons.more_vert_rounded, color: AppTheme.slate700),
                    onSelected: (String v) => v == 'save' ? onSave() : onReport(),
                    itemBuilder: (_) => <PopupMenuEntry<String>>[
                      PopupMenuItem<String>(value: 'save', child: Text(saved ? tr('Remove from saved') : tr('Save'))),
                      if (a != null) PopupMenuItem<String>(value: 'report', child: Text(tr('Report'))),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Text(
                  item.text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.ts(16, FontWeight.w800, color: AppTheme.slate900, height: 1.35),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  _Pill(_category(item.category)),
                  _Pill(_madhab(item.madhab)),
                  if (item.mine && !item.public) _Pill(tr('Private')),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: <Widget>[
                  TextButton.icon(
                    key: Key('qa_like_${item.id}'),
                    onPressed: a == null ? null : onHelpful,
                    style: TextButton.styleFrom(foregroundColor: item.helpfulByMe ? AppTheme.brand : AppTheme.slate700),
                    icon: Icon(item.helpfulByMe ? Icons.thumb_up_alt_rounded : Icons.thumb_up_alt_outlined, size: 21),
                    label: Text('${item.helpful}', style: AppTheme.ts(14, FontWeight.w600)),
                  ),
                  Expanded(
                    child: a == null
                        ? const SizedBox.shrink()
                        : Row(
                            children: <Widget>[
                              const SizedBox(width: 4),
                              const Icon(Icons.menu_book_outlined, size: 20, color: AppTheme.slate700),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  trArgs('{count} refs', <String, Object>{'count': a.references.length}),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.ts(14, FontWeight.w600, color: AppTheme.slate700),
                                ),
                              ),
                            ],
                          ),
                  ),
                  TextButton.icon(
                    key: Key('qa_save_${item.id}'),
                    onPressed: onSave,
                    style: TextButton.styleFrom(foregroundColor: saved ? AppTheme.brand : AppTheme.slate700),
                    icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, size: 21),
                    label: Text(saved ? tr('Saved') : tr('Save'), style: AppTheme.ts(14, FontWeight.w600)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A scholar who answered, with how many answers; tap to read them.
class _ExpertCard extends StatelessWidget {
  const _ExpertCard({required this.answer, required this.count, required this.onTap});

  final QaAnswer answer;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: Key('qa_expert_${answer.scholar}'),
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: <Widget>[
          _Initial(answer.name.isEmpty ? answer.scholar : answer.name),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(answer.scholar,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.ts(15, FontWeight.w800, color: AppTheme.slate900)),
                    ),
                    const SizedBox(width: 5),
                    const Icon(Icons.verified_rounded, size: 17, color: AppTheme.brand),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  trArgs('{madhab} scholar · {count} answers', <String, Object>{
                    'madhab': _madhab(answer.madhab),
                    'count': count,
                  }),
                  style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppTheme.slate400),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
      child: Column(
        children: <Widget>[
          Icon(icon, size: 36, color: AppTheme.slate300),
          const SizedBox(height: 10),
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.slate500, height: 1.4),
          ),
        ],
      ),
    );
  }
}

/// The madhab and topic of a question, as two small labels.
class _Labels extends StatelessWidget {
  const _Labels(this.item);
  final QaItem item;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: <Widget>[
        _Pill(_madhab(item.madhab)),
        _Pill(_category(item.category)),
        if (item.mine && !item.public) _Pill(tr('Private')),
      ],
    );
  }
}

/// One question, with its answer and references when answered.
class QaDetailScreen extends StatefulWidget {
  const QaDetailScreen({super.key, required this.id});
  final String id;

  @override
  State<QaDetailScreen> createState() => _QaDetailScreenState();
}

class _QaDetailScreenState extends State<QaDetailScreen> {
  QaItem? _item;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final QaItem item = await context.read<AppStore>().qaGet(widget.id);
      if (mounted) setState(() => _item = item);
    } on Object catch (e) {
      if (mounted) setState(() => _error = _failure(e));
    }
  }

  Future<void> _toggleHelpful() async {
    final QaItem item = _item!;
    final bool on = !item.helpfulByMe;
    setState(() {
      _busy = true;
      _item = item.copyWith(helpfulByMe: on, helpful: item.helpful + (on ? 1 : -1));
    });
    try {
      final int count = await context.read<AppStore>().qaHelpful(item.id, on: on);
      if (mounted) setState(() => _item = _item!.copyWith(helpful: count));
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _item = item);
      showAppSnack(context, _failure(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _report() => _reportQa(context, widget.id);

  @override
  Widget build(BuildContext context) {
    final QaItem? item = _item;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(tr('Question'))),
      body: _error != null
          ? ErrorState(message: _error!, onRetry: _load)
          : item == null
          ? const AppSkeleton(rows: 4)
          : ListView(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 32 + tabBarInset(context)),
              children: <Widget>[
                _Labels(item),
                const SizedBox(height: 10),
                SelectableText(
                  item.text,
                  style: AppTheme.ts(17, FontWeight.w800, color: AppTheme.slate900, height: 1.4),
                ),
                const SizedBox(height: 16),
                if (item.isAnswered) ..._answer(item) else _Status(item: item),
              ],
            ),
    );
  }

  List<Widget> _answer(QaItem item) {
    final QaAnswer a = item.answer!;
    return <Widget>[
      AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const CircleAvatar(
                  radius: 18,
                  backgroundColor: AppTheme.brandSoft,
                  child: Icon(Icons.verified_rounded, color: AppTheme.brand, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(a.scholar, style: AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.slate900)),
                      Text(
                        trArgs('Verified scholar · {madhab}', <String, Object>{'madhab': _madhab(a.madhab)}),
                        style: AppTheme.ts(12, FontWeight.w600, color: AppTheme.slate500),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SelectableText(
              a.body,
              key: const Key('qa_answer'),
              style: AppTheme.ts(14.5, FontWeight.w500, color: AppTheme.slate800, height: 1.55),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Text(tr('References'), style: AppTheme.ts(14, FontWeight.w800, color: AppTheme.slate900)),
      const SizedBox(height: 8),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(
          children: <Widget>[
            for (final QaReference r in a.references)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(_referenceIcon(r.type), size: 18, color: AppTheme.brand),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(tr(qaReferenceLabels[r.type] ?? r.type),
                              style: AppTheme.ts(11.5, FontWeight.w700, color: AppTheme.slate500)),
                          SelectableText('${r.source}, ${r.detail}',
                              style: AppTheme.ts(13.5, FontWeight.w600, color: AppTheme.slate800, height: 1.35)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppTheme.slate100, borderRadius: BorderRadius.circular(12)),
        child: Text(
          trArgs(
            'This is the answer of the scholar named above, in the {madhab} madhab. For your own situation, please speak to a local mufti.',
            <String, Object>{'madhab': _madhab(a.madhab)},
          ),
          style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate600, height: 1.4),
        ),
      ),
      const SizedBox(height: 14),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: <Widget>[
          OutlinedButton.icon(
            key: const Key('qa_helpful'),
            onPressed: _busy ? null : _toggleHelpful,
            icon: Icon(item.helpfulByMe ? Icons.thumb_up_alt_rounded : Icons.thumb_up_alt_outlined, size: 18),
            label: Text(item.helpful > 0
                ? trArgs('Helpful ({count})', <String, Object>{'count': item.helpful})
                : tr('Helpful')),
          ),
          TextButton.icon(
            key: const Key('qa_report'),
            onPressed: _report,
            icon: const Icon(Icons.flag_outlined, size: 18),
            label: Text(tr('Report')),
          ),
        ],
      ),
    ];
  }
}

/// Where the member's own unanswered question is.
class _Status extends StatelessWidget {
  const _Status({required this.item});
  final QaItem item;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, String title, String body, Color bg) = switch (item.status) {
      QaStatus.review => (
          Icons.hourglass_top_rounded,
          'Our team is checking your question',
          'Then a scholar of your madhab answers it. We will tell you when the answer is here.',
          AppTheme.infoBg,
        ),
      QaStatus.open || QaStatus.answered || QaStatus.published => (
          Icons.edit_note_rounded,
          'A scholar is answering',
          'We will tell you when the answer is here, in shaa Allah.',
          AppTheme.infoBg,
        ),
      QaStatus.declined => (
          Icons.info_outline_rounded,
          'Your question could not be taken',
          item.declineReason ?? '',
          AppTheme.warningBg,
        ),
      QaStatus.removed => (
          Icons.info_outline_rounded,
          'This answer was taken down',
          'Our team is checking it again.',
          AppTheme.warningBg,
        ),
    };
    return Container(
      key: const Key('qa_status'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: AppTheme.slate800),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(tr(title), style: AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.slate900)),
                if (body.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(tr(body), style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate700, height: 1.4)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Asking: a topic, a madhab, the question, and who may read the answer.
class QaAskScreen extends StatefulWidget {
  const QaAskScreen({super.key});

  @override
  State<QaAskScreen> createState() => _QaAskScreenState();
}

class _QaAskScreenState extends State<QaAskScreen> {
  final TextEditingController _text = TextEditingController();
  String? _topic;
  late String _madhabChoice;
  bool _public = true;
  bool _sending = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _madhabChoice = context.read<AppStore>().qaMadhab;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final String? problem = _topic == null ? 'Choose what your question is about.' : qaQuestionProblem(_text.text);
    setState(() => _problem = problem);
    if (problem != null) return;
    setState(() => _sending = true);
    final AppStore store = context.read<AppStore>();
    try {
      await store.qaAsk(category: _topic!, madhab: _madhabChoice, text: _text.text, public: _public);
      await store.rememberQaMadhab(_madhabChoice);
      if (!mounted) return;
      showSuccessSnack(context, tr('Question sent. Our team checks it first, then a scholar answers.'));
      context.pushReplacement(AppRoutes.qaMine);
    } on Object catch (e) {
      if (mounted) setState(() => _problem = e is BackendException ? e.message : 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(tr('Ask a question'))),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 32 + tabBarInset(context)),
        children: <Widget>[
          _label(Icons.category_outlined, 'What is it about?'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final String c in qaCategories)
                TagChip(_category(c), key: Key('qa_ask_topic_$c'), selected: _topic == c, onTap: () => setState(() => _topic = c)),
            ],
          ),
          if (_topic != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(tr(qaCategoryHints[_topic!] ?? ''),
                style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500, height: 1.35)),
          ],
          const SizedBox(height: 18),
          _label(Icons.mosque_outlined, 'Your madhab'),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final String m in qaMadhabs)
                TagChip(_madhab(m), key: Key('qa_ask_madhab_$m'), selected: _madhabChoice == m, onTap: () => setState(() => _madhabChoice = m)),
            ],
          ),
          const SizedBox(height: 6),
          Text(tr('A scholar of this madhab answers.'),
              style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500)),
          const SizedBox(height: 18),
          _label(Icons.help_outline_rounded, 'Your question'),
          TextField(
            key: const Key('qa_ask_text'),
            controller: _text,
            minLines: 4,
            maxLines: 10,
            maxLength: qaTextMax,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: tr('Write your question. Leave out names, numbers and anything that could identify someone.'),
            ),
          ),
          const SizedBox(height: 10),
          _label(Icons.visibility_outlined, 'Who can read the answer?'),
          _Choice(
            key: const Key('qa_ask_public'),
            selected: _public,
            title: 'Everyone, without your name',
            body: 'It helps others with the same question.',
            onTap: () => setState(() => _public = true),
          ),
          const SizedBox(height: 8),
          _Choice(
            key: const Key('qa_ask_private'),
            selected: !_public,
            title: 'Only me',
            body: 'The answer is shown to you alone.',
            onTap: () => setState(() => _public = false),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppTheme.slate100, borderRadius: BorderRadius.circular(12)),
            child: Text(
              trArgs(
                'Scholars here answer general questions. For your own talaq or khula case, please meet a local mufti or Darul Qaza. You can ask {count} questions a week.',
                <String, Object>{'count': qaPerWeek},
              ),
              style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate600, height: 1.4),
            ),
          ),
          if (_problem != null) ...<Widget>[
            const SizedBox(height: 12),
            Text(tr(_problem!), key: const Key('qa_ask_problem'), style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.danger)),
          ],
          const SizedBox(height: 16),
          PrimaryButton(
            key: const Key('qa_send'),
            label: tr('Send question'),
            icon: Icons.send_rounded,
            progress: _sending,
            onPressed: _sending ? null : _send,
          ),
        ],
      ),
    );
  }

  Widget _label(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: AppTheme.brand),
            const SizedBox(width: 8),
            Flexible(child: Text(tr(text), style: AppTheme.ts(14, FontWeight.w800, color: AppTheme.slate900))),
          ],
        ),
      );
}

class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.selected, required this.title, required this.body, required this.onTap});
  final bool selected;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      borderColor: selected ? AppTheme.brand : null,
      backgroundColor: selected ? AppTheme.brandSoft : null,
      child: Row(
        children: <Widget>[
          Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
              color: selected ? AppTheme.brand : AppTheme.slate400),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(tr(title), style: AppTheme.ts(14, FontWeight.w700, color: AppTheme.slate900)),
                Text(tr(body), style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The member's own questions and where each one is.
class QaMineScreen extends StatefulWidget {
  const QaMineScreen({super.key});

  @override
  State<QaMineScreen> createState() => _QaMineScreenState();
}

class _QaMineScreenState extends State<QaMineScreen> {
  List<QaItem>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final List<QaItem> items = await context.read<AppStore>().qaMine();
      if (mounted) setState(() => _items = items);
    } on Object catch (e) {
      if (mounted) setState(() => _error = _failure(e));
    }
  }

  static (String, Color, Color) _state(QaStatus s) => switch (s) {
        QaStatus.review => ('Being checked', AppTheme.infoBg, AppTheme.info),
        QaStatus.open || QaStatus.answered => ('With a scholar', AppTheme.infoBg, AppTheme.info),
        QaStatus.published => ('Answered', AppTheme.successBg, AppTheme.success),
        QaStatus.declined => ('Not taken', AppTheme.warningBg, AppTheme.warning),
        QaStatus.removed => ('Taken down', AppTheme.warningBg, AppTheme.warning),
      };

  @override
  Widget build(BuildContext context) {
    final List<QaItem>? items = _items;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(title: Text(tr('My questions'))),
      body: _error != null
          ? ErrorState(message: _error!, onRetry: _load)
          : items == null
          ? const AppSkeleton(rows: 3)
          : items.isEmpty
          ? EmptyState(
              icon: Icons.help_outline_rounded,
              title: 'No questions yet',
              body: 'Ask about nikah, married life or deen. A scholar of your madhab answers with references.',
              actionLabel: 'Ask a question',
              onAction: () => context.push(AppRoutes.qaAsk),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.separated(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + tabBarInset(context)),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (BuildContext context, int i) {
                  final QaItem q = items[i];
                  final (String label, Color bg, Color fg) = _state(q.status);
                  return AppCard(
                    key: Key('qa_mine_${q.id}'),
                    padding: const EdgeInsets.all(14),
                    onTap: () async {
                      await context.push(AppRoutes.qaItem(q.id));
                      if (mounted) unawaited(_load());
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(child: _Labels(q)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
                              child: Text(tr(label), style: AppTheme.ts(11, FontWeight.w800, color: fg)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          q.text,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.ts(14, FontWeight.w700, color: AppTheme.slate900, height: 1.35),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
    );
  }
}
