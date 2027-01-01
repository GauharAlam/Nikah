import 'dart:convert';

import 'match_profile.dart';

/// Discovery / search filters persisted by [AppStore].
///
/// The filter sheet: age slider + single-select rows for
/// marriage status, caste, alma mater, education, profession and location.
class MatchFilters {
  final int minAge;
  final int maxAge;
  final String marriageStatus;
  final String caste;
  final String almaMater;
  final String education;
  final String profession;
  final String location;
  final String sect;
  final String query;

  /// [nonSmokers] shows only people who said they never smoke.
  final String smoking;
  static const String nonSmokers = 'Never';

  /// Legacy fields kept while older screens migrate.
  final List<String> cities;
  final bool waliVerifiedOnly;
  final List<String> practiceTags;
  final String nikahTimeline;

  static const String anyValue = 'No preference';

  /// The age slider's ends. The full range means any age, so partner
  /// preferences alone decide.
  static const int ageFloor = 18;
  static const int ageCeiling = 70;

  const MatchFilters({
    this.minAge = ageFloor,
    this.maxAge = ageCeiling,
    this.marriageStatus = anyValue,
    this.caste = anyValue,
    this.almaMater = anyValue,
    this.education = anyValue,
    this.profession = anyValue,
    this.location = anyValue,
    this.sect = anyValue,
    this.query = '',
    this.smoking = anyValue,
    this.cities = const <String>[],
    this.waliVerifiedOnly = false,
    this.practiceTags = const <String>[],
    this.nikahTimeline = 'Any timeline',
  });

  /// Whether [other] asks for exactly the same profiles.
  bool sameAs(MatchFilters other) =>
      query == other.query && jsonEncode(toJson()) == jsonEncode(other.toJson());

  Map<String, dynamic> toJson() => <String, dynamic>{
        'minAge': minAge,
        'maxAge': maxAge,
        'marriageStatus': marriageStatus,
        'caste': caste,
        'almaMater': almaMater,
        'education': education,
        'profession': profession,
        'location': location,
        'sect': sect,
        'smoking': smoking,
        'cities': cities,
        'waliVerifiedOnly': waliVerifiedOnly,
        'practiceTags': practiceTags,
        'nikahTimeline': nikahTimeline,
      };

  factory MatchFilters.fromJson(Map<String, dynamic> json) => MatchFilters(
        minAge: json['minAge'] as int? ?? ageFloor,
        maxAge: json['maxAge'] as int? ?? ageCeiling,
        marriageStatus: json['marriageStatus'] as String? ?? anyValue,
        caste: json['caste'] as String? ?? anyValue,
        almaMater: json['almaMater'] as String? ?? anyValue,
        education: json['education'] as String? ?? anyValue,
        profession: json['profession'] as String? ?? anyValue,
        location: json['location'] as String? ?? anyValue,
        sect: json['sect'] as String? ?? anyValue,
        smoking: json['smoking'] as String? ?? anyValue,
        cities: (json['cities'] as List?)?.cast<String>() ?? const <String>[],
        waliVerifiedOnly: json['waliVerifiedOnly'] as bool? ?? false,
        practiceTags: (json['practiceTags'] as List?)?.cast<String>() ?? const <String>[],
        nikahTimeline: json['nikahTimeline'] as String? ?? 'Any timeline',
      );

  bool get ageNarrowed => minAge > ageFloor || maxAge < ageCeiling;

  bool get isDefault =>
      !ageNarrowed &&
      marriageStatus == anyValue &&
      caste == anyValue &&
      almaMater == anyValue &&
      education == anyValue &&
      profession == anyValue &&
      location == anyValue &&
      sect == anyValue &&
      smoking == anyValue &&
      cities.isEmpty &&
      !waliVerifiedOnly &&
      practiceTags.isEmpty &&
      nikahTimeline == 'Any timeline';

  int get activeCount {
    var n = 0;
    if (ageNarrowed) n++;
    if (marriageStatus != anyValue) n++;
    if (caste != anyValue) n++;
    if (almaMater != anyValue) n++;
    if (education != anyValue) n++;
    if (profession != anyValue) n++;
    if (location != anyValue) n++;
    if (sect != anyValue) n++;
    if (smoking != anyValue) n++;
    if (cities.isNotEmpty) n++;
    if (waliVerifiedOnly) n++;
    if (practiceTags.isNotEmpty) n++;
    if (nikahTimeline != 'Any timeline') n++;
    return n;
  }

  MatchFilters copyWith({
    int? minAge,
    int? maxAge,
    String? marriageStatus,
    String? caste,
    String? almaMater,
    String? education,
    String? profession,
    String? location,
    String? sect,
    String? query,
    String? smoking,
    List<String>? cities,
    bool? waliVerifiedOnly,
    List<String>? practiceTags,
    String? nikahTimeline,
  }) {
    return MatchFilters(
      minAge: minAge ?? this.minAge,
      maxAge: maxAge ?? this.maxAge,
      marriageStatus: marriageStatus ?? this.marriageStatus,
      caste: caste ?? this.caste,
      almaMater: almaMater ?? this.almaMater,
      education: education ?? this.education,
      profession: profession ?? this.profession,
      location: location ?? this.location,
      sect: sect ?? this.sect,
      query: query ?? this.query,
      smoking: smoking ?? this.smoking,
      cities: cities ?? this.cities,
      waliVerifiedOnly: waliVerifiedOnly ?? this.waliVerifiedOnly,
      practiceTags: practiceTags ?? this.practiceTags,
      nikahTimeline: nikahTimeline ?? this.nikahTimeline,
    );
  }

  /// Whether a profile passes the active filters.
  bool acceptsProfile(MatchProfile p) {
    if (p.age < minAge || p.age > maxAge) return false;
    if (marriageStatus != anyValue && p.maritalStatus != marriageStatus) {
      return false;
    }
    if (caste != anyValue &&
        p.caste != caste &&
        p.caste != 'Beyond Caste') {
      return false;
    }
    if (almaMater != anyValue &&
        !p.university.toLowerCase().contains(almaMater.toLowerCase())) {
      return false;
    }
    if (education != anyValue &&
        p.degreeLevel != education &&
        !p.education.toLowerCase().contains(education.toLowerCase())) {
      return false;
    }
    if (profession != anyValue &&
        p.professionField != profession &&
        !p.profession.toLowerCase().contains(profession.toLowerCase())) {
      return false;
    }
    if (location != anyValue &&
        !p.location.toLowerCase().contains(location.toLowerCase())) {
      return false;
    }
    if (sect != anyValue && p.sect != sect) return false;
    if (smoking != anyValue && p.smoking != smoking) return false;
    // Legacy fields still respected when set.
    if (cities.isNotEmpty &&
        !cities.any((c) => p.location.toLowerCase().contains(c.toLowerCase()))) {
      return false;
    }
    if (waliVerifiedOnly && !p.isWaliVerified) return false;
    if (practiceTags.isNotEmpty &&
        !practiceTags.any(p.faithTags.contains)) {
      return false;
    }
    return true;
  }

  bool accepts(
    int age,
    String location,
    bool isWaliVerified,
    List<String> tags,
  ) {
    if (age < minAge || age > maxAge) return false;
    if (cities.isNotEmpty) {
      final city = location.toLowerCase();
      final shown = cities.any((c) => city.contains(c.toLowerCase()));
      if (!shown) return false;
    }
    if (waliVerifiedOnly && !isWaliVerified) return false;
    if (practiceTags.isNotEmpty) {
      final hasAny = practiceTags.any(tags.contains);
      if (!hasAny) return false;
    }
    return true;
  }
}
