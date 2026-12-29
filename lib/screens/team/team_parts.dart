/// Pieces the pages of the Nikah team share.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app_router.dart';
import '../../data/backend.dart';
import '../../l10n/app_strings.dart';
import '../../models/team_work.dart';
import '../../providers/app_store.dart';
import '../../services/team_lock.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_images.dart';
import '../../widgets/app_snacks.dart';
import '../../widgets/load_states.dart';
import '../../widgets/qa_parts.dart' show qaAgo, qaFailure;

/// Builds [builder] only after the phone confirmed its owner. Every page with
/// a member on it stands behind this, also one opened from a notification.
/// Nothing is loaded before, so no ID is opened by a page nobody saw.
class TeamGate extends StatefulWidget {
  const TeamGate({super.key, required this.title, required this.builder, this.actions = const <Widget>[]});

  /// The title over the lock.
  final String title;
  final List<Widget> actions;
  final WidgetBuilder builder;

  @override
  State<TeamGate> createState() => _TeamGateState();
}

class _TeamGateState extends State<TeamGate> with WidgetsBindingObserver {
  late final TeamLock _lock = context.read<AppStore>().teamLock;
  bool _asking = false;
  bool _noPhoneLock = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lock.enter();
    _lock.addListener(_changed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lock.removeListener(_changed);
    _lock.leave();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _lock.paused();
    if (state == AppLifecycleState.resumed) _lock.resumed();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _open() async {
    if (_asking) return;
    setState(() => _asking = true);
    final LockAnswer answer = await _lock.open();
    if (!mounted) return;
    setState(() {
      _asking = false;
      _noPhoneLock = answer == LockAnswer.noPhoneLock;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.session});
    // The role went away while the page was open. The router leads them out.
    if (!store.isReviewer) return const Scaffold(backgroundColor: AppTheme.paper);
    if (_lock.isOpen) return widget.builder(context);
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: teamBar(context, widget.title, actions: widget.actions),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - 40),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  const SizedBox(height: 40),
                  Column(
                    children: <Widget>[
                      Container(
                        width: 104,
                        height: 104,
                        decoration: const BoxDecoration(color: AppTheme.brandSoft, shape: BoxShape.circle),
                        child: const Icon(Icons.fingerprint_rounded, size: 58, color: AppTheme.brand),
                      ),
                      const SizedBox(height: 26),
                      Text(tr('Is it you?'), textAlign: TextAlign.center, style: AppTheme.serif(28, color: AppTheme.night)),
                      const SizedBox(height: 10),
                      Text(
                        tr("The next page has members' photos and IDs. Use your fingerprint or the PIN of this phone."),
                        textAlign: TextAlign.center,
                        style: AppTheme.ts(14.5, FontWeight.w500, color: AppTheme.slate600, height: 1.5),
                      ),
                      if (_noPhoneLock) ...<Widget>[
                        const SizedBox(height: 18),
                        TeamNote(
                          tr('This phone has no screen lock. Set a PIN or fingerprint in the settings of the phone first.'),
                          key: const Key('team_no_phone_lock'),
                          icon: Icons.phonelink_lock_rounded,
                          warn: true,
                        ),
                      ],
                      const SizedBox(height: 40),
                    ],
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      key: const Key('team_unlock'),
                      onPressed: _asking ? null : () => unawaited(_open()),
                      child: Text(tr('Open the team page'), textAlign: TextAlign.center),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opened from a notification there may be no page behind this one, so the
/// arrow leads to the list.
AppBar teamBar(BuildContext context, String title, {List<Widget> actions = const <Widget>[]}) {
  final bool home = GoRouterState.of(context).uri.path == AppRoutes.team;
  final AppStore store = context.read<AppStore>();
  final bool back = context.canPop();
  return AppBar(
    title: Text(title),
    automaticallyImplyLeading: false,
    // For someone who is only here for the team, the list is the first page.
    leading: !back && home && !store.hasMemberProfile
        ? null
        : IconButton(
            key: const Key('team_back'),
            tooltip: tr('Back'),
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => back
                ? context.pop()
                : context.go(home ? AppRoutes.homeProfile : AppRoutes.team),
          ),
    actions: <Widget>[...actions, const SizedBox(width: 6)],
  );
}

/// Runs one decision with its buttons off, and shows why it failed if it did.
mixin TeamBusy<T extends StatefulWidget> on State<T> {
  bool busy = false;

  Future<bool> run(Future<void> Function(Backend server) decision) async {
    if (busy) return false;
    setState(() => busy = true);
    try {
      await context.read<AppStore>().teamDecide(decision);
      return true;
    } on Object catch (e) {
      if (mounted) showAppSnack(context, qaFailure(e));
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// Leaves a finished piece of work: to the page it was opened from, or the
  /// list. The buttons stay off, and the page keeps what it shows, until it is
  /// gone.
  Future<void> leave(String message) async {
    setState(() => busy = true);
    showSuccessSnack(context, message);
    // The router makes its pages anew after every change of the store, and the
    // list has just changed. A page closed before they are drawn comes back.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    context.canPop() ? context.pop() : context.go(AppRoutes.team);
  }
}

/// Loads one member, and again after a decision.
class TeamMemberLoader extends StatefulWidget {
  const TeamMemberLoader({super.key, required this.uid, required this.title, required this.builder});

  final String uid;
  final String title;
  final Widget Function(BuildContext context, TeamProfile member, Future<void> Function() reload) builder;

  @override
  State<TeamMemberLoader> createState() => _TeamMemberLoaderState();
}

class _TeamMemberLoaderState extends State<TeamMemberLoader> {
  TeamProfile? _member;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final TeamProfile member = await context.read<AppStore>().backend!.getTeamProfile(widget.uid);
      if (mounted) {
        setState(() {
          _member = member;
          _error = null;
        });
      }
    } on Object catch (e) {
      if (!mounted) return;
      if (_member != null) return showAppSnack(context, qaFailure(e));
      setState(() => _error = qaFailure(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final TeamProfile? member = _member;
    if (member != null) return widget.builder(context, member, _load);
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: teamBar(context, widget.title),
      body: _error == null
          ? const AppSkeleton(rows: 4)
          : ErrorState(
              message: _error!,
              onRetry: () {
                setState(() => _error = null);
                unawaited(_load());
              },
            ),
    );
  }
}

/// What someone sees who opens a piece of work that is finished, such as from
/// an old notification.
class TeamGone extends StatelessWidget {
  const TeamGone({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: teamBar(context, title),
      body: Center(
        child: SingleChildScrollView(
          key: const Key('team_gone'),
          padding: const EdgeInsets.all(28),
          child: Column(
            children: <Widget>[
              const TeamTick(),
              const SizedBox(height: 20),
              Text(tr('This is done'), textAlign: TextAlign.center, style: AppTheme.serif(24, color: AppTheme.night)),
              const SizedBox(height: 8),
              Text(
                tr('You or someone else on the team has already finished it.'),
                textAlign: TextAlign.center,
                style: AppTheme.ts(14, FontWeight.w500, color: AppTheme.slate600, height: 1.5),
              ),
              const SizedBox(height: 22),
              OutlinedButton(
                key: const Key('team_gone_list'),
                style: teamOutlined,
                onPressed: () => context.go(AppRoutes.team),
                child: Text(tr('See what is waiting')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TeamTick extends StatelessWidget {
  const TeamTick({super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: 92,
        height: 92,
        decoration: const BoxDecoration(color: AppTheme.brandSoft, shape: BoxShape.circle),
        child: const Icon(Icons.done_all_rounded, size: 44, color: AppTheme.brand),
      );
}

/// A short word about the state of someone: red for a serious report, brown
/// for hidden, green for the rest.
class TeamTag extends StatelessWidget {
  const TeamTag(this.text, {super.key}) : _ink = AppTheme.goldDeep, _fill = AppTheme.brandSoft;
  const TeamTag.high(this.text, {super.key}) : _ink = AppTheme.dangerInk, _fill = AppTheme.dangerBg;
  const TeamTag.hidden(this.text, {super.key}) : _ink = AppTheme.warningInk, _fill = AppTheme.warningBg;

  final String text;
  final Color _ink;
  final Color _fill;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: _fill, borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: AppTheme.ts(11.5, FontWeight.w700, color: _ink)),
      );
}

/// A calm note on a soft panel. [warn] is for something to look at with care.
class TeamNote extends StatelessWidget {
  const TeamNote(this.text, {super.key, this.icon = Icons.info_outline_rounded, this.warn = false, this.points = const <String>[]});

  final String text;
  final IconData icon;
  final bool warn;

  /// Each on a line of its own under [text].
  final List<String> points;

  @override
  Widget build(BuildContext context) {
    final Color ink = warn ? AppTheme.warningInk : AppTheme.goldDeep;
    final TextStyle style = AppTheme.ts(13, FontWeight.w600, color: ink, height: 1.45);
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (text.isNotEmpty) Text(text, style: style),
                for (final String p in points)
                  Padding(
                    padding: EdgeInsets.only(top: text.isEmpty && identical(p, points.first) ? 0 : 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('•  ', style: style),
                        Expanded(child: Text(p, style: style)),
                      ],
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

/// The quieter button of these pages.
final ButtonStyle teamOutlined = OutlinedButton.styleFrom(
  foregroundColor: AppTheme.goldDeep,
  minimumSize: const Size(48, 50),
  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
);

/// The two answers at the bottom of a page, under everything there is to read.
class TeamActions extends StatelessWidget {
  const TeamActions({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppTheme.slate200))),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            children: <Widget>[
              for (int i = 0; i < children.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: children[i]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One thing written about a member: what it is on the left, their words on the right.
class TeamFact extends StatelessWidget {
  const TeamFact(this.label, this.value, {super.key, this.warn = false});

  final String label;
  final String value;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(flex: 3, child: Text(label, style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate500, height: 1.35))),
          const SizedBox(width: 10),
          Expanded(
            flex: 7,
            child: Text(value, style: AppTheme.ts(13.5, FontWeight.w700, color: warn ? AppTheme.dangerInk : AppTheme.slate900, height: 1.35)),
          ),
        ],
      ),
    );
  }
}

/// Numbers, links and handles, which members may not write in their profile.
final RegExp teamContactWords = RegExp(
  r'(\+?\d[\d\s().-]{7,}\d)|(https?://\S+)|(www\.\S+)|([^\s@]+@[^\s@]+\.[a-z]{2,})|(@[A-Za-z0-9_.]{3,})',
  caseSensitive: false,
);

/// [text] with [teamContactWords] marked, so the eye finds them at once.
TextSpan teamMarked(String text, TextStyle style) {
  final List<InlineSpan> parts = <InlineSpan>[];
  int from = 0;
  for (final RegExpMatch m in teamContactWords.allMatches(text)) {
    if (m.start > from) parts.add(TextSpan(text: text.substring(from, m.start)));
    parts.add(TextSpan(
      text: m[0],
      style: const TextStyle(backgroundColor: AppTheme.warningBg, color: AppTheme.warningInk, fontWeight: FontWeight.w800),
    ));
    from = m.end;
  }
  if (from < text.length) parts.add(TextSpan(text: text.substring(from)));
  return TextSpan(style: style, children: parts);
}

/// Asks what to tell the member: a ready sentence, or their own words. Null
/// when closed without sending. The ready ones go out in English, and the
/// member's app shows them in their language.
Future<String?> askTeamReason(
  BuildContext context, {
  required String title,
  required String line,
  required List<String> ready,
  required String send,
}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (_) => _ReasonSheet(title: title, line: line, ready: ready, send: send),
    );

class _ReasonSheet extends StatefulWidget {
  const _ReasonSheet({required this.title, required this.line, required this.ready, required this.send});

  final String title;
  final String line;
  final List<String> ready;
  final String send;

  @override
  State<_ReasonSheet> createState() => _ReasonSheetState();
}

class _ReasonSheetState extends State<_ReasonSheet> {
  final TextEditingController _own = TextEditingController();
  String? _picked;

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  String get _reason => _own.text.trim().isNotEmpty ? _own.text.trim() : _picked ?? '';

  @override
  Widget build(BuildContext context) {
    final bool own = _own.text.trim().isNotEmpty;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(widget.title, style: AppTheme.serif(24, color: AppTheme.night)),
            const SizedBox(height: 4),
            Text(widget.line, style: AppTheme.ts(13.5, FontWeight.w500, color: AppTheme.slate600, height: 1.45)),
            const SizedBox(height: 14),
            for (int i = 0; i < widget.ready.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _ReadyReason(
                  key: Key('team_reason_$i'),
                  text: tr(widget.ready[i]),
                  on: !own && _picked == widget.ready[i],
                  onTap: () => setState(() {
                    _picked = widget.ready[i];
                    _own.clear();
                  }),
                ),
              ),
            const SizedBox(height: 2),
            TextField(
              key: const Key('team_reason_own'),
              controller: _own,
              minLines: 1,
              maxLines: 4,
              maxLength: 300,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(hintText: tr('Or write your own words'), counterText: ''),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              key: const Key('team_reason_send'),
              onPressed: _reason.isEmpty ? null : () => Navigator.of(context).pop(_reason),
              child: Text(widget.send, textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReadyReason extends StatelessWidget {
  const _ReadyReason({super.key, required this.text, required this.on, required this.onTap});

  final String text;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: on,
      button: true,
      child: Material(
        color: on ? AppTheme.brandSoft : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: on ? AppTheme.brand : AppTheme.slate200, width: on ? 1.6 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
            child: Row(
              children: <Widget>[
                Icon(on ? Icons.check_circle_rounded : Icons.circle_outlined, size: 21, color: on ? AppTheme.brand : AppTheme.slate400),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(text, style: AppTheme.ts(13.5, on ? FontWeight.w700 : FontWeight.w500, color: AppTheme.slate900, height: 1.4)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A picture on the whole screen, to pinch and move.
Future<void> openTeamPicture(BuildContext context, String url, String name) => Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (BuildContext context) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text(name, style: AppTheme.ts(16, FontWeight.w700, color: Colors.white)),
          ),
          body: SizedBox.expand(
            child: InteractiveViewer(
              key: const Key('team_picture'),
              maxScale: 6,
              child: AppNetworkImage(url: url, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );

/// "New profile", "Changes to a live profile" or "New files".
String teamProfileKind(TeamProfileKind kind) => switch (kind) {
      TeamProfileKind.fresh => tr('New profile'),
      TeamProfileKind.edit => tr('Changes'),
      TeamProfileKind.files => tr('New files'),
    };

/// The name of a kind of document.
String teamFileName(String type) => switch (type) {
      'live-photo' => tr('Live photo'),
      'name-proof' => tr('Government ID'),
      'education-proof' => tr('Education proof'),
      'employment-proof' => tr('Work proof'),
      _ => tr('Document'),
    };

String teamKindAndTime(String kind, DateTime? at) =>
    <String>[kind, qaAgo(at)].where((String s) => s.isNotEmpty).join(' · ');
