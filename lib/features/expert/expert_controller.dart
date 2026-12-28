import 'dart:async';

import '../../data/backend.dart';
import '../../models/expert_desk.dart';
import '../../models/notification_item.dart';
import '../../models/qa.dart';
import '../core/feature_controller.dart';
import '../session/session_controller.dart';

/// The desk of someone who answers questions. Loaded only for them, and again
/// when a notification says something changed.
class ExpertController extends FeatureController {
  ExpertController(super.backend, super.report, this._session);

  final SessionController _session;

  ExpertDesk? _desk;
  String? _error;
  bool _on = false;
  Future<void>? _loading;
  Set<String>? _news;

  ExpertDesk? get desk => _desk;

  /// Why the desk could not be opened, while there is nothing to show.
  String? get error => _error;

  /// Opens or closes the desk with their right to answer.
  void sync() {
    if (_session.isExpert == _on) return;
    _on = _session.isExpert;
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
      final ExpertDesk desk = await backend.getExpertDesk();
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

  /// A new question, or news about an answer, came in.
  void onNotifications(List<NotificationItem> items) {
    final Set<String> now = <String>{
      for (final NotificationItem n in items)
        if (n.type == NotificationType.expert) n.id,
    };
    final Set<String>? before = _news;
    _news = now;
    if (before != null && now.difference(before).isNotEmpty) unawaited(refresh());
  }

  Future<void> claim(String id, {bool release = false}) async {
    try {
      await backend.claimQuestion(id, release: release);
    } finally {
      // Someone else may have taken it: the list is shown as it is now.
      await refresh();
    }
  }

  /// Sends an answer. True when members can read it at once.
  Future<bool> answer(String id, String body, List<QaReference> references) async {
    final bool published = await backend.answerQuestion(id, body, references);
    await refresh();
    return published;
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
