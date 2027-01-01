import 'dart:async';

import '../../data/backend.dart';
import '../../models/agent_desk.dart';
import '../../models/notification_item.dart';
import '../core/feature_controller.dart';
import '../session/session_controller.dart';

/// The page of an agent. Loaded only for them, and again when a notification
/// says something changed.
class AgentController extends FeatureController {
  AgentController(super.backend, super.report, this._session);

  final SessionController _session;

  AgentDesk? _desk;
  String? _error;
  bool _on = false;
  Future<void>? _loading;
  Set<String>? _news;

  AgentDesk? get desk => _desk;

  /// Why the page could not be opened, while there is nothing to show.
  String? get error => _error;

  /// Opens or closes the page with their place on the team's list.
  void sync() {
    if (_session.isAgent == _on) return;
    _on = _session.isAgent;
    if (_on) {
      unawaited(refresh());
    } else {
      _desk = null;
      _error = null;
      notifyListeners();
    }
  }

  Future<void> refresh() {
    if (!_on) return Future<void>.value();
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
    try {
      final AgentDesk desk = await backend.getAgentDesk();
      if (!_on || uid != _session.uid) return;
      _desk = desk;
      _error = null;
    } on Object catch (e) {
      if (!_on || uid != _session.uid) return;
      // An older list is better than none.
      if (_desk != null) return report(e);
      _error = e is BackendException ? e.message : 'Something went wrong. Please try again.';
    }
    notifyListeners();
  }

  /// Somebody said yes, or points came.
  void onNotifications(List<NotificationItem> items) {
    final Set<String> now = <String>{
      for (final NotificationItem n in items)
        if (n.type == NotificationType.agent) n.id,
    };
    final Set<String>? before = _news;
    _news = now;
    if (before != null && now.difference(before).isNotEmpty) unawaited(refresh());
  }

  Future<void> add(NewAgentPerson person) async {
    await backend.addAgentPerson(person);
    await _loading;
    await refresh();
  }

  Future<void> remove(String id) async {
    try {
      await backend.removeAgentPerson(id);
    } finally {
      // They may have said yes meanwhile: the list is shown as it is now.
      await _loading;
      await refresh();
    }
  }

  @override
  Future<void> stop() async {
    await super.stop();
    _on = false;
    _desk = null;
    _error = null;
    _loading = null;
    _news = null;
  }
}
