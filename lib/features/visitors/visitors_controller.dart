import 'package:shared_preferences/shared_preferences.dart';

import '../../data/backend.dart';
import '../core/feature_controller.dart';
import '../session/session_controller.dart';

/// Who visited the member's profile, and how many are new since they last
/// looked. The server decides what the member may see: a free member gets
/// counts and times, a Premium member also gets who.
class VisitorsController extends FeatureController {
  VisitorsController(super.backend, super.report, this._session, this._prefs);

  final SessionController _session;
  final SharedPreferences _prefs;

  static const String _seenKey = 'visitors_seen_at';

  VisitorsPage _page = const VisitorsPage();
  bool _loading = false;
  String? _error;
  bool _loaded = false;

  VisitorsPage get page => _page;
  bool get loading => _loading;
  bool get loaded => _loaded;
  String? get error => _error;

  /// Visits since the member last opened the list, for the tab badge.
  int get fresh => _page.fresh;

  DateTime get _seenAt =>
      DateTime.fromMillisecondsSinceEpoch(_prefs.getInt('${_seenKey}_${_session.uid}') ?? 0);

  Future<void> refresh() async {
    if (!_session.isActive || _loading) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _page = await backend.listVisitors(since: _seenAt);
      _loaded = true;
    } on BackendException catch (e) {
      _error = e.message;
    } on Object {
      _error = 'Could not load your visitors.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// The member has looked: nothing is new any more.
  Future<void> markSeen() async {
    await _prefs.setInt('${_seenKey}_${_session.uid}', DateTime.now().millisecondsSinceEpoch);
    if (_page.fresh == 0) return;
    _page = VisitorsPage(
      private: _page.private,
      premium: _page.premium,
      week: _page.week,
      total: _page.total,
      visits: _page.visits,
    );
    notifyListeners();
  }

  /// Opening a full profile counts as a visit. Failures are silent: a visit
  /// that is not recorded harms nobody.
  void recordVisit(String target) {
    if (!_session.isActive || target == _session.uid) return;
    backend.recordVisit(target).catchError((Object _) {});
  }

  @override
  Future<void> stop() async {
    await super.stop();
    _page = const VisitorsPage();
    _loaded = false;
    _error = null;
  }
}
