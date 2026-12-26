// Verification screen: trust header with the verified pill, benefits list,
// per-document cards and FAQs.
import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../app_router.dart';
import '../config/app_config.dart';
import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../models/verification_doc.dart';
import '../providers/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_card.dart';
import '../widgets/app_snacks.dart';
import '../widgets/live_photo.dart';
import '../widgets/upload_progress.dart';

/// Full-screen verification checklist (route: /profile/verify).
class VerificationScreen extends StatelessWidget {
  const VerificationScreen({super.key});

  static const int _maxBytes = 10 * 1024 * 1024;

  /// Asks where the file comes from. Returns local paths, or null if cancelled.
  Future<List<String>?> _choose(BuildContext context) async {
    final String? source = await showModalBottomSheet<String>(
      context: context,
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              key: const Key('doc_camera'),
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(tr('Take a photo')),
              onTap: () => Navigator.of(ctx).pop('camera'),
            ),
            ListTile(
              key: const Key('doc_gallery'),
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(tr('Choose photos')),
              onTap: () => Navigator.of(ctx).pop('gallery'),
            ),
            ListTile(
              key: const Key('doc_file'),
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: Text(tr('Choose a PDF')),
              onTap: () => Navigator.of(ctx).pop('file'),
            ),
          ],
        ),
      ),
    );
    switch (source) {
      case 'camera':
        final XFile? photo = await ImagePicker().pickImage(source: ImageSource.camera);
        return photo == null ? null : <String>[photo.path];
      case 'gallery':
        final List<XFile> files = await ImagePicker().pickMultiImage(limit: 2);
        return files.take(2).map((XFile f) => f.path).toList();
      case 'file':
        final List<PlatformFile> picked = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: <String>['pdf'],
        );
        final String? path = picked.isEmpty ? null : picked.first.path;
        return path == null ? null : <String>[path];
    }
    return null;
  }

  /// Size is checked here for a quick answer; Storage rules enforce it.
  Future<bool> _tooLarge(List<String> paths) async {
    for (final String p in paths) {
      if (await File(p).length() > _maxBytes) return true;
    }
    return false;
  }

  Future<bool> _preview(BuildContext context, VerificationDoc doc, List<String> paths) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr(doc.title)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final String p in paths)
              p.toLowerCase().endsWith('.pdf')
                  ? ListTile(
                      leading: const Icon(Icons.picture_as_pdf_outlined),
                      title: Text(p.split('/').last),
                    )
                  : Image.file(File(p), height: 160, fit: BoxFit.contain),
            const SizedBox(height: 8),
            Text(tr('Only our review team can open this file. It is never shown to members.')),
          ],
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('Cancel'))),
          FilledButton(
            key: const Key('doc_confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('Upload')),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _upload(
    BuildContext context,
    AppStore store,
    VerificationDoc doc,
  ) async {
    final List<String>? paths = await _choose(context);
    if (paths == null || paths.isEmpty || !context.mounted) return;
    if (await _tooLarge(paths)) {
      if (context.mounted) showAppSnack(context, 'Files must be under 10 MB.');
      return;
    }
    if (!context.mounted || !await _preview(context, doc, paths)) return;
    if (!context.mounted) return;
    try {
      await runUpload<void>(
        context,
        title: trArgs('Uploading {doc}…', <String, Object>{'doc': tr(doc.title)}),
        files: paths.length,
        task: (UploadReport report) => store.uploadVerificationDoc(doc.id, paths, onProgress: report),
      );
      if (context.mounted) {
        showSuccessSnack(
          context,
          AppConfig.isDemo
              ? 'Demo build: nothing was uploaded.'
              : trArgs('{doc} uploaded. Our team will review it.', <String, Object>{'doc': tr(doc.title)}),
        );
      }
    } on BackendException catch (e) {
      if (context.mounted) showAppSnack(context, e.message);
    } on Object {
      if (context.mounted) showAppSnack(context, 'Upload failed. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    // Opened with nothing underneath, for example from a link, back goes home
    // instead of closing the app.
    final bool canPop = Navigator.of(context).canPop();
    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) _goHome(context);
      },
      child: _page(context, canPop),
    );
  }

  void _goHome(BuildContext context) {
    GoRouter.maybeOf(context)?.go(AppRoutes.homeDiscovery);
  }

  Widget _page(BuildContext context, bool canPop) {
    final AppStore store = context.watch<AppStore>();
    final List<VerificationDoc> docs = store.verificationDocs;
    final bool anyUploaded = docs.any((VerificationDoc d) => !d.status.needsUpload);
    // Back to where they came from, such as the profile steps, to carry on.
    void leave() => canPop ? Navigator.of(context).pop() : _goHome(context);

    return Scaffold(
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: PrimaryButton(
            key: const Key('verification_continue'),
            label: anyUploaded ? tr('Continue') : tr('Do this later'),
            icon: anyUploaded ? Icons.arrow_forward_rounded : null,
            onPressed: leave,
          ),
        ),
      ),
      backgroundColor: AppTheme.paper,
      appBar: AppBar(
        centerTitle: true,
        leading: canPop
            ? null
            : BackButton(
                key: const Key('verification_back'),
                onPressed: () => _goHome(context),
              ),
        title: Text(tr('Verification')),
      ),
      // A short page: build it whole, so every document card exists at once.
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 26),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _TrustHero(
            progress: store.verificationProgress,
            verified: store.isVerifiedMember,
            // Only required documents count towards the badge, as in the percent.
            approved: docs
                .where((VerificationDoc d) => d.isRequired && d.status == VerificationDocStatus.approved)
                .length,
            total: docs.where((VerificationDoc d) => d.isRequired).length,
          ),
          const SizedBox(height: 14),

          // ── Why verify ──────────────────────────────────────────────────
          AppCard(
            radius: 20,
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              children: <Widget>[
                _BenefitRow(
                  icon: Icons.verified_user_outlined,
                  title: tr('Prove you are who you say you are'),
                  body: tr('ID and education documents reviewed by our team.'),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: AppTheme.slate100),
                ),
                _BenefitRow(
                  icon: Icons.favorite_outline_rounded,
                  title: tr('Build confidence with serious seekers'),
                  body: tr('A badge on your profile shows our team reviewed your documents.'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          // ── Steps ───────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(tr('Verification Steps'), style: AppTheme.serif(20, color: AppTheme.night)),
                const SizedBox(height: 3),
                Text(
                  tr('Upload your documents below to complete verification.'),
                  style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          for (final (int i, VerificationDoc doc) in docs.indexed) ...<Widget>[
            _DocCard(
              doc: doc,
              step: i + 1,
              onTap: () {
                if (doc.id == VerificationDoc.livePhoto && doc.status.needsUpload) {
                  unawaited(takeLivePhoto(context, store, announce: true));
                } else if (doc.status.needsUpload) {
                  unawaited(_upload(context, store, doc));
                } else if (doc.status.isWaiting) {
                  showAppSnack(
                    context,
                    trArgs('{doc} is waiting for review by our team.', <String, Object>{'doc': tr(doc.title)}),
                    icon: Icons.hourglass_bottom_rounded,
                  );
                } else {
                  showAppSnack(
                    context,
                    trArgs('{doc} is already approved.', <String, Object>{'doc': tr(doc.title)}),
                    icon: Icons.verified_rounded,
                  );
                }
              },
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 12),

          // ── Good to know ────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            decoration: BoxDecoration(
              color: AppTheme.brandSoft.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.mist.withValues(alpha: 0.45)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(Icons.lightbulb_outline_rounded, size: 18, color: AppTheme.brand),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tr('Good to know'),
                        style: AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.night),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _KnowRow(
                  icon: Icons.image_outlined,
                  text: tr('Clear, well-lit photos. Any image up to 10 MB.'),
                ),
                _KnowRow(
                  icon: Icons.schedule_outlined,
                  text: tr('Our team reviews each document before the badge appears.'),
                ),
                _KnowRow(
                  icon: Icons.lock_outline_rounded,
                  text: tr('Documents stay private and are never shared with '
                      'members.'),
                  last: true,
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

/// The dark card at the top: a ring that fills as documents are approved,
/// and what the badge means.
class _TrustHero extends StatelessWidget {
  const _TrustHero({
    required this.progress,
    required this.verified,
    required this.approved,
    required this.total,
  });

  final int progress;
  final bool verified;
  final int approved;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[AppTheme.night, AppTheme.midnight],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // The ring sits beside the title, or above it on a narrow screen.
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              final Widget ring = SizedBox(
                width: 72,
                height: 72,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: (progress / 100).clamp(0, 1).toDouble(),
                        strokeWidth: 5,
                        strokeCap: StrokeCap.round,
                        backgroundColor: Colors.white.withValues(alpha: 0.14),
                        color: AppTheme.moonlight,
                      ),
                    ),
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: verified ? AppTheme.moonlight : Colors.white.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        verified ? Icons.verified_rounded : Icons.workspace_premium_rounded,
                        size: 26,
                        color: verified ? AppTheme.night : AppTheme.moonlight,
                      ),
                    ),
                  ],
                ),
              );
              final Widget title = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    tr('YOUR TRUST SIGNAL'),
                    style: AppTheme.ts(10, FontWeight.w800, color: AppTheme.moonlight).copyWith(letterSpacing: 1.4),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tr('Get the Nikah Verified Badge'),
                    style: AppTheme.serif(20, color: Colors.white, height: 1.15),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: verified ? AppTheme.moonlight : Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      verified
                          ? tr('Verified')
                          : trArgs('{percent}% complete', <String, Object>{'percent': progress}),
                      style: AppTheme.ts(11, FontWeight.w800, color: verified ? AppTheme.night : Colors.white),
                    ),
                  ),
                ],
              );
              if (box.maxWidth < MediaQuery.textScalerOf(context).scale(280)) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[ring, const SizedBox(height: 12), title],
                );
              }
              return Row(
                children: <Widget>[ring, const SizedBox(width: 14), Expanded(child: title)],
              );
            },
          ),
          const SizedBox(height: 14),
          Text(
            verified
                ? tr('MashaAllah — every required document is approved. Your '
                      'badge is live on your profile.')
                : tr('Verify your profile to earn the Nikah Verified badge — '
                      'a mark of trust that members recognise instantly.'),
            style: AppTheme.ts(12.5, FontWeight.w500, color: Colors.white.withValues(alpha: 0.82), height: 1.5),
          ),
          if (total > 0) ...<Widget>[
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                for (int i = 0; i < total; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: Container(
                      height: 5,
                      decoration: BoxDecoration(
                        color: i < approved ? AppTheme.moonlight : Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 7),
            Text(
              trArgs('{done} of {total} required documents approved', <String, Object>{'done': approved, 'total': total}),
              style: AppTheme.ts(11, FontWeight.w700, color: Colors.white.withValues(alpha: 0.7)),
            ),
          ],
        ],
      ),
    );
  }
}

/// Icon in a soft square + title/body used in the "why verify" card.
class _BenefitRow extends StatelessWidget {
  const _BenefitRow({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppTheme.brandSoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 20, color: AppTheme.brand),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: AppTheme.ts(13.5, FontWeight.w800, color: AppTheme.slate900)),
              const SizedBox(height: 3),
              Text(
                body,
                style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One document to upload: its step number, what it is, where it stands, and
/// what tapping does (Upload / View / approved).
class _DocCard extends StatelessWidget {
  const _DocCard({required this.doc, required this.step, required this.onTap});

  final VerificationDoc doc;
  final int step;
  final VoidCallback onTap;

  static IconData _iconFor(String id) => switch (id) {
        'name-proof' => Icons.badge_outlined,
        'education-proof' => Icons.school_outlined,
        VerificationDoc.livePhoto => Icons.photo_camera_outlined,
        'income-proof' => Icons.account_balance_wallet_outlined,
        'employment-proof' => Icons.work_outline_rounded,
        _ => Icons.description_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final VerificationDocStatus status = doc.status;
    final bool approved = status == VerificationDocStatus.approved;
    final bool pending = status.isWaiting;
    final bool refused = status == VerificationDocStatus.rejected ||
        status == VerificationDocStatus.resubmissionRequired;
    final (Color fg, Color bg, IconData statusIcon) = approved
        ? (AppTheme.success, AppTheme.successBg, Icons.check_circle_rounded)
        : pending
            ? (AppTheme.warning, AppTheme.warningBg, Icons.hourglass_bottom_rounded)
            : refused
                ? (AppTheme.danger, AppTheme.dangerBg, Icons.error_outline_rounded)
                : (AppTheme.slate500, AppTheme.slate100, Icons.radio_button_unchecked_rounded);
    final String note = doc.rejectionReason.isEmpty ? tr(status.detail) : doc.rejectionReason;

    return AppCard(
      key: Key('verification_doc_${doc.id}'),
      radius: 20,
      backgroundColor: approved ? AppTheme.successBg : null,
      borderColor: approved
          ? AppTheme.mist.withValues(alpha: 0.6)
          : (refused ? AppTheme.danger.withValues(alpha: 0.35) : AppTheme.slate200.withValues(alpha: 0.8)),
      padding: EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: approved ? Colors.white : AppTheme.brandSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(_iconFor(doc.id), size: 22, color: AppTheme.brand),
                      ),
                      Positioned(
                        top: -5,
                        left: -5,
                        child: Container(
                          width: 20,
                          height: 20,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: approved ? AppTheme.success : AppTheme.night,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: approved
                              ? const Icon(Icons.check_rounded, size: 10, color: Colors.white)
                              : Text(
                                  '$step',
                                  textScaler: TextScaler.noScaling,
                                  style: AppTheme.ts(9.5, FontWeight.w800, color: Colors.white),
                                ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          tr(doc.title),
                          style: AppTheme.ts(14, FontWeight.w800, color: AppTheme.slate900),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          tr(doc.subtitle),
                          style: AppTheme.ts(12, FontWeight.w500, color: AppTheme.slate500, height: 1.4),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints box) {
                  final bool narrow = box.maxWidth < MediaQuery.textScalerOf(context).scale(300);
                  final Widget statusLine = Container(
                    padding: const EdgeInsets.fromLTRB(9, 6, 10, 6),
                    decoration: BoxDecoration(
                      color: approved ? Colors.white.withValues(alpha: 0.7) : bg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(statusIcon, size: 14, color: fg),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            note,
                            style: AppTheme.ts(11.5, FontWeight.w700, color: fg),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  );
                  if (approved) return statusLine;
                  final Widget action = Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: pending ? Colors.transparent : AppTheme.night,
                      borderRadius: BorderRadius.circular(999),
                      border: pending ? Border.all(color: AppTheme.slate200) : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          pending ? Icons.visibility_outlined : Icons.upload_rounded,
                          size: 14,
                          color: pending ? AppTheme.brand : Colors.white,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            pending ? tr('View') : tr('Upload'),
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.ts(12, FontWeight.w800, color: pending ? AppTheme.brand : Colors.white),
                          ),
                        ),
                      ],
                    ),
                  );
                  if (narrow) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[statusLine, const SizedBox(height: 8), action],
                    );
                  }
                  return Row(
                    children: <Widget>[
                      Expanded(child: statusLine),
                      const SizedBox(width: 10),
                      // Large text must not push this off a small screen.
                      ConstrainedBox(constraints: const BoxConstraints(maxWidth: 110), child: action),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _KnowRow extends StatelessWidget {
  const _KnowRow({required this.icon, required this.text, this.last = false});

  final IconData icon;
  final String text;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: Icon(icon, size: 15, color: AppTheme.brand),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                text,
                style: AppTheme.ts(12.5, FontWeight.w500, color: AppTheme.slate700, height: 1.45),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
