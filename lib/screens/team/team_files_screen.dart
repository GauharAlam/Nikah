import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/backend.dart';
import '../../l10n/app_strings.dart';
import '../../models/team_work.dart';
import '../../providers/app_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_images.dart';
import '../../widgets/app_snacks.dart';
import '../../widgets/qa_parts.dart' show qaFailure;
import 'team_parts.dart';

const String _live = 'live-photo';
const String _id = 'name-proof';

/// The same sentences as on the admin website (`admin/src/pages/Documents.tsx`).
const Map<String, String> teamFileReasons = <String, String>{
  'The document is blurry or cut off. Please upload a clear photo of the whole page.': 'file',
  'The name on the document does not match your profile.': 'file',
  'This document type is not accepted. Please upload a government ID.': _id,
  'The document appears to be edited.': 'file',
  'Your face is not clear in the live photo. Please take it again in good light.': _live,
};

List<String> _reasonsFor(String type) => <String>[
      for (final MapEntry<String, String> r in teamFileReasons.entries)
        if (r.value == type || (r.value == 'file' && type != _live)) r.key,
    ];

/// The ID and live photo of a member next to their profile photo: is it the
/// same person? Other documents that wait are under them. Opening this page
/// opens the files, and the server writes that in the audit log.
class TeamFilesScreen extends StatelessWidget {
  const TeamFilesScreen({super.key, required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context) => TeamGate(
        title: tr('ID and live photo'),
        builder: (_) => TeamMemberLoader(
          uid: uid,
          title: tr('ID and live photo'),
          builder: (_, TeamProfile m, Future<void> Function() reload) => _Files(member: m, reload: reload),
        ),
      );
}

class _Files extends StatefulWidget {
  const _Files({required this.member, required this.reload});

  final TeamProfile member;
  final Future<void> Function() reload;

  @override
  State<_Files> createState() => _FilesState();
}

class _FilesState extends State<_Files> with TeamBusy<_Files> {
  /// Links by kind of document. They work for five minutes.
  final Map<String, List<String>> _links = <String, List<String>>{};
  final Map<String, String> _failed = <String, String>{};

  TeamProfile get m => widget.member;
  String get _first => m.name.trim().isEmpty ? tr('the member') : m.name.trim().split(' ').first;

  /// The ID and live photo, and everything else that waits.
  List<TeamDocument> get _shown => <TeamDocument>[
        for (final TeamDocument d in m.documents)
          if (d.count > 0 && (d.type == _live || d.type == _id || d.waiting)) d,
      ];
  List<TeamDocument> get _both => _shown.where((TeamDocument d) => d.waiting && (d.type == _live || d.type == _id)).toList();

  @override
  void initState() {
    super.initState();
    for (final TeamDocument d in _shown) {
      unawaited(_open(d));
    }
  }

  @override
  void didUpdateWidget(_Files old) {
    super.didUpdateWidget(old);
    // They sent a new file meanwhile.
    for (final TeamDocument d in _shown) {
      if (old.member.document(d.type)?.upload != d.upload) unawaited(_open(d));
    }
  }

  Future<void> _open(TeamDocument d) async {
    try {
      final List<String> links = await context.read<AppStore>().backend!.documentUrls(m.uid, d.type, upload: d.upload.isEmpty ? null : d.upload);
      if (!mounted) return;
      setState(() {
        _links[d.type] = links;
        _failed.remove(d.type);
      });
    } on Object catch (e) {
      if (mounted) setState(() => _failed[d.type] = qaFailure(e));
    }
  }

  Future<void> _approve(List<TeamDocument> documents) async {
    final bool ok = await run((Backend b) async {
      for (final TeamDocument d in documents) {
        await b.reviewDocument(m.uid, d.type, decision: 'approve', upload: d.upload.isEmpty ? null : d.upload);
      }
    });
    await _after(ok, tr('Approved.'));
  }

  Future<void> _askNew(List<TeamDocument> documents) async {
    final TeamDocument? d = documents.length == 1 ? documents.first : await _which(documents);
    if (d == null || !mounted) return;
    final String? reason = await askTeamReason(
      context,
      title: trArgs('What is wrong with the {file}?', <String, Object>{'file': teamFileName(d.type)}),
      line: trArgs('{name} sees this message and can send a new one.', <String, Object>{'name': _first}),
      ready: _reasonsFor(d.type),
      send: trArgs('Send to {name}', <String, Object>{'name': _first}),
    );
    if (reason == null || !mounted) return;
    final bool ok = await run((Backend b) =>
        b.reviewDocument(m.uid, d.type, decision: 'resubmit', reason: reason, upload: d.upload.isEmpty ? null : d.upload));
    await _after(ok, trArgs('Sent to {name}.', <String, Object>{'name': _first}));
  }

  /// Leaves when nothing waits any more, or shows what is left.
  Future<void> _after(bool ok, String message) async {
    if (!mounted) return;
    setState(() => busy = true);
    await widget.reload();
    // The new state of the member is here once the page is drawn with it.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    if (ok && !_shown.any((TeamDocument d) => d.waiting)) return leave(message);
    setState(() => busy = false);
    if (ok) showSuccessSnack(context, message);
  }

  Future<TeamDocument?> _which(List<TeamDocument> documents) => showModalBottomSheet<TeamDocument>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.white,
        builder: (BuildContext context) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Text(tr('Which one do you need again?'), style: AppTheme.serif(22, color: AppTheme.night)),
                ),
                for (final TeamDocument d in documents)
                  ListTile(
                    key: Key('team_again_${d.type}'),
                    leading: Icon(d.type == _live ? Icons.photo_camera_front_outlined : Icons.badge_outlined, color: AppTheme.brand),
                    title: Text(teamFileName(d.type), style: AppTheme.ts(15, FontWeight.w700, color: AppTheme.slate900)),
                    onTap: () => Navigator.of(context).pop(d),
                  ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final List<TeamDocument> both = _both;
    final TeamDocument? live = m.document(_live);
    final TeamDocument? id = m.document(_id);
    final List<TeamDocument> others = _shown.where((TeamDocument d) => d.type != _live && d.type != _id).toList();
    final TeamCapture? taken = live?.capture;
    final int earlier = m.documents.fold(0, (int n, TeamDocument d) => n + d.earlier);
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: teamBar(context, tr('ID and live photo')),
      bottomNavigationBar: both.isEmpty
          ? null
          : TeamActions(
              children: <Widget>[
                OutlinedButton(
                  key: const Key('team_ask_new'),
                  style: teamOutlined,
                  onPressed: busy ? null : () => unawaited(_askNew(both)),
                  child: Text(tr('Ask for a new one'), textAlign: TextAlign.center),
                ),
                ElevatedButton(
                  key: const Key('team_match'),
                  // Nobody approves what did not open.
                  onPressed: busy || !both.every((TeamDocument d) => _links[d.type]?.isNotEmpty ?? false)
                      ? null
                      : () => unawaited(_approve(both)),
                  child: Text(both.length == 2 ? tr('Both match') : tr('It matches'), textAlign: TextAlign.center),
                ),
              ],
            ),
      body: ListView(
        key: const Key('team_files'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: <Widget>[
          Text(tr('Is it the same person?'), style: AppTheme.serif(27, color: AppTheme.night, height: 1.2)),
          Text(
            nameAndAge(m.name, m.age),
            style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.slate600, height: 1.5),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: _Face(
                  label: tr('Profile'),
                  child: m.photos.isEmpty
                      ? _Empty(tr('No photo'))
                      : _Picture(url: m.photos.first.url, name: tr('Profile'), height: 168),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: _Face(label: tr('Live photo'), child: _file(live, 168))),
            ],
          ),
          const SizedBox(height: 14),
          _Face(label: tr('Government ID'), child: _file(id, 190, whole: true)),
          const SizedBox(height: 14),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            child: Column(
              children: <Widget>[
                TeamFact(tr('Name'), m.name.isEmpty ? tr('No name') : m.name),
                if (m.born != null) TeamFact(tr('Born'), DateFormat('d MMMM y').format(m.born!)),
                if (taken?.at != null)
                  TeamFact(
                    tr('Live photo'),
                    <String>[
                      DateFormat('d MMM y, h:mm a').format(taken!.at!),
                      if (taken.place.isNotEmpty) taken.place,
                    ].join(', '),
                  ),
                if (taken?.mocked ?? false) TeamFact(tr('Place'), tr('This phone gave a made-up place. Look closely.'), warn: true),
              ],
            ),
          ),
          for (final TeamDocument d in others) ...<Widget>[
            const SizedBox(height: 18),
            _Face(label: teamFileName(d.type), child: _file(d, 210, whole: true)),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    key: Key('team_ask_${d.type}'),
                    style: teamOutlined,
                    onPressed: busy ? null : () => unawaited(_askNew(<TeamDocument>[d])),
                    child: Text(tr('Ask for a new one'), textAlign: TextAlign.center),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    key: Key('team_ok_${d.type}'),
                    style: teamOutlined,
                    onPressed: busy || !(_links[d.type]?.isNotEmpty ?? false) ? null : () => unawaited(_approve(<TeamDocument>[d])),
                    child: Text(tr('Approve'), textAlign: TextAlign.center),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.history_rounded, size: 16, color: AppTheme.slate500)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  <String>[
                    tr('That you opened these files is written in the audit log.'),
                    if (earlier > 0) tr('Earlier uploads are on the admin website.'),
                  ].join(' '),
                  style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate500, height: 1.45),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// A document as it opened: one picture, several, or a PDF to open outside.
  Widget _file(TeamDocument? d, double height, {bool whole = false}) {
    if (d == null || d.count == 0) return SizedBox(height: height, child: _Empty(tr('Not sent yet')));
    final String? failed = _failed[d.type];
    if (failed != null) {
      return SizedBox(
        height: height,
        child: _Empty(failed, onTap: () {
          setState(() => _failed.remove(d.type));
          unawaited(_open(d));
        }),
      );
    }
    final List<String>? links = _links[d.type];
    if (links == null) return SizedBox(height: height, child: const Center(child: CircularProgressIndicator()));
    return Column(
      children: <Widget>[
        for (int i = 0; i < links.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: 8),
          if (Uri.parse(links[i]).path.toLowerCase().endsWith('.pdf'))
            _Pdf(name: links.length == 1 ? teamFileName(d.type) : '${teamFileName(d.type)} ${i + 1}', url: links[i])
          else
            _Picture(url: links[i], name: teamFileName(d.type), height: height, whole: whole),
        ],
        if (d.approved) ...<Widget>[
          const SizedBox(height: 6),
          TeamTag(tr('Checked before')),
        ],
      ],
    );
  }
}

class _Face extends StatelessWidget {
  const _Face({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
        children: <Widget>[
          child,
          const SizedBox(height: 7),
          Text(label, textAlign: TextAlign.center, style: AppTheme.ts(13, FontWeight.w700, color: AppTheme.slate900)),
        ],
      );
}

class _Picture extends StatelessWidget {
  const _Picture({required this.url, required this.name, required this.height, this.whole = false});

  final String url;
  final String name;
  final double height;

  /// An ID is shown whole. A face may be cropped.
  final bool whole;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: trArgs('{file}, make it bigger', <String, Object>{'file': name}),
        child: GestureDetector(
          onTap: () => unawaited(openTeamPicture(context, url, name)),
          child: Container(
            height: height,
            width: double.infinity,
            decoration: BoxDecoration(color: AppTheme.slate100, borderRadius: BorderRadius.circular(18)),
            clipBehavior: Clip.antiAlias,
            child: AppNetworkImage(
              url: url,
              fit: whole ? BoxFit.contain : BoxFit.cover,
              alignment: whole ? Alignment.center : const Alignment(0, -0.6),
              errorIcon: Icons.broken_image_outlined,
            ),
          ),
        ),
      );
}

class _Pdf extends StatelessWidget {
  const _Pdf({required this.name, required this.url});

  final String name;
  final String url;

  @override
  Widget build(BuildContext context) => AppCard(
        onTap: () => unawaited(launchUrl(Uri.parse(url), mode: LaunchMode.inAppBrowserView)),
        child: Row(
          children: <Widget>[
            const Icon(Icons.picture_as_pdf_outlined, color: AppTheme.brand),
            const SizedBox(width: 12),
            Expanded(child: Text(name, style: AppTheme.ts(14, FontWeight.w700, color: AppTheme.slate900))),
            Text(tr('Open'), style: AppTheme.ts(13, FontWeight.w700, color: AppTheme.goldDeep)),
          ],
        ),
      );
}

/// Where a picture would be, with why it is not there.
class _Empty extends StatelessWidget {
  const _Empty(this.text, {this.onTap});

  final String text;

  /// Tries again.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppTheme.slate100,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: double.infinity,
            height: 168,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(onTap == null ? Icons.image_not_supported_outlined : Icons.refresh_rounded, color: AppTheme.slate500),
                  const SizedBox(height: 6),
                  Flexible(
                    child: Text(
                      text,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 4,
                      style: AppTheme.ts(12.5, FontWeight.w600, color: AppTheme.slate600, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
