import 'dart:convert';

import 'personality.dart';

/// A suitor / spouse candidate profile shown across discovery, matches,
/// chat and the full biodata sheet.
class MatchProfile {
  final String id;
  final String name;
  final int age;
  final String profession;
  final String location;
  final String imageUrl;
  final bool isWaliVerified;
  final List<String> faithTags;
  final String marriageQuote;
  final String sect;
  final String height;
  final String education;
  final String relocation;
  final List<String> religiousPractices;
  final String waliName;
  final String waliRelation;

  // Biodata sheet extras.
  final String aboutMe;
  final String maritalStatus;
  final String nationality;
  final String languages;
  final List<String> hobbies;

  // card extras.
  final String university;
  final String employer;
  final String caste;
  final int matchPercent;
  final bool isSelfManaged;
  final bool isNew;

  /// Today's suggestion, picked by the server. It leads the Today deck.
  final bool isProfileOfDay;

  /// Shown once the strict deck ran out: a little outside this member's own
  /// preferences (age, for now). The other side's preferences still fit.
  final bool isNearFit;
  final String marriageReadiness;
  final int replyRate;
  final String degreeLevel;
  final String professionField;

  /// All photos, first is the card image. Empty for seeded demo profiles.
  final List<String> photos;
  final bool isVerified;

  /// Photos held back until a match. Set by the server.
  final bool photosHidden;

  /// The member masks their profile: [photos] are blurred copies until a match.
  final bool photosMasked;

  /// A Premium member right now. Shown as a badge.
  final bool isPremium;

  /// School of thought, such as Hanafi. Empty for profiles from before it was asked.
  final String madhab;

  /// Their personality quiz result, if they took it.
  final Personality? personality;

  /// Documents a reviewer approved.
  final List<String> verifiedDocs;
  final int? activeDaysAgo;

  /// Using the app right now, as of when the card was loaded.
  final bool activeNow;
  final String children;
  final bool allowFamilyShare;

  /// 'male' or 'female'. Used to choose demo profiles; the server filters real ones.
  final String gender;

  // Shown on the full profile, section by section.
  final String prayer;
  /// The city of the current address. Its old name stays, for older builds.
  final String workCity;

  /// The state of the current address. Empty on profiles made before it was asked.
  final String currentState;

  /// Where they live now, such as "Delhi, Delhi", or empty when it is the
  /// same city as [location], the permanent address.
  String get currentAddress {
    final String now = <String>[workCity, currentState].where((String s) => s.isNotEmpty).join(', ');
    final String home = location.split(',').first.trim().toLowerCase();
    return workCity.trim().isEmpty || workCity.trim().toLowerCase() == home ? '' : now;
  }
  final String employmentStatus;
  final String educationStatus;
  final String graduationYear;
  final String careerDescription;

  /// Family details. The server sends them only once both have matched,
  /// which [familyShared] records.
  final String familyType;
  final String familyBackground;
  final String familyValues;
  final String familyLocation;
  final String siblings;

  /// How many brothers and sisters, from [OptionLists.siblingNumbers]. Empty when not given.
  final String brothers;
  final String sisters;
  final bool familyShared;

  /// Smoking and fitness answers. Empty when not given. Interests are in [hobbies].
  final String smoking;
  final String fitness;

  const MatchProfile({
    required this.id,
    required this.name,
    required this.age,
    required this.profession,
    required this.location,
    required this.imageUrl,
    required this.isWaliVerified,
    required this.faithTags,
    required this.marriageQuote,
    required this.sect,
    required this.height,
    required this.education,
    required this.relocation,
    required this.religiousPractices,
    required this.waliName,
    required this.waliRelation,
    this.aboutMe = '',
    this.maritalStatus = 'Never married',
    this.nationality = 'United Kingdom',
    this.languages = 'English, Arabic',
    this.hobbies = const [],
    this.university = '',
    this.employer = '',
    this.caste = 'Beyond Caste',
    this.matchPercent = 80,
    this.isSelfManaged = true,
    this.isNew = false,
    this.isProfileOfDay = false,
    this.isNearFit = false,
    this.marriageReadiness = 'Ready within 1 year',
    this.replyRate = 95,
    this.degreeLevel = '',
    this.professionField = '',
    this.photos = const <String>[],
    this.isVerified = false,
    this.photosHidden = false,
    this.photosMasked = false,
    this.isPremium = false,
    this.madhab = '',
    this.personality,
    this.verifiedDocs = const <String>[],
    this.activeDaysAgo,
    this.activeNow = false,
    this.children = '',
    this.allowFamilyShare = true,
    this.gender = 'male',
    this.prayer = '',
    this.workCity = '',
    this.currentState = '',
    this.employmentStatus = '',
    this.educationStatus = '',
    this.graduationYear = '',
    this.careerDescription = '',
    this.familyType = '',
    this.familyBackground = '',
    this.familyValues = '',
    this.familyLocation = '',
    this.siblings = '',
    this.brothers = '',
    this.sisters = '',
    this.familyShared = false,
    this.smoking = '',
    this.fitness = '',
  });

  /// Shown while a real profile is loading or after it became unavailable.
  factory MatchProfile.unknown(String id) => MatchProfile(
        id: id,
        name: 'Member',
        age: 0,
        profession: '',
        location: '',
        imageUrl: '',
        isWaliVerified: false,
        faithTags: const <String>[],
        marriageQuote: '',
        sect: '',
        height: '',
        education: '',
        relocation: '',
        religiousPractices: const <String>[],
        waliName: '',
        waliRelation: '',
        caste: '',
      );

  /// Maps a card returned by `fetchIntroductions` / `getProfiles`.
  factory MatchProfile.fromCard(Map<String, dynamic> c) {
    final List<String> photos =
        (c['photos'] as List?)?.cast<String>() ?? const <String>[];
    final Map<String, dynamic>? family = (c['family'] as Map?)?.cast<String, dynamic>();
    return MatchProfile(
      id: c['id'] as String,
      name: c['name'] as String? ?? 'Member',
      age: (c['age'] as num?)?.toInt() ?? 0,
      profession: c['profession'] as String? ?? '',
      location: c['location'] as String? ?? '',
      imageUrl: photos.isEmpty ? '' : photos.first,
      photos: photos,
      isWaliVerified: false,
      isVerified: c['verified'] as bool? ?? false,
      faithTags: const <String>[],
      marriageQuote: c['aboutMe'] as String? ?? '',
      aboutMe: c['aboutMe'] as String? ?? '',
      photosHidden: c['photosHidden'] as bool? ?? false,
      photosMasked: c['photosMasked'] == true,
      isPremium: c['premium'] == true,
      madhab: c['madhab'] as String? ?? '',
      personality: Personality.fromMap(c['personality']),
      verifiedDocs: (c['verifiedDocs'] as List?)?.cast<String>() ?? const <String>[],
      activeDaysAgo: (c['activeDaysAgo'] as num?)?.toInt(),
      activeNow: c['activeNow'] == true,
      children: c['children'] as String? ?? '',
      allowFamilyShare: c['allowFamilyShare'] as bool? ?? true,
      sect: c['sect'] as String? ?? '',
      height: c['height'] as String? ?? '',
      education: c['education'] as String? ?? '',
      relocation: '',
      religiousPractices: (c['practices'] as List?)?.cast<String>() ?? const <String>[],
      waliName: '',
      waliRelation: '',
      maritalStatus: c['maritalStatus'] as String? ?? '',
      nationality: c['country'] as String? ?? '',
      languages: c['languages'] as String? ?? '',
      university: c['university'] as String? ?? '',
      employer: c['employer'] as String? ?? '',
      caste: c['caste'] as String? ?? '',
      matchPercent: (c['matchPercent'] as num?)?.toInt() ?? 0,
      isSelfManaged: c['selfManaged'] as bool? ?? true,
      isNew: c['isNew'] as bool? ?? false,
      isProfileOfDay: c['profileOfDay'] as bool? ?? false,
      isNearFit: c['nearFit'] as bool? ?? false,
      marriageReadiness: c['marriageReadiness'] as String? ?? '',
      replyRate: 0,
      prayer: c['prayer'] as String? ?? '',
      workCity: c['workCity'] as String? ?? '',
      currentState: c['currentState'] as String? ?? '',
      employmentStatus: c['employmentStatus'] as String? ?? '',
      educationStatus: c['educationStatus'] as String? ?? '',
      graduationYear: '${c['graduationYear'] ?? ''}',
      careerDescription: c['careerDescription'] as String? ?? '',
      familyType: family?['type'] as String? ?? '',
      familyBackground: family?['background'] as String? ?? '',
      familyValues: family?['values'] as String? ?? '',
      familyLocation: family?['location'] as String? ?? '',
      siblings: family?['siblings'] as String? ?? '',
      brothers: family?['brothers'] as String? ?? '',
      sisters: family?['sisters'] as String? ?? '',
      familyShared: family != null,
      hobbies: (c['interests'] as List?)?.whereType<String>().toList() ?? const <String>[],
      smoking: c['smoking'] as String? ?? '',
      fitness: c['fitness'] as String? ?? '',
    );
  }

  String get firstName => name.split(' ').first;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'age': age,
    'profession': profession,
    'location': location,
    'imageUrl': imageUrl,
    'isWaliVerified': isWaliVerified,
    'faithTags': faithTags,
    'marriageQuote': marriageQuote,
    'sect': sect,
    'madhab': madhab,
    'personality': ?personality?.toMap(),
    'isPremium': isPremium,
    'photosMasked': photosMasked,
    'height': height,
    'education': education,
    'relocation': relocation,
    'religiousPractices': religiousPractices,
    'waliName': waliName,
    'waliRelation': waliRelation,
    'aboutMe': aboutMe,
    'maritalStatus': maritalStatus,
    'nationality': nationality,
    'languages': languages,
    'hobbies': hobbies,
    'university': university,
    'employer': employer,
    'caste': caste,
    'matchPercent': matchPercent,
    'isSelfManaged': isSelfManaged,
    'isNew': isNew,
    'isNearFit': isNearFit,
    'activeNow': activeNow,
    'marriageReadiness': marriageReadiness,
    'replyRate': replyRate,
    'degreeLevel': degreeLevel,
    'professionField': professionField,
    'prayer': prayer,
    'workCity': workCity,
    'currentState': currentState,
    'employmentStatus': employmentStatus,
    'educationStatus': educationStatus,
    'graduationYear': graduationYear,
    'careerDescription': careerDescription,
    'familyType': familyType,
    'familyBackground': familyBackground,
    'familyValues': familyValues,
    'familyLocation': familyLocation,
    'siblings': siblings,
    'brothers': brothers,
    'sisters': sisters,
    'familyShared': familyShared,
    'smoking': smoking,
    'fitness': fitness,
  };

  factory MatchProfile.fromJson(Map<String, dynamic> json) => MatchProfile(
    id: json['id'] as String,
    name: json['name'] as String,
    age: json['age'] as int,
    profession: json['profession'] as String,
    location: json['location'] as String,
    imageUrl: json['imageUrl'] as String,
    isWaliVerified: json['isWaliVerified'] as bool? ?? false,
    faithTags: (json['faithTags'] as List?)?.cast<String>() ?? const [],
    marriageQuote: json['marriageQuote'] as String? ?? '',
    sect: json['sect'] as String? ?? '',
    madhab: json['madhab'] as String? ?? '',
    personality: Personality.fromMap(json['personality']),
    isPremium: json['isPremium'] as bool? ?? false,
    photosMasked: json['photosMasked'] as bool? ?? false,
    height: json['height'] as String? ?? '',
    education: json['education'] as String? ?? '',
    relocation: json['relocation'] as String? ?? '',
    religiousPractices:
        (json['religiousPractices'] as List?)?.cast<String>() ?? const [],
    waliName: json['waliName'] as String? ?? '',
    waliRelation: json['waliRelation'] as String? ?? '',
    aboutMe: json['aboutMe'] as String? ?? '',
    maritalStatus: json['maritalStatus'] as String? ?? 'Never married',
    nationality: json['nationality'] as String? ?? 'United Kingdom',
    languages: json['languages'] as String? ?? 'English, Arabic',
    hobbies: (json['hobbies'] as List?)?.cast<String>() ?? const [],
    university: json['university'] as String? ?? '',
    employer: json['employer'] as String? ?? '',
    caste: json['caste'] as String? ?? 'Beyond Caste',
    matchPercent: json['matchPercent'] as int? ?? 80,
    isSelfManaged: json['isSelfManaged'] as bool? ?? true,
    isNew: json['isNew'] as bool? ?? false,
    isNearFit: json['isNearFit'] as bool? ?? false,
    activeNow: json['activeNow'] as bool? ?? false,
    marriageReadiness:
        json['marriageReadiness'] as String? ?? 'Ready within 1 year',
    replyRate: json['replyRate'] as int? ?? 95,
    degreeLevel: json['degreeLevel'] as String? ?? '',
    professionField: json['professionField'] as String? ?? '',
    prayer: json['prayer'] as String? ?? '',
    workCity: json['workCity'] as String? ?? '',
    currentState: json['currentState'] as String? ?? '',
    employmentStatus: json['employmentStatus'] as String? ?? '',
    educationStatus: json['educationStatus'] as String? ?? '',
    graduationYear: json['graduationYear'] as String? ?? '',
    careerDescription: json['careerDescription'] as String? ?? '',
    familyType: json['familyType'] as String? ?? '',
    familyBackground: json['familyBackground'] as String? ?? '',
    familyValues: json['familyValues'] as String? ?? '',
    familyLocation: json['familyLocation'] as String? ?? '',
    siblings: json['siblings'] as String? ?? '',
    brothers: json['brothers'] as String? ?? '',
    sisters: json['sisters'] as String? ?? '',
    familyShared: json['familyShared'] as bool? ?? false,
    smoking: json['smoking'] as String? ?? '',
    fitness: json['fitness'] as String? ?? '',
  );

  static String encodeList(List<MatchProfile> list) =>
      jsonEncode(list.map((p) => p.toJson()).toList());

  static List<MatchProfile> decodeList(String raw) {
    final dynamic decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    return decoded
        .cast<Map<String, dynamic>>()
        .map(MatchProfile.fromJson)
        .toList();
  }

  // ─── Seed directory (mock backend) ────────────────────────────────────────

  static const MatchProfile zayd = MatchProfile(
    id: 'zayd-1',
    name: 'Zayd Al-Faruqi',
    age: 29,
    profession: 'Software Architect',
    location: 'London, UK',
    imageUrl: '', // no licensed demo photo — renders the placeholder
    isWaliVerified: true,
    faithTags: [
      'Prays 5x daily',
      'Strictly Halal',
      'Nikah: 6-12 mos',
      'Sunni / Practicing',
    ],
    marriageQuote:
        'Building a tranquil home grounded in mutual mercy (Rahmah), steady companionship, and values that inspire toward Jannah.',
    sect: 'Sunni / Hanafi',
    height: '5\'11" (180 cm)',
    education: 'M.Sc. Computer Science (Imperial)',
    relocation: 'Open to discuss within UK / Europe',
    religiousPractices: [
      'Salah: Always prays 5 daily prayers on time',
      'Diet: Strictly Halal & Zabiha only',
      'Quran: Daily recitation & weekly tafseer circle',
      'Finances: Strives for ethical, Riba-free home financing',
    ],
    waliName: 'Br. Tariq Al-Faruqi',
    waliRelation: 'Father',
    aboutMe:
        'Practising Londoner who loves weekend hiking, tafseer circles and building things that matter. Raised with strong family ties and a deep respect for the deen.',
    languages: 'English, Arabic, Urdu',
    hobbies: ['Hiking', 'Tafseer circles', 'Chess', 'Coding'],
    university: 'M.Sc. Computer Science • Imperial College London',
    employer: 'Software Architect, Revolut',
    caste: 'Beyond Caste',
    matchPercent: 91,
    isSelfManaged: false,
    marriageReadiness: 'Ready within 6 months',
    replyRate: 96,
    degreeLevel: 'Masters',
    professionField: 'Engineering',
    prayer: 'Five times a day',
    workCity: 'London',
    employmentStatus: 'Working',
    graduationYear: '2018',
    familyType: 'Nuclear',
    familyValues: 'Religious',
    familyLocation: 'London, UK',
    siblings: '1 brother, 1 sister',
    familyShared: true,
  );

  static const MatchProfile farhan = MatchProfile(
    id: 'farhan-2',
    name: 'Farhan Siddiqui',
    age: 30,
    profession: 'Chartered Architect',
    location: 'Birmingham, UK',
    imageUrl: '', // no licensed demo photo — renders the placeholder
    isWaliVerified: true,
    isVerified: true,
    activeNow: true,
    faithTags: ['Prays 5x daily', 'Maliki', 'Nikah: 3-6 mos', 'Quran fluent'],
    marriageQuote:
        'Seeking a partnership where faith leads first — a household of sabr, shukr and shared ibadah.',
    sect: 'Sunni / Maliki',
    height: '6\'0" (183 cm)',
    education: 'MArch, Manchester School of Architecture',
    relocation: 'Ready to relocate within UK',
    religiousPractices: [
      'Salah: Consistent with sunnah rak\'ahs',
      'Diet: Halal, avoids restaurants without certification',
      'Quran: Completed hifz of Juz 30',
      'Masjid: Active in weekend school volunteering',
    ],
    waliName: 'Br. Abdul Basit Siddiqui',
    waliRelation: 'Father',
    aboutMe:
        'Architect who sketches masjids in his free time. Family-oriented, calm temperament, and serious about building a home upon the Quran and Sunnah.',
    languages: 'English, Urdu, Arabic',
    hobbies: ['Sketching', 'Cricket', 'Arabic calligraphy', 'Volunteering'],
    university: 'MArch, Manchester School of Architecture',
    employer: 'Chartered Architect, Foster + Partners',
    caste: 'Syed',
    matchPercent: 84,
    isSelfManaged: true,
    marriageReadiness: 'Ready within 1 year',
    replyRate: 92,
    degreeLevel: 'Masters',
    professionField: 'Architecture',
    prayer: 'Five times a day',
    workCity: 'Birmingham',
    employmentStatus: 'Working',
  );

  static const MatchProfile imran = MatchProfile(
    id: 'imran-3',
    name: 'Imran Haque',
    age: 27,
    profession: 'NHS Pharmacist',
    location: 'Manchester, UK',
    imageUrl: '', // no licensed demo photo — renders the placeholder
    isWaliVerified: true,
    faithTags: ['Prays 5x daily', 'Hanafi', 'Nikah: 12 mos', 'Hafiz'],
    marriageQuote:
        'A simple, deen-centred life: sincere intention, honest earnings and a spouse who reminds me of Allah.',
    sect: 'Sunni / Hanafi',
    height: '5\'9" (175 cm)',
    education: 'MPharm, University of Bath',
    relocation: 'Flexible across northern England',
    religiousPractices: [
      'Salah: Jumu\'ah sakoon + daily prayers at masjid when possible',
      'Diet: Halal only, learning sunnah nutrition',
      'Quran: Hafiz, leads taraweeh each Ramadan',
      'Charity: Monthly sadaqah standing order',
    ],
    waliName: 'Br. Yusuf Haque',
    waliRelation: 'Brother',
    aboutMe:
        'Hafiz al-Quran and a community khutbah helper. Career stable, health conscious, and looking for a partner to grow in iman together.',
    languages: 'English, Bengali, Arabic',
    hobbies: ['Qirat practice', 'Cycling', 'Cooking', 'Book club'],
    university: 'MPharm, University of Bath',
    employer: 'NHS Pharmacist, St Mary\'s Hospital',
    caste: 'Beyond Caste',
    matchPercent: 88,
    isSelfManaged: true,
    isNew: true,
    marriageReadiness: 'Ready within 1 year',
    replyRate: 89,
    degreeLevel: 'Masters',
    professionField: 'Healthcare',
    prayer: 'Five times a day',
    workCity: 'Manchester',
    employmentStatus: 'Working',
    graduationYear: '2021',
    careerDescription: 'Hospital pharmacist on the cardiology ward, studying for an independent prescriber course.',
  );

  static const MatchProfile bilal = MatchProfile(
    id: 'bilal-4',
    name: 'Bilal Osman',
    age: 32,
    profession: 'Secondary School Teacher',
    location: 'Leicester, UK',
    imageUrl: '', // no licensed demo photo — renders the placeholder
    isWaliVerified: false,
    faithTags: ['Prays 5x daily', 'Shafi\'i', 'Nikah: 6-12 mos', 'Deen mentor'],
    marriageQuote:
        'Raising children who love Allah is my dream — looking for a mother figure of values and steady kindness.',
    sect: 'Sunni / Shafi\'i',
    height: '6\'1" (185 cm)',
    education: 'BA Education, PGCE — Leicester',
    relocation: 'Willing to relocate to GCC',
    religiousPractices: [
      'Salah: Punctual, plus weekly halaqah attendance',
      'Diet: Halal, minimal processed food',
      'Quran: Daily morning adhkar & recitation',
      'Teaching: Sunday Islamic school instructor',
    ],
    waliName: 'Br. Mohammed Osman',
    waliRelation: 'Uncle',
    aboutMe:
        'A teacher of teenagers by day and youth-mentor on weekends. Patient, humorous, and rooted in Baloch family traditions.',
    languages: 'English, Somali, Arabic',
    hobbies: ['Mentoring', 'Football', 'Poetry', 'Dawah work'],
    university: 'BA Education, PGCE — University of Leicester',
    employer: 'Secondary School Teacher, Leicester Grammar',
    caste: 'Sheikh',
    matchPercent: 76,
    isSelfManaged: true,
    marriageReadiness: 'Ready after 1 year',
    replyRate: 94,
    degreeLevel: 'Bachelors',
    professionField: 'Education',
  );

  static const MatchProfile salman = MatchProfile(
    id: 'salman-5',
    name: 'Salman Radwan',
    age: 31,
    profession: 'Chartered Accountant',
    location: 'Dubai, UAE',
    imageUrl: '', // no licensed demo photo — renders the placeholder
    isWaliVerified: true,
    faithTags: ['Prays 5x daily', 'Hanafi', 'Nikah: 3-6 mos', 'Riba-free'],
    marriageQuote:
        'Comfort of a home begins with halal earnings and a spouse who is your quiet strength.',
    sect: 'Sunni / Hanafi',
    height: '5\'10" (178 cm)',
    education: 'BSc Accounting — Cairo, ACCA qualified',
    relocation: 'Open to UK / Canada',
    religiousPractices: [
      'Salah: Organisation jama\'ah + personal awrad',
      'Diet: Halal and practising moderation',
      'Quran: Weekly tafseer study with peers',
      'Finance: 100% halal investing, no riba',
    ],
    waliName: 'Br. Idris Radwan',
    waliRelation: 'Father',
    aboutMe:
        'Cairo-raised, Dubai-based finance professional. Balanced between holding a career and keeping the home a sanctuary.',
    languages: 'English, Arabic, French',
    hobbies: ['Swimming', 'Tafseer study', 'Travel', 'Photography'],
    university: 'BSc Accounting, ACCA — Cairo University',
    employer: 'Chartered Accountant, Deloitte',
    caste: 'Beyond Caste',
    matchPercent: 81,
    isSelfManaged: false,
    isNew: true,
    marriageReadiness: 'Ready within 6 months',
    replyRate: 97,
    degreeLevel: 'Bachelors',
    professionField: 'Finance',
  );

  /// Demo directory mirrored from the Chaperone Onboarding mock data.
  static const List<MatchProfile> seeds = <MatchProfile>[
    zayd,
    farhan,
    imran,
    bilal,
    salman,
  ];

  /// Sample women shown to male members in demo builds.
  static const List<MatchProfile> femaleSeeds = <MatchProfile>[
    MatchProfile(
      id: 'hafsa-1',
      isVerified: true,
      activeNow: true,
      name: 'Hafsa Qureshi',
      age: 26,
      profession: 'Paediatric Doctor',
      location: 'Lucknow, Uttar Pradesh',
      imageUrl: '',
      isWaliVerified: false,
      faithTags: <String>[],
      marriageQuote: 'Hoping to build a calm home with kindness and shared deen.',
      sect: 'Sunni',
      height: '5\'3"',
      education: 'MBBS — Aligarh Muslim University',
      relocation: 'Open to discuss',
      religiousPractices: <String>[],
      waliName: '',
      waliRelation: '',
      aboutMe: 'Hoping to build a calm home with kindness and shared deen.',
      maritalStatus: 'Never married',
      nationality: 'India',
      languages: 'Urdu, Hindi, English',
      university: 'Aligarh Muslim University',
      employer: 'Paediatric Doctor',
      caste: 'Beyond Caste',
      matchPercent: 87,
      marriageReadiness: 'Ready within 1 year',
      degreeLevel: 'MBBS',
      professionField: 'Healthcare',
      gender: 'female',
    ),
    MatchProfile(
      id: 'sumayya-2',
      name: 'Sumayya Ansari',
      age: 25,
      profession: 'Software Engineer',
      location: 'Bengaluru, Karnataka',
      imageUrl: '',
      isWaliVerified: false,
      faithTags: <String>[],
      marriageQuote: 'Looking for an honest partner who values family and growth.',
      sect: 'Sunni',
      height: '5\'4"',
      education: 'B.Tech / BE — Jamia Millia Islamia',
      relocation: 'Open to discuss',
      religiousPractices: <String>[],
      waliName: '',
      waliRelation: '',
      aboutMe: 'Looking for an honest partner who values family and growth.',
      maritalStatus: 'Never married',
      nationality: 'India',
      languages: 'Urdu, Hindi, English',
      university: 'Jamia Millia Islamia',
      employer: 'Software Engineer',
      caste: 'Beyond Caste',
      matchPercent: 84,
      marriageReadiness: 'Ready within 6 months',
      degreeLevel: 'B.Tech / BE',
      professionField: 'Engineering',
      gender: 'female',
    ),
    MatchProfile(
      id: 'noor-3',
      name: 'Noor Siddiqui',
      age: 27,
      profession: 'Chartered Accountant',
      location: 'Mumbai, Maharashtra',
      imageUrl: '',
      isWaliVerified: false,
      faithTags: <String>[],
      marriageQuote: 'A simple nikah and a sincere marriage matter most to me.',
      sect: 'Just Muslim',
      height: '5\'2"',
      education: 'B.Com — Mumbai University',
      relocation: 'Open to discuss',
      religiousPractices: <String>[],
      waliName: '',
      waliRelation: '',
      aboutMe: 'A simple nikah and a sincere marriage matter most to me.',
      maritalStatus: 'Never married',
      nationality: 'India',
      languages: 'Urdu, Hindi, English',
      university: 'Mumbai University',
      employer: 'Chartered Accountant',
      caste: 'Beyond Caste',
      matchPercent: 79,
      marriageReadiness: 'Ready within 1 year',
      degreeLevel: 'B.Com',
      professionField: 'Finance',
      gender: 'female',
    ),
    MatchProfile(
      id: 'iqra-4',
      name: 'Iqra Khan',
      age: 24,
      profession: 'Lecturer',
      location: 'Delhi',
      imageUrl: '',
      isWaliVerified: false,
      faithTags: <String>[],
      marriageQuote: 'Education and good character are what I value most.',
      sect: 'Sunni',
      height: '5\'5"',
      education: 'MA — Delhi University',
      relocation: 'Open to discuss',
      religiousPractices: <String>[],
      waliName: '',
      waliRelation: '',
      aboutMe: 'Education and good character are what I value most.',
      maritalStatus: 'Never married',
      nationality: 'India',
      languages: 'Urdu, Hindi, English',
      university: 'Delhi University',
      employer: 'Lecturer',
      caste: 'Beyond Caste',
      matchPercent: 82,
      marriageReadiness: 'Planning for the future',
      degreeLevel: 'MA',
      professionField: 'Education',
      gender: 'female',
    ),
    MatchProfile(
      id: 'rukhsar-5',
      name: 'Rukhsar Shaikh',
      age: 29,
      profession: 'Architect',
      location: 'Hyderabad, Telangana',
      imageUrl: '',
      isWaliVerified: false,
      faithTags: <String>[],
      marriageQuote: 'Divorced, with a clear heart and hope for a fresh start.',
      sect: 'Sunni',
      height: '5\'3"',
      education: 'B.Arch — Osmania University',
      relocation: 'Open to discuss',
      religiousPractices: <String>[],
      waliName: '',
      waliRelation: '',
      aboutMe: 'Divorced, with a clear heart and hope for a fresh start.',
      maritalStatus: 'Divorced',
      nationality: 'India',
      languages: 'Urdu, Hindi, English',
      university: 'Osmania University',
      employer: 'Architect',
      caste: 'Beyond Caste',
      matchPercent: 80,
      marriageReadiness: 'Actively looking to marry now',
      degreeLevel: 'B.Arch',
      professionField: 'Architecture',
      gender: 'female',
      children: 'No children',
    ),
  ];

  /// More sample profiles, so the free limit can be reached in demo builds.
  static final Map<String, List<MatchProfile>> _extras = <String, List<MatchProfile>>{};

  static List<MatchProfile> demoExtras(String gender) =>
      _extras[gender] ??= _buildExtras(gender);

  static List<MatchProfile> _buildExtras(String gender) {
    const List<String> women = <String>['Aaliya', 'Bushra', 'Fariha', 'Ghazala', 'Hina', 'Javeria', 'Kulsum', 'Lubna', 'Mehwish', 'Nida', 'Rabia', 'Saba', 'Tahira', 'Uzma', 'Yumna', 'Zoya'];
    const List<String> men = <String>['Adil', 'Danish', 'Ehsan', 'Faisal', 'Ghulam', 'Haris', 'Junaid', 'Kashif', 'Luqman', 'Mudassir', 'Nadeem', 'Owais', 'Rehan', 'Shoaib', 'Tariq', 'Yasir'];
    const List<String> cities = <String>['Delhi', 'Lucknow', 'Mumbai', 'Hyderabad', 'Bengaluru', 'Aligarh'];
    final List<String> names = gender == 'female' ? women : men;
    return <MatchProfile>[
      for (int i = 0; i < names.length; i++)
        MatchProfile(
          id: 'demo-$gender-$i',
          name: '${names[i]} Sample',
          age: 24 + i % 9,
          profession: 'Software Engineer / Developer',
          location: cities[i % cities.length],
          imageUrl: '',
          isWaliVerified: false,
          faithTags: const <String>[],
          marriageQuote: 'Looking for a sincere partner for nikah.',
          sect: 'Sunni',
          height: '5\'6"',
          education: 'B.Tech / BE',
          relocation: 'Open to discuss',
          religiousPractices: const <String>[],
          waliName: '',
          waliRelation: '',
          aboutMe: 'Sample profile for this demo build.',
          nationality: 'India',
          languages: 'Urdu, Hindi, English',
          university: 'Delhi University',
          employer: 'Sample Company',
          matchPercent: 70 + i % 20,
          gender: gender,
        ),
    ];
  }

  static List<MatchProfile>? _all;

  static MatchProfile byId(String id) =>
      (_all ??= <MatchProfile>[
        ...seeds,
        ...femaleSeeds,
        ...demoExtras('male'),
        ...demoExtras('female'),
      ]).firstWhere(
        (p) => p.id == id,
        orElse: () => zayd,
      );
}
