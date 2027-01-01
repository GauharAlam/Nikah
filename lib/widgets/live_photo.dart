/// The live photo: taken in the app, with its date, time and place, and used
/// only to verify the member. It never goes on a profile.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config/app_config.dart';
import '../data/backend.dart';
import '../l10n/app_strings.dart';
import '../models/verification_doc.dart';
import '../providers/app_store.dart';
import '../services/live_capture.dart';
import '../theme/app_theme.dart';
import 'app_snacks.dart';
import 'upload_progress.dart';

/// Explains, checks the phone, opens the camera, and sends the photo.
///
/// With [announce] a line at the bottom says it was sent. On the profile steps
/// that line would cover the Next button, and the card already says so.
Future<void> takeLivePhoto(BuildContext context, AppStore store, {bool announce = false}) async {
  final LivePhoto? photo = await showModalBottomSheet<LivePhoto>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (_) => _LivePhotoSheet(family: store.profile?.managedBy == 'family'),
  );
  if (photo == null || !context.mounted) return;
  try {
    await runUpload<void>(
      context,
      title: trArgs('Uploading {doc}…', <String, Object>{'doc': tr('Live photo')}),
      files: 1,
      task: (UploadReport report) => store.uploadVerificationDoc(VerificationDoc.livePhoto, <String>[photo.path],
          capture: photo.capture, onProgress: report),
    );
    if (announce && context.mounted) {
      showSuccessSnack(
        context,
        AppConfig.isDemo
            ? 'Demo build: nothing was uploaded.'
            : tr('Live photo sent. Only our team will see it.'),
      );
    }
  } on BackendException catch (e) {
    if (context.mounted) showAppSnack(context, e.message);
  } on Object {
    if (context.mounted) showAppSnack(context, 'Upload failed. Please try again.');
  }
}

class _LivePhotoSheet extends StatefulWidget {
  const _LivePhotoSheet({required this.family});

  /// A family member fills in the profile, so it says whose face it must be.
  final bool family;

  @override
  State<_LivePhotoSheet> createState() => _LivePhotoSheetState();
}

class _LivePhotoSheetState extends State<_LivePhotoSheet> with WidgetsBindingObserver {
  /// Null while the phone is being asked.
  Set<CaptureNeed>? _needs;
  LivePhoto? _photo;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from the phone's settings: look again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy && _photo == null) unawaited(_check());
  }

  Future<Set<CaptureNeed>> _check() async {
    Set<CaptureNeed> needs;
    try {
      needs = await CaptureDevice.instance.needs();
    } on Object {
      needs = <CaptureNeed>{CaptureNeed.location};
    }
    if (mounted) setState(() => _needs = needs);
    return needs;
  }

  Future<void> _fix(CaptureNeed need) async {
    setState(() => _error = null);
    try {
      await CaptureDevice.instance.fix(need);
    } on Object {
      if (mounted) setState(() => _error = 'Could not open it. Please turn it on in your phone settings.');
    }
    if (mounted) await _check();
  }

  Future<void> _take() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // Asked again right before the camera: it may have been turned off since.
      if ((await _check()).isEmpty) {
        final LivePhoto? photo = await CaptureDevice.instance.take();
        if (mounted && photo != null) setState(() => _photo = photo);
      }
    } on Object {
      if (mounted) setState(() => _error = 'Could not find your location or open the camera. Please try again, near a window if you are indoors.');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final LivePhoto? photo = _photo;
    return SafeArea(
      child: SingleChildScrollView(
        key: const Key('live_photo_sheet'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              photo == null ? tr('Live photo for verification') : tr('Is your face clear?'),
              style: AppTheme.serif(23, color: AppTheme.night),
            ),
            const SizedBox(height: 12),
            if (photo == null) ..._before() else ..._after(photo),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(tr(_error!),
                    key: const Key('live_photo_error'), style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.danger)),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _before() {
    final Set<CaptureNeed>? needs = _needs;
    final CaptureNeed? place = needs
        ?.where((CaptureNeed n) => n != CaptureNeed.clock)
        .firstOrNull;
    return <Widget>[
      LivePhotoNotice(family: widget.family),
      const SizedBox(height: 16),
      Text(tr('Turn these on first'), style: AppTheme.ts(14, FontWeight.w800, color: AppTheme.slate900)),
      const SizedBox(height: 8),
      _NeedRow(
        key: const Key('live_need_location'),
        icon: Icons.location_on_outlined,
        title: tr('Location'),
        ready: needs == null ? null : place == null,
        action: switch (place) {
          CaptureNeed.permission => tr('Allow'),
          CaptureNeed.permissionInSettings => tr('Open settings'),
          _ => tr('Turn on'),
        },
        onFix: place == null || _busy ? null : () => _fix(place),
      ),
      _NeedRow(
        key: const Key('live_need_clock'),
        icon: Icons.schedule_rounded,
        title: tr('Automatic date and time'),
        ready: needs == null ? null : !needs.contains(CaptureNeed.clock),
        action: tr('Turn on'),
        onFix: _busy ? null : () => _fix(CaptureNeed.clock),
      ),
      const SizedBox(height: 14),
      FilledButton.icon(
        key: const Key('live_photo_open'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
        onPressed: needs != null && needs.isEmpty && !_busy ? _take : null,
        icon: _busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4))
            : const Icon(Icons.photo_camera_outlined, size: 20),
        label: Text(_busy ? tr('Finding your location…') : tr('I agree, open the camera')),
      ),
    ];
  }

  List<Widget> _after(LivePhoto photo) {
    final LiveCapture c = photo.capture;
    return <Widget>[
      ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Image.file(File(photo.path), height: 280, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(height: 280)),
      ),
      const SizedBox(height: 12),
      _Fact(icon: Icons.event_outlined, text: DateFormat('d MMM yyyy, h:mm a').format(c.at)),
      _Fact(
        icon: Icons.location_on_outlined,
        text: c.place.isEmpty ? '${c.latitude.toStringAsFixed(3)}, ${c.longitude.toStringAsFixed(3)}' : c.place,
      ),
      const SizedBox(height: 4),
      Text(tr('These are saved with the photo. Members never see them.'), style: AppTheme.bodySmall),
      const SizedBox(height: 14),
      FilledButton(
        key: const Key('live_photo_send'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
        onPressed: () => Navigator.of(context).pop(photo),
        child: Text(tr('Send for verification')),
      ),
      TextButton(
        key: const Key('live_photo_retake'),
        onPressed: () {
          setState(() => _photo = null);
          unawaited(_check());
        },
        child: Text(tr('Retake photo')),
      ),
    ];
  }
}

/// What is taken, why, and who never sees it. Shown before the camera opens.
class LivePhotoNotice extends StatelessWidget {
  const LivePhotoNotice({super.key, this.family = false});

  final bool family;

  @override
  Widget build(BuildContext context) {
    Widget line(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icon, size: 18, color: AppTheme.goldInk),
              const SizedBox(width: 10),
              Expanded(child: Text(text, style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.slate700, height: 1.4))),
            ],
          ),
        );
    return Container(
      key: const Key('live_photo_notice'),
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
      decoration: BoxDecoration(
        color: AppTheme.warningBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.goldAccent.withValues(alpha: 0.6)),
      ),
      child: Column(
        children: <Widget>[
          line(Icons.visibility_off_outlined, tr('This photo will not be shown on your profile. No member can see it.')),
          line(Icons.verified_user_outlined, tr('We take it only to verify that you are you (KYC).')),
          if (family) line(Icons.face_outlined, tr('Take it of the person this profile is for, not of yourself.')),
          line(Icons.save_outlined, tr('We record the photo, the date, the time and your location.')),
        ],
      ),
    );
  }
}

class _NeedRow extends StatelessWidget {
  const _NeedRow({super.key, required this.icon, required this.title, required this.ready, required this.action, required this.onFix});

  final IconData icon;
  final String title;

  /// Null while it is being checked.
  final bool? ready;
  final String action;
  final VoidCallback? onFix;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 20, color: AppTheme.brand),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: AppTheme.ts(14, FontWeight.w600, color: AppTheme.slate900))),
          switch (ready) {
            null => const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2)),
            true => Icon(Icons.check_circle_rounded, size: 22, color: AppTheme.success, semanticLabel: tr('On')),
            false => TextButton(onPressed: onFix, child: Text(action)),
          },
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: AppTheme.brand),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: AppTheme.ts(13.5, FontWeight.w700, color: AppTheme.slate900))),
          ],
        ),
      );
}

/// Under the profile photos: the way to take a live photo, and where it stands.
class LivePhotoCard extends StatelessWidget {
  const LivePhotoCard({super.key, this.required = false});

  /// The profile cannot be sent without it.
  final bool required;

  @override
  Widget build(BuildContext context) {
    final AppStore store = context.watchStore(const <StoreArea>{StoreArea.profile});
    final VerificationDoc? doc =
        store.verificationDocs.where((VerificationDoc d) => d.id == VerificationDoc.livePhoto).firstOrNull;
    if (doc == null) return const SizedBox.shrink();
    final bool open = doc.status.needsUpload;
    return Container(
      key: const Key('live_photo_card'),
      margin: const EdgeInsets.only(top: 12, bottom: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.brandSoft.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.verified_user_outlined, size: 20, color: AppTheme.brand),
              const SizedBox(width: 10),
              Expanded(
                child: Text(tr('Live photo for verification'),
                    style: AppTheme.ts(14.5, FontWeight.w800, color: AppTheme.slate900)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            tr('Not for your profile, and no member sees it. Only our team uses it to verify you (KYC).'),
            style: AppTheme.bodySmall,
          ),
          if (required && open) ...<Widget>[
            const SizedBox(height: 6),
            Text(tr('Needed to send your profile.'), style: AppTheme.ts(13, FontWeight.w800, color: AppTheme.brand)),
          ],
          if (doc.rejectionReason.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(doc.rejectionReason, style: AppTheme.ts(13, FontWeight.w600, color: AppTheme.danger)),
          ],
          const SizedBox(height: 10),
          if (open)
            OutlinedButton.icon(
              key: const Key('live_photo_take'),
              onPressed: () => unawaited(takeLivePhoto(context, store)),
              icon: const Icon(Icons.photo_camera_outlined, size: 19),
              label: Text(tr('Take a live photo')),
            )
          else
            Text(tr(doc.status.label), style: AppTheme.ts(13, FontWeight.w800, color: AppTheme.brand)),
        ],
      ),
    );
  }
}
