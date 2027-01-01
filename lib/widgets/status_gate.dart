import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';

/// What the team set in admin Settings, read before anyone signs in, from
/// `config/status`: the oldest build still allowed, and a maintenance pause.
@immutable
class AppStatus {
  const AppStatus({this.minAppBuild = 0, this.maintenance = false});

  factory AppStatus.fromMap(Map<String, dynamic>? d) => AppStatus(
        minAppBuild: (d?['minAppBuild'] as num?)?.toInt() ?? 0,
        maintenance: d?['maintenance'] as bool? ?? false,
      );

  final int minAppBuild;
  final bool maintenance;

  /// True when this build is older than the team allows.
  bool needsUpdate(int build) => build < minAppBuild;
}

/// Covers the app with an update or maintenance screen while the team asks
/// for one. Without a [status] stream (demo and tests) it shows the app.
/// A broken stream also shows the app: a missing document must never lock
/// members out.
class StatusGate extends StatefulWidget {
  const StatusGate({super.key, required this.status, required this.child, this.build = AppConfig.build});

  final Stream<AppStatus>? status;
  final Widget child;
  final int build;

  @override
  State<StatusGate> createState() => _StatusGateState();
}

class _StatusGateState extends State<StatusGate> {
  AppStatus _status = const AppStatus();
  StreamSubscription<AppStatus>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.status?.listen((AppStatus s) => setState(() => _status = s), onError: (Object _) {});
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget? cover = _status.needsUpdate(widget.build)
        ? _Cover(
            key: const Key('update_required'),
            icon: Icons.system_update_rounded,
            title: tr('Please update MyQalb'),
            body: tr('This version is no longer supported. Update to keep using MyQalb.'),
            action: tr('Update now'),
            onAction: () => unawaited(launchUrl(Uri.parse(AppConfig.appLink), mode: LaunchMode.externalApplication)),
          )
        : _status.maintenance
            ? _Cover(
                key: const Key('maintenance'),
                icon: Icons.construction_rounded,
                title: tr('MyQalb will be back shortly'),
                body: tr('We are making some improvements. Your profile, proposals and chats are safe. Please try again soon.'),
              )
            : null;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        // Kept underneath, so the app picks up where it was once the cover lifts.
        ExcludeFocus(excluding: cover != null, child: widget.child),
        if (cover != null) Positioned.fill(child: cover),
      ],
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({super.key, required this.icon, required this.title, required this.body, this.action, this.onAction});

  final IconData icon;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.ivory,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 84,
                  height: 84,
                  decoration: const BoxDecoration(color: AppTheme.brandSoft, shape: BoxShape.circle),
                  child: Icon(icon, color: AppTheme.brand, size: 40),
                ),
                const SizedBox(height: 22),
                Text(title, textAlign: TextAlign.center, style: AppTheme.serif(26, color: AppTheme.night)),
                const SizedBox(height: 10),
                Text(
                  body,
                  textAlign: TextAlign.center,
                  style: AppTheme.ts(15, FontWeight.w500, color: AppTheme.slate600, height: 1.45),
                ),
                if (action != null) ...<Widget>[
                  const SizedBox(height: 26),
                  FilledButton(key: const Key('update_now'), onPressed: onAction, child: Text(action!)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
