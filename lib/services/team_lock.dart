import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';

import '../l10n/app_strings.dart';

/// What the phone said when it was asked who holds it.
enum LockAnswer {
  yes,
  no,

  /// This phone has no fingerprint, face or PIN, so it cannot say.
  noPhoneLock,
}

/// The lock before the Team page, which shows members' photos and IDs. It
/// opens with the phone's own lock, for as long as the page is in use and a
/// short time after.
class TeamLock extends ChangeNotifier {
  TeamLock({this.ask = askPhone, this.now = DateTime.now});

  /// Asks the phone to confirm its owner. Tests bring their own.
  Future<LockAnswer> Function() ask;
  DateTime Function() now;

  /// How long it stays open once the page is left, or the app is in the background.
  static const Duration stay = Duration(minutes: 2);

  bool _open = false;
  int _pages = 0;
  DateTime? _seenAt;

  bool get isOpen => _open;

  static Future<LockAnswer> askPhone() async {
    final LocalAuthentication phone = LocalAuthentication();
    try {
      if (!await phone.isDeviceSupported()) return LockAnswer.noPhoneLock;
      return await phone.authenticate(localizedReason: tr('Open the team page')) ? LockAnswer.yes : LockAnswer.no;
    } on Object {
      return LockAnswer.no;
    }
  }

  Future<LockAnswer> open() async {
    final LockAnswer answer = await ask();
    if (answer == LockAnswer.yes) {
      _open = true;
      _seenAt = now();
      notifyListeners();
    }
    return answer;
  }

  /// A page behind the lock came on screen.
  void enter() {
    if (_pages++ == 0) _check();
  }

  void leave() {
    if (_pages > 0) _pages--;
    if (_pages == 0) _seenAt = now();
  }

  /// The app went to the background, and came back.
  void paused() => _seenAt = now();
  void resumed() {
    if (_check()) notifyListeners();
  }

  /// Locks it after [stay]. True when it was open until now.
  bool _check() {
    final DateTime? at = _seenAt;
    if (!_open || (at != null && now().difference(at) < stay)) return false;
    _open = false;
    return true;
  }

  /// On sign-out: the next person starts at the lock.
  void close() {
    if (!_open) return;
    _open = false;
    scheduleMicrotask(notifyListeners);
  }
}
