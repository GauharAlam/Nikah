import 'dart:async';

import '../../data/backend.dart';
import '../../models/notification_item.dart';
import '../../models/team_work.dart';
import '../core/feature_controller.dart';
import '../session/session_controller.dart';

/// What waits for the MyQalb team. Loaded only for someone with a role, and
/// again when a notification says something came, or after a decision.
class TeamController extends FeatureController {
  TeamController(super.backend, super.report, this._session);

  final SessionController _session;

  TeamInbox? _inbox;
  String? _error;
  String _role = 'none';
  Future<void>? _loading;
  Set<String>? _news;

  TeamInbox? get inbox => _inbox;

  /// Why the list could not be loaded, while there is nothing to show.
  String? get error => _error;

  /// Opens or closes the work with their role. An admin sees more than a
  /// reviewer, so a change between the two loads it again.
  void sync() {
    if (_session.teamRole == _role) return;
    _role = _session.teamRole;
    _inbox = null;
    _error = null;
    if (_role == 'none') {
      notifyListeners();
    } else {
      _loading = null;
      unawaited(refresh());
    }
  }

  Future<void> refresh() {
    if (_role == 'none') return Future<void>.value();
    final Future<void>? running = _loading;
    if (running != null) return running;
    late final Future<void> load;
    load = _load().whenComplete(() {
      if (identical(_loading, load)) _loading = null;
    });
    return _loading = load;
  }

  Future<void> _load() async {
    final String uid = _session.uid;
    final String role = _role;
    bool stale() => role != _role || uid != _session.uid;
    try {
      final TeamInbox inbox = await backend.getTeamInbox();
      if (stale()) return;
      _inbox = inbox;
      _error = null;
    } on Object catch (e) {
      if (stale()) return;
      // An older list is better than none.
      if (_inbox != null) return report(e);
      _error = e is BackendException ? e.message : 'Something went wrong. Please try again.';
    }
    notifyListeners();
  }

  /// New work came in.
  void onNotifications(List<NotificationItem> items) {
    final Set<String> now = <String>{
      for (final NotificationItem n in items)
        if (n.type == NotificationType.team) n.id,
    };
    final Set<String>? before = _news;
    _news = now;
    if (before != null && now.difference(before).isNotEmpty) unawaited(refresh());
  }

  /// Makes a decision, then loads the list as it is now. Also when it failed:
  /// someone else on the team may have been faster.
  Future<void> decide(Future<void> Function(Backend server) decision) async {
    try {
      await decision(backend);
    } finally {
      // A list that was asked for before the decision may still show it.
      await _loading;
      await refresh();
    }
  }

  @override
  Future<void> stop() async {
    await super.stop();
    _role = 'none';
    _inbox = null;
    _error = null;
    _loading = null;
    _news = null;
  }
}
