import 'dart:convert';

import 'partner_prefs.dart';
import 'wali.dart';

enum AccountFor { myself, daughterSister, sonBrother }

extension AccountForX on AccountFor {
  String get label => switch (this) {
    AccountFor.myself => 'Myself',
    AccountFor.daughterSister => 'Daughter / Sister',
    AccountFor.sonBrother => 'Son / Brother',
  };

  String get detail => switch (this) {
    AccountFor.myself => 'I am seeking a spouse for myself with my Wali\'s blessings.',
    AccountFor.daughterSister =>
      'I am supervising this search on behalf of my daughter or sister.',
    AccountFor.sonBrother =>
      'I am supervising this search on behalf of my son or brother.',
  };
}

enum Gender { male, female }

extension GenderX on Gender {
  String get label => switch (this) {
    Gender.male => 'Brother',
    Gender.female => 'Sister',
  };

  String get title => switch (this) {
    Gender.male => 'Male',
    Gender.female => 'Female',
  };
}

enum PrayerFrequency { always, mostly, growing }

extension PrayerFrequencyX on PrayerFrequency {
  String get label => switch (this) {
    PrayerFrequency.always => 'Alhamdulillah, always',
    PrayerFrequency.mostly => 'Most days, striving better',
    PrayerFrequency.growing => 'Growing commitment',
  };

  String? get detail => switch (this) {
    PrayerFrequency.always => 'Five daily salah on time, jama\'ah when able',
    PrayerFrequency.mostly => 'Consistent effort with occasional lapses',
    PrayerFrequency.growing => 'Recently returning to regular worship',
  };
}

enum QuranComfort { fluentReciter, intermediate, beginner }

extension QuranComfortX on QuranComfort {
  String get label => switch (this) {
    QuranComfort.fluentReciter => 'Fluent reciter',
    QuranComfort.intermediate => 'Intermediate',
    QuranComfort.beginner => 'Beginner',
  };
}

/// The ward account — built through the 8-step onboarding and shown in
/// profile / edit screens.
class WardProfile {
  final String displayName;
  final Gender gender;
  final DateTime? dateOfBirth;
  final String phoneCode;
  final String phone;
  final String email;
  final String city;
  final String country;
  final String education;
  final String profession;
  /// How often they pray. Null until they answer: it is shown to others, so it
  /// is never filled in for them.
  final PrayerFrequency? prayerFrequency;
  final List<String> extraPractices;

  /// Null until they answer, like [prayerFrequency].
  final QuranComfort? quranComfort;
  final List<String> halalLifestyle;
  final String aboutMe;
  final AccountFor mode;
  final Guardian? guardian;
  final bool waliVerified;
  final DateTime? updatedAt;
  final String managedBy;
  final bool hasGender;
  final String maritalStatus;
  final String marriageReadiness;
  final String homeState;

  /// The current address: city, state and country. The city keeps its old
  /// name, `workCity`. When [workSameAsHome] is on, it is the permanent one.
  final String workCity;
  final String currentState;
  final String currentCountry;
  final bool workSameAsHome;
  final String caste;
  final PartnerPrefs partnerPrefs;
  final String height;
  final List<String> almaMaters;
  final String qualification;
  final String incomeRange;
  final String company;
  final List<String> photos;
  final int onboardingStep;
  final String sect;

  /// School of thought, from [OptionLists.madhabs]. Required when sending; "None" is an answer.
  final String madhab;
  final String children;
  final String photoPrivacy;
  final bool showCaste;
  final bool allowFamilyShare;

  /// Others see a Live badge while this member is using the app.
  final bool showOnline;
  final bool intentConfirmed;
  final bool dataConsent;
  final bool candidateConsent;

  /// Name, email and who they are looking for are given, so they may look around.
  final bool quickStart;
  final String inviteCode;
  final bool nearbyOptIn;
  final bool allowContactRequests;
  final String subjectPhone;
  final String preferredLanguage;
  final String familyType;
  final String familyBackground;
  final String familyValues;
  final String familyLocation;
  /// The old one-answer siblings field. Kept so older profiles still show it;
  /// the app now asks for [brothers] and [sisters].
  final String siblings;

  /// From [OptionLists.siblingNumbers]. Optional.
  final String brothers;
  final String sisters;

  /// Up to [OptionLists.maxInterests] from [OptionLists.interests]. Optional.
  final List<String> interests;

  /// From [OptionLists.smokingHabits] and [OptionLists.fitnessHabits]. Optional.
  final String smoking;
  final String fitness;
  final String graduationYear;
  final String educationStatus;
  final String employmentStatus;
  final String careerDescription;

  const WardProfile({
    this.displayName = '',
    this.gender = Gender.female,
    this.dateOfBirth,
    this.phoneCode = '+91',
    this.phone = '',
    this.email = '',
    this.city = '',
    this.country = '',
    this.education = '',
    this.profession = '',
    this.prayerFrequency,
    this.extraPractices = const [],
    this.quranComfort,
    this.halalLifestyle = const [],
    this.aboutMe = '',
    this.mode = AccountFor.myself,
    this.guardian,
    this.waliVerified = false,
    this.updatedAt,
    this.managedBy = 'self',
    this.hasGender = false,
    this.maritalStatus = '',
    this.marriageReadiness = '',
    this.homeState = '',
    this.workCity = '',
    this.currentState = '',
    this.currentCountry = '',
    this.workSameAsHome = true,
    this.caste = '',
    this.partnerPrefs = const PartnerPrefs(),
    this.height = '',
    this.almaMaters = const <String>[],
    this.qualification = '',
    this.incomeRange = '',
    this.company = '',
    this.photos = const <String>[],
    this.onboardingStep = 1,
    this.sect = '',
    this.madhab = '',
    this.children = '',
    this.photoPrivacy = 'everyone',
    this.showCaste = true,
    this.allowFamilyShare = true,
    this.showOnline = true,
    this.intentConfirmed = false,
    this.dataConsent = false,
    this.candidateConsent = false,
    this.quickStart = false,
    this.inviteCode = '',
    this.nearbyOptIn = false,
    this.allowContactRequests = true,
    this.subjectPhone = '',
    this.preferredLanguage = '',
    this.familyType = '',
    this.familyBackground = '',
    this.familyValues = '',
    this.familyLocation = '',
    this.siblings = '',
    this.brothers = '',
    this.sisters = '',
    this.interests = const <String>[],
    this.smoking = '',
    this.fitness = '',
    this.graduationYear = '',
    this.educationStatus = '',
    this.employmentStatus = '',
    this.careerDescription = '',
  });

  WardProfile copyWith({
    String? displayName,
    Gender? gender,
    DateTime? dateOfBirth,
    String? phoneCode,
    String? phone,
    String? email,
    String? city,
    String? country,
    String? education,
    String? profession,
    PrayerFrequency? prayerFrequency,
    List<String>? extraPractices,
    QuranComfort? quranComfort,
    List<String>? halalLifestyle,
    String? aboutMe,
    AccountFor? mode,
    Guardian? guardian,
    bool? waliVerified,
    DateTime? updatedAt,
    String? managedBy,
    bool? hasGender,
    String? maritalStatus,
    String? marriageReadiness,
    String? homeState,
    String? workCity,
    String? currentState,
    String? currentCountry,
    bool? workSameAsHome,
    String? caste,
    PartnerPrefs? partnerPrefs,
    String? height,
    List<String>? almaMaters,
    String? qualification,
    String? incomeRange,
    String? company,
    List<String>? photos,
    int? onboardingStep,
    String? sect,
    String? madhab,
    String? children,
    String? photoPrivacy,
    bool? showCaste,
    bool? allowFamilyShare,
    bool? showOnline,
    bool? intentConfirmed,
    bool? dataConsent,
    bool? candidateConsent,
    bool? quickStart,
    String? inviteCode,
    bool? nearbyOptIn,
    bool? allowContactRequests,
    String? subjectPhone,
    String? preferredLanguage,
    String? familyType,
    String? familyBackground,
    String? familyValues,
    String? familyLocation,
    String? siblings,
    String? brothers,
    String? sisters,
    List<String>? interests,
    String? smoking,
    String? fitness,
    String? graduationYear,
    String? educationStatus,
    String? employmentStatus,
    String? careerDescription,
  }) {
    return WardProfile(
      displayName: displayName ?? this.displayName,
      gender: gender ?? this.gender,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      phoneCode: phoneCode ?? this.phoneCode,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      city: city ?? this.city,
      country: country ?? this.country,
      education: education ?? this.education,
      profession: profession ?? this.profession,
      prayerFrequency: prayerFrequency ?? this.prayerFrequency,
      extraPractices: extraPractices ?? this.extraPractices,
      quranComfort: quranComfort ?? this.quranComfort,
      halalLifestyle: halalLifestyle ?? this.halalLifestyle,
      aboutMe: aboutMe ?? this.aboutMe,
      mode: mode ?? this.mode,
      guardian: guardian ?? this.guardian,
      waliVerified: waliVerified ?? this.waliVerified,
      updatedAt: updatedAt ?? this.updatedAt,
      managedBy: managedBy ?? this.managedBy,
      hasGender: hasGender ?? this.hasGender,
      maritalStatus: maritalStatus ?? this.maritalStatus,
      marriageReadiness: marriageReadiness ?? this.marriageReadiness,
      homeState: homeState ?? this.homeState,
      workCity: workCity ?? this.workCity,
      currentState: currentState ?? this.currentState,
      currentCountry: currentCountry ?? this.currentCountry,
      workSameAsHome: workSameAsHome ?? this.workSameAsHome,
      caste: caste ?? this.caste,
      partnerPrefs: partnerPrefs ?? this.partnerPrefs,
      height: height ?? this.height,
      almaMaters: almaMaters ?? this.almaMaters,
      qualification: qualification ?? this.qualification,
      incomeRange: incomeRange ?? this.incomeRange,
      company: company ?? this.company,
      photos: photos ?? this.photos,
      onboardingStep: onboardingStep ?? this.onboardingStep,
      sect: sect ?? this.sect,
      madhab: madhab ?? this.madhab,
      children: children ?? this.children,
      photoPrivacy: photoPrivacy ?? this.photoPrivacy,
      showCaste: showCaste ?? this.showCaste,
      allowFamilyShare: allowFamilyShare ?? this.allowFamilyShare,
      showOnline: showOnline ?? this.showOnline,
      intentConfirmed: intentConfirmed ?? this.intentConfirmed,
      dataConsent: dataConsent ?? this.dataConsent,
      candidateConsent: candidateConsent ?? this.candidateConsent,
      quickStart: quickStart ?? this.quickStart,
      inviteCode: inviteCode ?? this.inviteCode,
      nearbyOptIn: nearbyOptIn ?? this.nearbyOptIn,
      allowContactRequests: allowContactRequests ?? this.allowContactRequests,
      subjectPhone: subjectPhone ?? this.subjectPhone,
      preferredLanguage: preferredLanguage ?? this.preferredLanguage,
      familyType: familyType ?? this.familyType,
      familyBackground: familyBackground ?? this.familyBackground,
      familyValues: familyValues ?? this.familyValues,
      familyLocation: familyLocation ?? this.familyLocation,
      siblings: siblings ?? this.siblings,
      brothers: brothers ?? this.brothers,
      sisters: sisters ?? this.sisters,
      interests: interests ?? this.interests,
      smoking: smoking ?? this.smoking,
      fitness: fitness ?? this.fitness,
      graduationYear: graduationYear ?? this.graduationYear,
      educationStatus: educationStatus ?? this.educationStatus,
      employmentStatus: employmentStatus ?? this.employmentStatus,
      careerDescription: careerDescription ?? this.careerDescription,
    );
  }

  /// The caste asked for in a partner, or empty.
  String get partnerCaste => partnerPrefs.caste;

  int? get age {
    final dob = dateOfBirth;
    if (dob == null) return null;
    final now = DateTime.now();
    var years = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      years--;
    }
    return years;
  }

  Map<String, dynamic> toJson() => {
    'displayName': displayName,
    'gender': gender.name,
    'dateOfBirth': dateOfBirth?.millisecondsSinceEpoch,
    'phoneCode': phoneCode,
    'phone': phone,
    'email': email,
    'city': city,
    'country': country,
    'education': education,
    'profession': profession,
    'prayerFrequency': prayerFrequency?.name,
    'extraPractices': extraPractices,
    'quranComfort': quranComfort?.name,
    'halalLifestyle': halalLifestyle,
    'aboutMe': aboutMe,
    'mode': mode.name,
    'guardian': guardian?.toJson(),
    'waliVerified': waliVerified,
    'updatedAt': updatedAt?.millisecondsSinceEpoch,
    'managedBy': managedBy,
    'hasGender': hasGender,
    'maritalStatus': maritalStatus,
    'marriageReadiness': marriageReadiness,
    'homeState': homeState,
    'workCity': workCity,
    'currentState': currentState,
    'currentCountry': currentCountry,
    'workSameAsHome': workSameAsHome,
    'caste': caste,
    'partnerPrefs': partnerPrefs.toWire(),
    'height': height,
    'almaMaters': almaMaters,
    'qualification': qualification,
    'incomeRange': incomeRange,
    'company': company,
    'photos': photos,
    'onboardingStep': onboardingStep,
    'stepVersion': stepVersion,
    'sect': sect,
    'madhab': madhab,
    'children': children,
    'photoPrivacy': photoPrivacy,
    'showCaste': showCaste,
    'allowFamilyShare': allowFamilyShare,
    'showOnline': showOnline,
    'intentConfirmed': intentConfirmed,
    'dataConsent': dataConsent,
    'candidateConsent': candidateConsent,
    'quickStart': quickStart,
    'inviteCode': inviteCode,
    'preferredLanguage': preferredLanguage,
    'familyType': familyType,
    'familyBackground': familyBackground,
    'familyValues': familyValues,
    'familyLocation': familyLocation,
    'siblings': siblings,
    'brothers': brothers,
    'sisters': sisters,
    'interests': interests,
    'smoking': smoking,
    'fitness': fitness,
    'graduationYear': graduationYear,
    'educationStatus': educationStatus,
    'employmentStatus': employmentStatus,
    'careerDescription': careerDescription,
  };

  static WardProfile fromJson(Map<String, dynamic> json) => WardProfile(
    displayName: json['displayName'] as String? ?? '',
    gender: Gender.values.asNameMap()[json['gender']] ?? Gender.female,
    dateOfBirth: json['dateOfBirth'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(json['dateOfBirth'] as int),
    phoneCode: json['phoneCode'] as String? ?? '+91',
    phone: json['phone'] as String? ?? '',
    email: json['email'] as String? ?? '',
    city: json['city'] as String? ?? '',
    country: json['country'] as String? ?? '',
    education: json['education'] as String? ?? '',
    profession: json['profession'] as String? ?? '',
    prayerFrequency: _prayerIn(json),
    extraPractices:
        (json['extraPractices'] as List?)?.cast<String>() ?? const [],
    quranComfort: _quranIn(json),
    halalLifestyle:
        (json['halalLifestyle'] as List?)?.cast<String>() ?? const [],
    aboutMe: json['aboutMe'] as String? ?? '',
    mode: AccountFor.values.asNameMap()[json['mode']] ?? AccountFor.myself,
    guardian: json['guardian'] == null
        ? null
        : Guardian.fromJson((json['guardian'] as Map).cast<String, dynamic>()),
    waliVerified: json['waliVerified'] as bool? ?? false,
    updatedAt: json['updatedAt'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(json['updatedAt'] as int),
    managedBy: json['managedBy'] as String? ?? 'self',
    hasGender: json['hasGender'] as bool? ?? false,
    maritalStatus: json['maritalStatus'] as String? ?? '',
    marriageReadiness: json['marriageReadiness'] as String? ?? '',
    homeState: json['homeState'] as String? ?? '',
    workCity: json['workCity'] as String? ?? '',
    currentState: json['currentState'] as String? ?? '',
    currentCountry: json['currentCountry'] as String? ?? '',
    workSameAsHome: json['workSameAsHome'] as bool? ?? true,
    caste: json['caste'] as String? ?? '',
    partnerPrefs: json['partnerPrefs'] is Map
        ? PartnerPrefs.fromWire((json['partnerPrefs'] as Map).cast<String, dynamic>())
        : PartnerPrefs(caste: json['partnerCaste'] as String? ?? ''),
    height: json['height'] as String? ?? '',
    almaMaters: (json['almaMaters'] as List?)?.cast<String>() ?? const <String>[],
    qualification: json['qualification'] as String? ?? '',
    incomeRange: json['incomeRange'] as String? ?? '',
    company: json['company'] as String? ?? '',
    photos: (json['photos'] as List?)?.cast<String>() ?? const <String>[],
    // Saved on the phone before version 4, the steps were numbered as in version 3.
    onboardingStep: migrateStep(json['onboardingStep'] as int?, json['stepVersion'] as int? ?? 3),
    sect: json['sect'] as String? ?? '',
    madhab: json['madhab'] as String? ?? '',
    children: json['children'] as String? ?? '',
    photoPrivacy: json['photoPrivacy'] as String? ?? 'everyone',
    showCaste: json['showCaste'] as bool? ?? true,
    allowFamilyShare: json['allowFamilyShare'] as bool? ?? true,
    showOnline: json['showOnline'] as bool? ?? true,
    intentConfirmed: json['intentConfirmed'] as bool? ?? false,
    dataConsent: json['dataConsent'] as bool? ?? false,
    candidateConsent: json['candidateConsent'] as bool? ?? false,
    quickStart: json['quickStart'] as bool? ?? false,
    inviteCode: json['inviteCode'] as String? ?? '',
    preferredLanguage: json['preferredLanguage'] as String? ?? '',
    familyType: json['familyType'] as String? ?? '',
    familyBackground: json['familyBackground'] as String? ?? '',
    familyValues: json['familyValues'] as String? ?? '',
    familyLocation: json['familyLocation'] as String? ?? '',
    siblings: json['siblings'] as String? ?? '',
    brothers: json['brothers'] as String? ?? '',
    sisters: json['sisters'] as String? ?? '',
    interests: (json['interests'] as List?)?.cast<String>() ?? const <String>[],
    smoking: json['smoking'] as String? ?? '',
    fitness: json['fitness'] as String? ?? '',
    graduationYear: json['graduationYear'] as String? ?? '',
    educationStatus: json['educationStatus'] as String? ?? '',
    employmentStatus: json['employmentStatus'] as String? ?? '',
    careerDescription: json['careerDescription'] as String? ?? '',
  );

  /// The permanent address as one line, such as "Patna, Bihar, India".
  String get permanentAddress =>
      <String>[city, homeState, country].where((String s) => s.isNotEmpty).join(', ');

  /// The current address as one line. The permanent one while they are the same.
  String get currentAddress => workSameAsHome
      ? permanentAddress
      : <String>[workCity, currentState, currentCountry].where((String s) => s.isNotEmpty).join(', ');

  /// Full E.164 number, or empty when unset.
  String get e164Phone {
    final String digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.isEmpty ? '' : '$phoneCode$digits';
  }

  /// The fields stored in `drafts/{uid}`. Must stay in step with `Draft` in
  /// `functions/src/rules.ts`.
  Map<String, dynamic> toDraft({required bool? qualificationGraduate}) =>
      <String, dynamic>{
        'managedBy': managedBy,
        'fullName': displayName,
        if (hasGender) 'gender': gender.name,
        'maritalStatus': maritalStatus,
        'marriageReadiness': marriageReadiness,
        'homeCity': city,
        'homeState': homeState,
        'homeCountry': country,
        'workCity': workSameAsHome ? city : workCity,
        'currentState': workSameAsHome ? homeState : currentState,
        'currentCountry': workSameAsHome ? country : currentCountry,
        'workSameAsHome': workSameAsHome,
        'dateOfBirth': dateOfBirth?.millisecondsSinceEpoch,
        'caste': caste,
        ...partnerPrefs.toWire(),
        'height': height,
        'phoneCode': phoneCode,
        'phoneNumber': phone,
        'phone': e164Phone,
        'almaMaters': almaMaters,
        'qualification': qualification,
        'qualificationGraduate': ?qualificationGraduate,
        'profession': profession,
        'incomeRange': incomeRange,
        'company': company,
        'photos': photos,
        'aboutMe': aboutMe,
        'step': onboardingStep,
        'stepVersion': stepVersion,
        'subjectPhone': subjectPhone,
        'sect': sect,
        'madhab': madhab,
        'children': children,
        'photoPrivacy': photoPrivacy,
        'showCaste': showCaste,
        'allowFamilyShare': allowFamilyShare,
        'showOnline': showOnline,
        'intentConfirmed': intentConfirmed,
        'dataConsent': dataConsent,
        'candidateConsent': candidateConsent,
        'quickStart': quickStart,
        if (email.isNotEmpty) 'email': email,
        'inviteCode': inviteCode,
        'preferredLanguage': preferredLanguage,
        'familyType': familyType,
        'familyBackground': familyBackground,
        'familyValues': familyValues,
        'familyLocation': familyLocation,
        'siblings': siblings,
        'brothers': brothers,
        'sisters': sisters,
        'interests': interests,
        'smoking': smoking,
        'fitness': fitness,
        'graduationYear': graduationYear,
        'educationStatus': educationStatus,
        'employmentStatus': employmentStatus,
        'careerDescription': careerDescription,
        // Empty while not answered.
        'prayer': prayerFrequency?.label ?? '',
        'prayerFrequency': prayerFrequency?.name ?? '',
        'quranComfort': quranComfort?.name ?? '',
        'practices': <String>[...extraPractices, ...halalLifestyle],
        'extraPractices': extraPractices,
        'halalLifestyle': halalLifestyle,
      };

  /// The numbering of the steps today. Saved with the draft, so a change to
  /// the steps can move a member who was part-way through to the right one.
  /// Version 5 has the same steps as 4, and asks about salah and the Quran.
  static const int stepVersion = 5;

  /// Before version 5 the app saved "always" and "intermediate" for everyone,
  /// asked or not. With exactly those two and no lifestyle chosen, nobody can
  /// tell an answer from the default, so it counts as not answered.
  static bool _deenNotAsked(Map<String, dynamic> saved) =>
      ((saved['stepVersion'] as int?) ?? 0) < 5 &&
      saved['prayerFrequency'] == PrayerFrequency.always.name &&
      saved['quranComfort'] == QuranComfort.intermediate.name &&
      ((saved['halalLifestyle'] as List?) ?? const <Object?>[]).isEmpty;

  static PrayerFrequency? _prayerIn(Map<String, dynamic> saved) =>
      _deenNotAsked(saved) ? null : PrayerFrequency.values.asNameMap()[saved['prayerFrequency']];

  static QuranComfort? _quranIn(Map<String, dynamic> saved) =>
      _deenNotAsked(saved) ? null : QuranComfort.values.asNameMap()[saved['quranComfort']];

  /// Drafts saved under an older numbering resume at the matching step.
  /// Version 4 puts everything about the member first (steps 1 to 5), then the
  /// future partner (6), then verification (7) and review (8).
  static int migrateStep(int? step, int? version) {
    if (step == null) return 1;
    if (version == stepVersion || version == 4) return step;
    // Version 3: 1 basics, 2 personal and family, 3 partner, 4 education,
    // 5 photos, 6 verification, 7 review. Height and who the profile is for
    // moved to step 1, so someone on the old step 2 starts there again; the
    // partner page, all optional, now comes after their own details.
    final int v3 = _migrateToV3(step, version);
    return switch (v3) {
      <= 2 => 1,
      3 || 4 => 4,
      5 => 5,
      6 => 7,
      _ => 8,
    };
  }

  /// Version 3 gave "Your future partner" its own page, step 3.
  static int _migrateToV3(int step, int? version) {
    if (version == 3) return step;
    // Version 2: 1 basics, 2 personal and family, 3 education, 4 photos,
    // 5 verification, 6 review.
    final int v2 = version == 2
        ? step
        : switch (step) {
            // The first, seven-step flow.
            <= 4 => 1,
            5 => 3,
            6 => 4,
            _ => 5,
          };
    return v2 <= 2 ? v2 : v2 + 1;
  }

  static WardProfile fromDraft(Map<String, dynamic> d) => WardProfile(
        managedBy: d['managedBy'] as String? ?? 'self',
        displayName: d['fullName'] as String? ?? '',
        hasGender: d['gender'] != null,
        gender: Gender.values.asNameMap()[d['gender']] ?? Gender.female,
        maritalStatus: d['maritalStatus'] as String? ?? '',
        marriageReadiness: d['marriageReadiness'] as String? ?? '',
        city: d['homeCity'] as String? ?? '',
        homeState: d['homeState'] as String? ?? '',
        country: d['homeCountry'] as String? ?? '',
        workCity: d['workCity'] as String? ?? '',
        currentState: d['currentState'] as String? ?? '',
        currentCountry: d['currentCountry'] as String? ?? '',
        workSameAsHome: d['workSameAsHome'] as bool? ?? true,
        dateOfBirth: d['dateOfBirth'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(d['dateOfBirth'] as int),
        caste: d['caste'] as String? ?? '',
        partnerPrefs: PartnerPrefs.fromWire(d),
        height: d['height'] as String? ?? '',
        phoneCode: d['phoneCode'] as String? ?? '+91',
        phone: d['phoneNumber'] as String? ?? '',
        almaMaters: (d['almaMaters'] as List?)?.cast<String>() ?? const <String>[],
        qualification: d['qualification'] as String? ?? '',
        profession: d['profession'] as String? ?? '',
        incomeRange: d['incomeRange'] as String? ?? '',
        company: d['company'] as String? ?? '',
        photos: (d['photos'] as List?)?.cast<String>() ?? const <String>[],
        aboutMe: d['aboutMe'] as String? ?? '',
        onboardingStep: migrateStep(d['step'] as int?, d['stepVersion'] as int?),
        sect: d['sect'] as String? ?? '',
        madhab: d['madhab'] as String? ?? '',
        children: d['children'] as String? ?? '',
        photoPrivacy: d['photoPrivacy'] as String? ?? 'everyone',
        showCaste: d['showCaste'] as bool? ?? true,
        allowFamilyShare: d['allowFamilyShare'] as bool? ?? true,
        showOnline: d['showOnline'] as bool? ?? true,
        intentConfirmed: d['intentConfirmed'] as bool? ?? false,
        dataConsent: d['dataConsent'] as bool? ?? false,
        candidateConsent: d['candidateConsent'] as bool? ?? false,
        quickStart: d['quickStart'] as bool? ?? false,
        email: d['email'] as String? ?? '',
        inviteCode: d['inviteCode'] as String? ?? '',
        nearbyOptIn: d['nearbyOptIn'] as bool? ?? false,
        allowContactRequests: d['allowContactRequests'] as bool? ?? true,
        subjectPhone: d['subjectPhone'] as String? ?? '',
        preferredLanguage: d['preferredLanguage'] as String? ?? '',
        familyType: d['familyType'] as String? ?? '',
        familyBackground: d['familyBackground'] as String? ?? '',
        familyValues: d['familyValues'] as String? ?? '',
        familyLocation: d['familyLocation'] as String? ?? '',
        siblings: d['siblings'] as String? ?? '',
        brothers: d['brothers'] as String? ?? '',
        sisters: d['sisters'] as String? ?? '',
        interests: (d['interests'] as List?)?.cast<String>() ?? const <String>[],
        smoking: d['smoking'] as String? ?? '',
        fitness: d['fitness'] as String? ?? '',
        graduationYear: d['graduationYear'] as String? ?? '',
        educationStatus: d['educationStatus'] as String? ?? '',
        employmentStatus: d['employmentStatus'] as String? ?? '',
        careerDescription: d['careerDescription'] as String? ?? '',
        prayerFrequency: _prayerIn(d),
        quranComfort: _quranIn(d),
        extraPractices: (d['extraPractices'] as List?)?.cast<String>() ?? const <String>[],
        halalLifestyle: (d['halalLifestyle'] as List?)?.cast<String>() ?? const <String>[],
      );

  static String encode(WardProfile p) => jsonEncode(p.toJson());

  static WardProfile? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final dynamic decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) return null;
    return WardProfile.fromJson(decoded);
  }

  /// Fake ward persona used across guardian-side demo screens.
  static const WardProfile demoWard = WardProfile(
    displayName: 'Amina Al-Mansoor',
    gender: Gender.female,
    phoneCode: '+44',
    phone: '7700 900189',
    email: 'amina@example.com',
    city: 'London',
    education: 'Pharmacy — King\'s College',
    profession: 'Community Pharmacist',
    mode: AccountFor.myself,
    guardian: Guardian.seed,
    waliVerified: true,
  );
}
