import '../data/option_lists.dart';

/// Who a member is looking for. Private: the server uses it to choose who
/// appears in discovery, in both directions, and never shows it to anyone.
/// Must stay in step with `PartnerPrefs` in `functions/src/rules.ts`.
class PartnerPrefs {
  const PartnerPrefs({
    this.minAge,
    this.maxAge,
    this.maritalStatuses = const <String>[],
    this.sects = const <String>[],
    this.caste = '',
    this.casteStrict = false,
    this.states = const <String>[],
    this.statesStrict = false,
  });

  /// The most states a member can choose. The server allows the same.
  static const int maxStates = 10;

  /// The slider's ends. A range at both ends means any age.
  static const int ageFloor = 18;
  static const int ageCeiling = 70;

  /// Null means any.
  final int? minAge;
  final int? maxAge;

  /// Empty means any.
  final List<String> maritalStatuses;
  final List<String> sects;

  /// Empty, or a value from [OptionLists.castes].
  final String caste;

  /// Off: the caste only puts people first. On: only that caste is shown.
  final bool casteStrict;

  /// States a partner may come from, by their permanent or current address.
  /// Empty means anywhere.
  final List<String> states;

  /// Off: people from [states] come first. On: only they are shown.
  final bool statesStrict;

  /// Sects a partner can be asked for. "Prefer not to say" is not one.
  static List<String> get sectOptions =>
      OptionLists.sects.where((String s) => s != 'Prefer not to say').toList();

  /// A caste that means something to insist on.
  bool get hasCaste =>
      caste.isNotEmpty && caste != OptionLists.beyondCaste && caste != OptionLists.noCaste;

  bool get isEmpty =>
      minAge == null && maxAge == null && maritalStatuses.isEmpty && sects.isEmpty && !hasCaste && states.isEmpty;

  /// A slider position: ends of the slider are stored as "any".
  PartnerPrefs withAges(int min, int max) => copyWith(
        minAge: () => min <= ageFloor ? null : min,
        maxAge: () => max >= ageCeiling ? null : max,
      );

  PartnerPrefs copyWith({
    int? Function()? minAge,
    int? Function()? maxAge,
    List<String>? maritalStatuses,
    List<String>? sects,
    String? caste,
    bool? casteStrict,
    List<String>? states,
    bool? statesStrict,
  }) {
    final List<String> nextStates = states ?? this.states;
    final String nextCaste = caste ?? this.caste;
    return PartnerPrefs(
      minAge: minAge == null ? this.minAge : minAge(),
      maxAge: maxAge == null ? this.maxAge : maxAge(),
      maritalStatuses: maritalStatuses ?? this.maritalStatuses,
      sects: sects ?? this.sects,
      caste: nextCaste,
      casteStrict: (casteStrict ?? this.casteStrict) &&
          PartnerPrefs(caste: nextCaste).hasCaste,
      states: nextStates,
      statesStrict: (statesStrict ?? this.statesStrict) && nextStates.isNotEmpty,
    );
  }

  /// The stored fields. Unset ones are null, so saving clears them.
  Map<String, dynamic> toWire() => <String, dynamic>{
        'partnerMinAge': minAge,
        'partnerMaxAge': maxAge,
        'partnerMaritalStatuses': maritalStatuses.isEmpty ? null : maritalStatuses,
        'partnerSects': sects.isEmpty ? null : sects,
        'partnerCaste': caste,
        'partnerCasteStrict': casteStrict && hasCaste ? true : null,
        'partnerStates': states.isEmpty ? null : states,
        'partnerStatesStrict': statesStrict && states.isNotEmpty ? true : null,
      };

  static PartnerPrefs fromWire(Map<String, dynamic> d) {
    int? age(Object? v) =>
        v is num && v >= ageFloor && v <= ageCeiling ? v.toInt() : null;
    List<String> list(Object? v) =>
        v is List ? v.whereType<String>().toList() : const <String>[];
    return PartnerPrefs(
      minAge: age(d['partnerMinAge']),
      maxAge: age(d['partnerMaxAge']),
      maritalStatuses: list(d['partnerMaritalStatuses']),
      sects: list(d['partnerSects']),
      caste: d['partnerCaste'] as String? ?? '',
      casteStrict: d['partnerCasteStrict'] == true,
      states: list(d['partnerStates']),
      statesStrict: d['partnerStatesStrict'] == true && list(d['partnerStates']).isNotEmpty,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PartnerPrefs &&
      other.minAge == minAge &&
      other.maxAge == maxAge &&
      _same(other.maritalStatuses, maritalStatuses) &&
      _same(other.sects, sects) &&
      other.caste == caste &&
      other.casteStrict == casteStrict &&
      _same(other.states, states) &&
      other.statesStrict == statesStrict;

  @override
  int get hashCode => Object.hash(
        minAge, maxAge, Object.hashAll(maritalStatuses), Object.hashAll(sects), caste, casteStrict,
        Object.hashAll(states), statesStrict);

  static bool _same(List<String> a, List<String> b) =>
      a.length == b.length && a.toSet().containsAll(b);
}
