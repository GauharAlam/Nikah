import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../data/backend.dart';
import '../../models/filters.dart';
import '../../models/match_profile.dart';
import '../core/feature_controller.dart';
import '../session/session_controller.dart';

/// The introductions deck, filters, and a cache of profiles the server served.
class DiscoveryController extends FeatureController {
  DiscoveryController(super.backend, super.report, this._session, this._prefs);

  final SessionController _session;
  final SharedPreferences _prefs;

  /// True for someone signed in who may look around before making a profile.
  bool Function() canPreview = () => false;

  /// The cards came from the preview: no photos, and acting needs a profile.
  bool _preview = false;
  bool get isPreview => _preview;

  final Map<String, MatchProfile> _cache = <String, MatchProfile>{};

  /// Photo links last an hour, so cards are refreshed before they expire.
  static const Duration _cardLife = Duration(minutes: 50);
  final Map<String, DateTime> _fetchedAt = <String, DateTime>{};
  final Set<String> _fetching = <String>{};

  /// Profiles the server did not return (deleted, paused, blocked or held),
  /// and when. They are not asked for again until [_absentLife] has passed:
  /// asking on every rebuild made every screen redraw without end.
  final Map<String, DateTime> _absentAt = <String, DateTime>{};
  static const Duration _absentLife = Duration(minutes: 10);

  /// Counts deck loads. A load that finishes after a newer one started (new
  /// filters, say) is thrown away.
  int _generation = 0;
  Set<String> _blocked = <String>{};
  List<String> _bookmarks = <String>[];
  List<MatchProfile> _introductions = <MatchProfile>[];
  MatchFilters _filters = const MatchFilters();
  String? _cursor;
  bool _exhausted = false;
  bool _loading = false;
  String? _error;
  int? _freeLeft;
  int _freeLimit = 15;
  bool _limitReached = false;

  List<MatchProfile> get introductions => _introductions;
  List<MatchProfile> get directory => _cache.values.toList();
  MatchFilters get filters => _filters;
  bool get isLoading => _loading;
  String? get error => _error;
  int? get freeLeft => _session.isPremium ? null : _freeLeft;
  int get freeLimit => _freeLimit;
  bool get limitReached => !_session.isPremium && _limitReached;
  bool isBlocked(String id) => _blocked.contains(id);

  String get _filtersKey => 'bk_filters_${_session.uid}';

  /// Saved profiles the server still lets this member see. One that was hidden
  /// or deleted drops out, because it never reaches the cache.
  List<MatchProfile> get bookmarked => _bookmarks
      .where((String id) => !_blocked.contains(id))
      .map((String id) => _cache[id])
      .whereType<MatchProfile>()
      .toList();
  bool get isLoadingBookmarks => _bookmarks.any(_fetching.contains);
  bool isBookmarked(String id) => _bookmarks.contains(id);

  /// The server reads at most this many profiles in one call.
  static const int _pageSize = 30;

  Future<void> loadBookmarks() => ensure(_bookmarks);

  Future<void> setBookmark(String id, {required bool saved}) =>
      backend.setBookmark(id, saved: saved);

  void start() {
    follow(backend.watchBookmarks(_session.uid), (List<String> ids) {
      _bookmarks = ids;
      notifyListeners();
      unawaited(ensure(ids));
    });
    final String? raw = _prefs.getString(_filtersKey);
    if (raw == null) return;
    final dynamic decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) _filters = MatchFilters.fromJson(decoded);
  }

  /// Fetches any profiles not cached yet. Only approved members can read them.
  Future<void> ensure(Iterable<String> ids) async {
    if (!_session.hasApprovedClaim) return;
    final List<String> missing = ids.where((String id) => _wanted(id) && !_fetching.contains(id)).toList();
    if (missing.isEmpty) return;
    _fetching.addAll(missing);
    try {
      for (int i = 0; i < missing.length; i += _pageSize) {
        final int end = i + _pageSize < missing.length ? i + _pageSize : missing.length;
        final List<String> asked = missing.sublist(i, end);
        final Set<String> got = <String>{};
        for (final MatchProfile p in await backend.getProfiles(asked)) {
          _remember(p);
          got.add(p.id);
        }
        final DateTime now = DateTime.now();
        for (final String id in asked) {
          if (!got.contains(id)) _absentAt[id] = now;
        }
      }
    } on Object catch (e) {
      report(e);
    } finally {
      _fetching.removeAll(missing);
      notifyListeners();
    }
  }

  /// Whether [id] should be fetched: never seen, gone stale, or reported
  /// absent long enough ago to ask again.
  bool _wanted(String id) {
    if (_cache.containsKey(id)) return _isStale(id);
    final DateTime? absent = _absentAt[id];
    return absent == null || DateTime.now().difference(absent) > _absentLife;
  }

  bool _isStale(String id) {
    final DateTime? at = _fetchedAt[id];
    return at == null || DateTime.now().difference(at) > _cardLife;
  }

  void _remember(MatchProfile p) {
    _cache[p.id] = p;
    _fetchedAt[p.id] = DateTime.now();
    _absentAt.remove(p.id);
  }

  MatchProfile profileById(String id) {
    final MatchProfile? known = _cache[id];
    if (_wanted(id)) unawaited(ensure(<String>[id]));
    return known ?? MatchProfile.unknown(id);
  }

  /// Lists carry the primary photo only. Opening a profile fetches them all.
  Future<void> loadFull(String id) async {
    if (!_session.hasApprovedClaim) return;
    try {
      for (final MatchProfile p in await backend.getProfiles(<String>[id])) {
        _remember(p);
      }
      notifyListeners();
    } on Object catch (e) {
      report(e);
    }
  }

  /// Starts the deck again. [keepDeck] leaves the cards in place until the new
  /// page arrives, so a failed refresh takes nothing away.
  Future<void> refresh({bool keepDeck = false}) async {
    if (keepDeck && _loading) return;
    if (!keepDeck) _introductions = <MatchProfile>[];
    _cursor = null;
    _exhausted = false;
    // A load still running was for the old deck: let this one start, and
    // drop what that one brings back.
    _generation++;
    _loading = false;
    await _load(replace: keepDeck);
  }

  Future<void> loadMore() => _load();

  /// One short page, once: the preview has no paging.
  Future<void> _loadPreview() async {
    if (_loading || (_preview && _exhausted)) return;
    _loading = true;
    _error = null;
    scheduleMicrotask(notifyListeners);
    try {
      _introductions = await backend.previewIntroductions();
      _preview = true;
      _exhausted = true;
      _cursor = null;
    } on Object catch (e) {
      _error = e is BackendException ? e.message : 'Could not load introductions.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> _load({bool replace = false}) async {
    if (!_session.hasApprovedClaim && canPreview()) return _loadPreview();
    if (_loading || _exhausted || !_session.hasApprovedClaim) return;
    _preview = false;
    _loading = true;
    _error = null;
    final int generation = _generation;
    // A screen starts this from initState, where notifying would throw.
    scheduleMicrotask(notifyListeners);
    try {
      final IntroductionPage page = await backend.fetchIntroductions(_filters, _cursor);
      if (generation != _generation) return;
      final Set<String> seen =
          replace ? <String>{} : _introductions.map((MatchProfile p) => p.id).toSet();
      final List<MatchProfile> fresh =
          page.profiles.where((MatchProfile p) => seen.add(p.id)).toList();
      fresh.forEach(_remember);
      _introductions = <MatchProfile>[if (!replace) ..._introductions, ...fresh];
      _cursor = page.cursor;
      _exhausted = page.cursor == null;
      _freeLeft = page.freeLeft;
      _freeLimit = page.freeLimit;
      _limitReached = page.limitReached;
    } on Object catch (e) {
      if (generation == _generation) {
        _error = e is BackendException ? e.message : 'Could not load introductions.';
      }
    } finally {
      // A newer load owns the flags now.
      if (generation == _generation) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Takes a profile off the deck, topping the deck up when it runs low.
  void drop(String id) {
    _introductions = _introductions.where((MatchProfile p) => p.id != id).toList();
    if (_introductions.length < 3) unawaited(loadMore());
  }

  void setFilters(MatchFilters next) {
    // The same filters again: nothing to reload.
    if (next.sameAs(_filters)) return;
    _filters = next;
    unawaited(_prefs.setString(_filtersKey, jsonEncode(next.toJson())));
    notifyListeners();
    unawaited(refresh());
  }

  void markIncompatible(String id) {
    drop(id);
    notifyListeners();
    send(() => backend.hideProfile(id));
  }

  /// Hides the profile at once, and puts it back if the server refuses.
  Future<void> block(String id) async {
    final MatchProfile? card = _cache[id];
    _blocked = <String>{..._blocked, id};
    drop(id);
    notifyListeners();
    try {
      await backend.blockProfile(id);
    } on Object {
      _blocked = <String>{..._blocked}..remove(id);
      if (card != null) restore(card);
      notifyListeners();
      rethrow;
    }
  }

  /// Puts a card back after a failed action.
  void restore(MatchProfile card) {
    if (_introductions.any((MatchProfile p) => p.id == card.id)) return;
    _introductions = <MatchProfile>[card, ..._introductions];
    notifyListeners();
  }

  MatchProfile? cached(String id) => _cache[id];

  /// One page of search results. Leaves the deck untouched.
  Future<IntroductionPage> search({required String query, required bool nearby, String? cursor}) async {
    final IntroductionPage page = await backend.fetchIntroductions(
      _filters.copyWith(query: query),
      cursor,
      nearby: nearby,
    );
    page.profiles.forEach(_remember);
    return page;
  }

  @override
  Future<void> stop() async {
    await super.stop();
    _cache.clear();
    _fetchedAt.clear();
    _absentAt.clear();
    _generation++;
    _blocked = <String>{};
    _bookmarks = <String>[];
    _introductions = <MatchProfile>[];
    _filters = const MatchFilters();
    _cursor = null;
    _exhausted = false;
    _freeLeft = null;
    _limitReached = false;
  }
}
