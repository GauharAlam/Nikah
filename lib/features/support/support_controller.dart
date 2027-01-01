import '../../models/support.dart';
import '../core/feature_controller.dart';
import '../session/session_controller.dart';

/// The member's chat with the MyQalb team. Only the count of unread replies is
/// followed all the time; the messages stream while the chat is open.
class SupportController extends FeatureController {
  SupportController(super.backend, super.report, this._session);

  final SessionController _session;

  int _unread = 0;
  int get unread => _unread;

  void start(String uid) {
    follow(backend.watchSupportUnread(uid), (int n) {
      if (n == _unread) return;
      _unread = n;
      notifyListeners();
    }, silent: true);
  }

  Stream<List<SupportMessage>> messages() =>
      _session.user == null ? const Stream<List<SupportMessage>>.empty() : backend.watchSupport(_session.uid);

  Future<void> write(String text) => backend.sendSupport(text);

  void markRead() {
    if (_unread == 0 || _session.user == null) return;
    _unread = 0;
    notifyListeners();
    send(() => backend.markSupportRead(_session.uid));
  }

  @override
  Future<void> stop() async {
    await super.stop();
    _unread = 0;
  }
}
