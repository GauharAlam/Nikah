import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app_router.dart';
import '../../data/backend.dart';
import '../../l10n/app_strings.dart';
import '../../models/team_work.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_images.dart';
import '../../widgets/app_snacks.dart';
import '../../widgets/menu_rows.dart';
import 'team_parts.dart';

/// The same sentences as on the admin website (`admin/src/pages/ReviewQueue.tsx`).
const List<String> teamChangeReasons = <String>[
  'Please remove phone numbers, links and social handles from your text.',
  'Please add a clear photo of your face.',
  'Your photos need to show only you.',
  'Please complete your education and work details.',
  'Your name must match your government ID.',
];
const List<String> teamRejectReasons = <String>[
  'This profile does not appear to be genuine.',
  'This profile is not for marriage.',
  'The details do not match the documents provided.',
  'This profile breaks our community guidelines.',
];

/// One member as the team checks them: their photos and words, and, while a
/// version waits, the decision about it. Also opened from a report, only to read.
class TeamProfileScreen extends StatelessWidget {
  const TeamProfileScreen({super.key, required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context) => TeamGate(
        title: tr('Profile'),
        builder: (_) => TeamMemberLoader(
          uid: uid,
          title: tr('Profile'),
          builder: (_, TeamProfile m, Future<void> Function() reload) => _Profile(member: m, reload: reload),
        ),
      );
}

class _Profile extends StatefulWidget {
  const _Profile({required this.member, required this.reload});

  final TeamProfile member;
  final Future<void> Function() reload;

  @override
  State<_Profile> createState() => _ProfileState();
}

class _ProfileState extends State<_Profile> with TeamBusy<_Profile> {
  /// Photos to ask a new one for.
  final Set<String> _flagged = <String>{};

  TeamProfile get m => widget.member;
  String get _first => m.name.trim().isEmpty ? tr('the member') : m.name.trim().split(' ').first;

  Future<void> _decide(String decision, [String reason = '']) async {
    final bool ok = await run((Backend b) => b.reviewProfile(
          m.uid,
          decision: decision,
          version: m.version!,
          reason: reason,
          rejectedPhotos: decision == 'changes' ? _flagged.toList() : const <String>[],
        ));
    if (!mounted) return;
    // Someone else decided, or the member sent a newer version: show that one.
    if (!ok) return unawaited(widget.reload());
    await leave(switch (decision) {
      'approve' => tr('Approved.'),
      'changes' => trArgs('Sent to {name}.', <String, Object>{'name': _first}),
      _ => tr('Rejected.'),
    });
  }

  Future<void> _changes() async {
    final String? reason = await askTeamReason(
      context,
      title: tr('What should they change?'),
      line: m.live
          ? trArgs('{name} sees this message.', <String, Object>{'name': _first})
          : trArgs('{name} sees this message. The profile stays hidden until it is fixed.', <String, Object>{'name': _first}),
      ready: _flagged.isEmpty ? teamChangeReasons : <String>[...teamChangeReasons.skip(1).take(2), teamChangeReasons.first, ...teamChangeReasons.skip(3)],
      send: trArgs('Send to {name}', <String, Object>{'name': _first}),
    );
    if (reason != null && mounted) await _decide('changes', reason);
  }

  Future<void> _reject() async {
    final String? reason = await askTeamReason(
      context,
      title: tr('Why is this rejected?'),
      line: m.isEdit
          ? trArgs('{name} sees this message. Their old profile stays as it is.', <String, Object>{'name': _first})
          : trArgs('{name} sees this message. Nobody sees the profile after this.', <String, Object>{'name': _first}),
      ready: teamRejectReasons,
      send: tr('Reject this profile'),
    );
    if (reason != null && mounted) await _decide('reject', reason);
  }

  Future<void> _hold({required bool hide}) async {
    final bool ok = await run((Backend b) => hide ? b.holdProfile(m.uid, 'Checking the profile') : b.releaseHold(m.uid));
    if (!ok || !mounted) return;
    showSuccessSnack(context, hide ? tr('Hidden. Nobody sees this profile now.') : tr('The profile can be seen again.'));
    await widget.reload();
  }

  @override
  Widget build(BuildContext context) {
    final int files = m.documents.where((TeamDocument d) => d.waiting).length;
    final List<PopupMenuEntry<String>> more = <PopupMenuEntry<String>>[
      if (m.waiting) PopupMenuItem<String>(key: const Key('team_reject'), value: 'reject', child: Text(tr('Reject'))),
      if (m.live && !m.held) PopupMenuItem<String>(key: const Key('team_hide'), value: 'hide', child: Text(tr('Hide the profile now'))),
      if (m.held && m.waiting) PopupMenuItem<String>(key: const Key('team_show_menu'), value: 'show', child: Text(tr('Show the profile again'))),
    ];
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: teamBar(
        context,
        tr('Profile'),
        actions: <Widget>[
          if (more.isNotEmpty)
            PopupMenuButton<String>(
              key: const Key('team_more'),
              enabled: !busy,
              tooltip: tr('More'),
              icon: const Icon(Icons.more_vert_rounded),
              itemBuilder: (_) => more,
              onSelected: (String v) => unawaited(v == 'reject' ? _reject() : _hold(hide: v == 'hide')),
            ),
        ],
      ),
      bottomNavigationBar: _bottom(),
      body: ListView(
        key: const Key('team_profile'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(m.name.isEmpty ? tr('No name') : m.name, style: AppTheme.serif(27, color: AppTheme.night, height: 1.2)),
                    Text(
                      <String>[
                        if (m.age != null) '${m.age}',
                        if (m.fact('gender').isNotEmpty) m.fact('gender') == 'female' ? tr('Woman') : tr('Man'),
                        if (m.waiting) teamProfileKind(m.isEdit ? TeamProfileKind.edit : TeamProfileKind.fresh),
                      ].join(' · '),
                      style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.slate600, height: 1.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: m.live && !m.held ? TeamTag(tr('Live now')) : TeamTag.hidden(tr('Hidden')),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (m.held)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: TeamNote(
                tr('The team, or enough reports, hid this profile. Nobody sees it until you show it again.'),
                icon: Icons.visibility_off_outlined,
                warn: true,
              ),
            ),
          if (m.checks.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: TeamNote(
                m.live ? tr('Look at this before you approve:') : tr('Hidden until you check it:'),
                key: const Key('team_checks'),
                icon: Icons.warning_amber_rounded,
                warn: true,
                points: <String>[for (final String c in m.checks) tr(c)],
              ),
            ),
          if (m.photos.isNotEmpty) ...<Widget>[
            _photos(),
            const SizedBox(height: 14),
          ],
          if (m.documents.isNotEmpty) ...<Widget>[
            MenuGroup(
              children: <Widget>[
                MenuRow(
                  key: const Key('team_open_files'),
                  icon: Icons.badge_outlined,
                  title: m.documents.map((TeamDocument d) => teamFileName(d.type)).join(', '),
                  subtitle: files > 0 ? tr('Waiting for your check') : tr('Nothing here is waiting'),
                  lines: 2,
                  badge: files,
                  onTap: () => unawaited(_openFiles()),
                ),
              ],
            ),
            const SizedBox(height: 14),
          ],
          if (m.fact('aboutMe').isNotEmpty) ...<Widget>[_words(tr('About me'), m.fact('aboutMe')), const SizedBox(height: 12)],
          if (m.fact('familyBackground').isNotEmpty) ...<Widget>[
            _words(tr('Family'), m.fact('familyBackground')),
            const SizedBox(height: 12),
          ],
          if (m.fact('careerDescription').isNotEmpty) ...<Widget>[
            _words(tr('Career'), m.fact('careerDescription')),
            const SizedBox(height: 12),
          ],
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: <Widget>[for (final (String label, String value) in _facts()) TeamFact(label, value)],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openFiles() async {
    await context.push(AppRoutes.teamFiles(m.uid));
    // What was approved there shows here too.
    if (mounted) await widget.reload();
  }

  Widget? _bottom() {
    if (m.waiting) {
      return TeamActions(
        children: <Widget>[
          OutlinedButton(
            key: const Key('team_changes'),
            style: teamOutlined,
            onPressed: busy ? null : () => unawaited(_changes()),
            child: Text(tr('Ask for changes'), textAlign: TextAlign.center),
          ),
          ElevatedButton(
            key: const Key('team_approve'),
            // A photo marked for a new one, and "approve", do not go together.
            onPressed: busy || _flagged.isNotEmpty ? null : () => unawaited(_decide('approve')),
            child: Text(tr('Approve'), textAlign: TextAlign.center),
          ),
        ],
      );
    }
    if (m.held) {
      return TeamActions(
        children: <Widget>[
          ElevatedButton(
            key: const Key('team_show_again'),
            onPressed: busy ? null : () => unawaited(_hold(hide: false)),
            child: Text(tr('Show the profile again'), textAlign: TextAlign.center),
          ),
        ],
      );
    }
    return null;
  }

  Widget _photos() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          height: 168,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: m.photos.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (BuildContext context, int i) => _Photo(
              key: Key('team_photo_$i'),
              photo: m.photos[i],
              number: i + 1,
              flagged: _flagged.contains(m.photos[i].path),
              onZoom: () => unawaited(openTeamPicture(context, m.photos[i].url, m.name)),
              onFlag: m.waiting
                  ? () => setState(() {
                        final String path = m.photos[i].path;
                        if (!_flagged.remove(path)) _flagged.add(path);
                      })
                  : null,
            ),
          ),
        ),
        if (m.waiting) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            _flagged.isEmpty
                ? tr('Tap a photo to ask for a new one.')
                : tr('Now tap Ask for changes. Tap a photo again to keep it.'),
            style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500),
          ),
        ],
      ],
    );
  }

  /// Their own words, with anything that looks like a number or link marked.
  Widget _words(String title, String text) => AppCard(
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: AppTheme.ts(13, FontWeight.w500, color: AppTheme.slate500)),
              const SizedBox(height: 5),
              Text.rich(teamMarked(text, AppTheme.ts(14.5, FontWeight.w500, color: AppTheme.slate900, height: 1.5))),
            ],
          ),
        ),
      );

  List<(String, String)> _facts() {
    String place(List<String> keys) => keys.map(m.fact).where((String s) => s.isNotEmpty).toSet().join(', ');
    String word(String key) => m.fact(key).isEmpty ? '' : tr(m.fact(key));
    final Object? schools = m.facts['almaMaters'];
    return <(String, String)>[
      (tr('Made by'), m.fact('managedBy') == 'family' ? tr('Their family') : m.fact('managedBy').isEmpty ? '' : tr('Themselves')),
      (tr('Marital status'), word('maritalStatus')),
      (tr('Ready to marry'), word('marriageReadiness')),
      (tr('Height'), word('height')),
      (tr('Home'), place(const <String>['homeCity', 'homeState', 'homeCountry'])),
      (tr('Lives in'), m.facts['workSameAsHome'] == false ? place(const <String>['workCity', 'currentState', 'currentCountry']) : ''),
      (tr('Education'), word('qualification')),
      (tr('Studied at'), schools is List ? schools.join(', ') : ''),
      (tr('Work'), <String>[word('profession'), m.fact('company')].where((String s) => s.isNotEmpty).join(', ')),
      (tr('Sect'), <String>[word('sect'), word('madhab')].where((String s) => s.isNotEmpty).join(', ')),
      (tr('Caste'), word('caste')),
      (tr('Family'), <String>[m.fact('familyLocation'), word('familyValues')].where((String s) => s.isNotEmpty).join(', ')),
    ].where(((String, String) f) => f.$2.isNotEmpty).toList();
  }
}

class _Photo extends StatelessWidget {
  const _Photo({super.key, required this.photo, required this.number, required this.flagged, required this.onZoom, this.onFlag});

  final TeamPhoto photo;
  final int number;
  final bool flagged;
  final VoidCallback onZoom;
  final VoidCallback? onFlag;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 132,
      height: 168,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: Semantics(
              button: true,
              selected: flagged,
              label: trArgs('Photo {n}', <String, Object>{'n': number}),
              child: GestureDetector(
                onTap: onFlag ?? onZoom,
                child: Container(
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: flagged ? Border.all(color: AppTheme.danger, width: 3) : null,
                  ),
                  child: AppNetworkImage(url: photo.url, borderRadius: 18, alignment: const Alignment(0, -0.6)),
                ),
              ),
            ),
          ),
          if (flagged)
            Positioned(
              left: 8,
              bottom: 8,
              child: TeamTag.high(tr('New one, please')),
            ),
          Positioned(
            right: 0,
            top: 0,
            child: IconButton(
              tooltip: tr('Make it bigger'),
              onPressed: onZoom,
              icon: const DecoratedBox(
                decoration: BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                child: Padding(padding: EdgeInsets.all(6), child: Icon(Icons.zoom_out_map_rounded, size: 16, color: Colors.white)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
