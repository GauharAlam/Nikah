import 'india_places.dart';

/// Selectable values for onboarding and filters. Server config can override
/// these later; the app always has a working list.
class OptionLists {
  OptionLists._();

  static const List<String> maritalStatus = <String>[
    'Never married',
    'Divorced',
    'Widowed',
  ];

  static const List<String> marriageReadiness = <String>[
    'Actively looking to marry now',
    'Ready within 6 months',
    'Ready within 1 year',
    'Planning for the future',
    'Just exploring',
  ];

  static const List<String> familyTypes = <String>['Joint family', 'Nuclear family', 'Other'];

  static const List<String> familyValues = <String>[
    'Religious', 'Practising', 'Moderate', 'Liberal',
  ];

  /// How many brothers, and how many sisters.
  static const List<String> siblingNumbers = <String>['0', '1', '2', '3', '4', '5 or more'];

  /// Things a member enjoys. Pick up to [maxInterests].
  static const List<String> interests = <String>[
    'Reading books', 'Trekking', 'Travel', 'Cooking', 'Sports', 'Fitness', 'Photography', 'Art and craft',
    'Writing', 'Volunteering', 'Quran study', 'Islamic history', 'Gaming', 'Gardening', 'Technology', 'Nature walks',
  ];
  static const int maxInterests = 8;

  static const List<String> smokingHabits = <String>['Never', 'Sometimes', 'Regularly'];
  static const List<String> fitnessHabits = <String>['Gym regularly', 'Sometimes', 'Not really'];

  static const List<String> halalLifestyle = <String>[
    'Strictly Halal & Zabiha',
    'No riba / halal finance',
    'Modest wardrobe policy',
    'Avoids music & free mixing',
    'Regular masjid attendance',
    'Weekly halaqah',
  ];

  static const List<String> educationStatuses = <String>['Completed', 'Currently studying'];

  static const List<String> employmentStatuses = <String>[
    'Employed', 'Self-employed', 'Business owner', 'Student', 'Not working',
  ];

  static const List<String> languages = <String>[
    'English', 'Hindi', 'Urdu', 'Arabic', 'Bengali', 'Malayalam', 'Tamil', 'Telugu',
    'Marathi', 'Gujarati', 'Kannada', 'Punjabi', 'Kashmiri', 'Other',
  ];

  static const String beyondCaste = 'Beyond Caste';
  static const String noCaste = 'Prefer not to say';

  static const List<String> sects = <String>[
    'Sunni',
    'Shia',
    'Ahl-e-Hadith',
    'Just Muslim',
    'Prefer not to say',
  ];

  /// Schools of thought. Must stay in step with `MADHABS` in `functions/src/rules.ts`.
  static const List<String> madhabs = <String>[
    'Hanafi',
    "Shafi'i",
    'Maliki',
    'Hanbali',
    'Salafi',
    'None',
  ];

  static const List<String> children = <String>[
    'No children',
    'Yes, living with me',
    'Yes, not living with me',
  ];

  static const List<String> reportReasons = <String>[
    'Asked for money',
    'Pushed investment or crypto',
    'Asked to leave the app quickly',
    'Fake profile',
    'Already married',
    'Inappropriate photos or messages',
    'Harassment',
  ];

  static const List<String> castes = <String>[
    beyondCaste,
    noCaste,
    'Syed',
    'Shaikh',
    'Pathan',
    'Khan',
    'Mughal',
    'Ansari',
    'Qureshi',
    'Siddiqui',
    'Rajput',
    'Malik',
    'Other',
  ];

  /// Value is whether the qualification meets the graduates-only rule.
  static const Map<String, bool> qualifications = <String, bool>{
    'Pursuing Bachelor\'s': true,
    'B.Tech / BE': true,
    'BA': true,
    'B.Sc': true,
    'B.Com': true,
    'BBA': true,
    'BCA': true,
    'LLB': true,
    'MBBS': true,
    'BDS': true,
    'B.Pharm': true,
    'B.Arch': true,
    'M.Tech / ME': true,
    'MA': true,
    'M.Sc': true,
    'M.Com': true,
    'MBA': true,
    'MCA': true,
    'LLM': true,
    'MD / MS': true,
    'PhD': true,
    'Diploma': false,
    'Higher Secondary': false,
    'Other': false,
  };

  static const List<String> professions = <String>[
    'Software Engineer / Developer',
    'Engineer',
    'Doctor',
    'Dentist',
    'Pharmacist',
    'Nurse / Healthcare',
    'Lawyer',
    'Chartered Accountant',
    'Finance / Banking',
    'Teacher / Lecturer',
    'Researcher / Scientist',
    'Civil Services',
    'Architect',
    'Designer',
    'Creative / Media',
    'Marketing / Sales',
    'HR / Human Resources',
    'Manager / Management',
    'Operations / Administration',
    'Product / Project Manager',
    'Consultant',
    'Business / Self-Employed',
    'Student',
    'Homemaker',
    'Other',
  ];

  static const List<String> incomeRanges = <String>[
    'Prefer not to say',
    'Up to ₹5 Lakh',
    '₹5–10 Lakh',
    '₹10–20 Lakh',
    '₹20–50 Lakh',
    '₹50 Lakh – ₹1 Crore',
    'Above ₹1 Crore',
  ];

  static List<String> get heights => <String>[
        for (int feet = 4; feet <= 6; feet++)
          for (int inch = 0; inch < 12; inch++)
            if (!(feet == 4 && inch < 6)) '$feet\'$inch"',
        '7\'0"',
      ];

  static const String otherUniversity = 'Not in the list (Other)';

  /// Universities the team added or hid from the admin website, without a
  /// new app. Set from `config/universities` by [useUniversityChanges].
  static List<({String name, String code, String group})> addedUniversities =
      const <({String name, String code, String group})>[];
  static Set<String> hiddenUniversities = const <String>{};

  /// Takes the team's changes, from the `config/universities` document.
  static void useUniversityChanges(Map<String, dynamic>? d) {
    addedUniversities = <({String name, String code, String group})>[
      for (final Object? u in (d?['added'] as List?) ?? const <Object?>[])
        if (u is Map && u['name'] is String && u['code'] is String)
          (name: u['name'] as String, code: u['code'] as String, group: u['group'] as String? ?? 'More universities'),
    ];
    hiddenUniversities = <String>{
      for (final Object? h in (d?['hidden'] as List?) ?? const <Object?>[]) if (h is String) h.toLowerCase(),
    };
  }

  /// The list members pick from: the app's own, less what the team hid, plus
  /// what it added, in their groups.
  static Map<String, List<String>> get universityGroups {
    final Map<String, List<String>> out = <String, List<String>>{
      for (final MapEntry<String, List<String>> g in universities.entries)
        g.key: g.value.where((String u) => !hiddenUniversities.contains(u.toLowerCase())).toList(),
    };
    for (final ({String name, String code, String group}) u in addedUniversities) {
      if (hiddenUniversities.contains(u.name.toLowerCase())) continue;
      final List<String> group = out.putIfAbsent(u.group, () => <String>[]);
      if (!group.any((String x) => x.toLowerCase() == u.name.toLowerCase())) group.add(u.name);
    }
    out.removeWhere((String _, List<String> v) => v.isEmpty);
    return out;
  }

  /// India's in groups, the two most common first; then other countries.
  static const Map<String, List<String>> universities = <String, List<String>>{
    'Central universities': <String>[
      'Aligarh Muslim University',
      'Jamia Millia Islamia',
      'Jawaharlal Nehru University',
      'Delhi University',
      'Banaras Hindu University',
      'University of Hyderabad',
      'Maulana Azad National Urdu University',
      'University of Allahabad',
      'Pondicherry University',
      'Visva-Bharati University',
      'Tezpur University',
      'Assam University',
      'North-Eastern Hill University',
      'Manipur University',
      'Mizoram University',
      'Nagaland University',
      'Tripura University',
      'Rajiv Gandhi University',
      'Sikkim University',
      'Central University of Kashmir',
      'Central University of Jammu',
      'Central University of Punjab',
      'Central University of Haryana',
      'Central University of Rajasthan',
      'Central University of Gujarat',
      'Central University of South Bihar',
      'Mahatma Gandhi Central University, Motihari',
      'Central University of Jharkhand',
      'Central University of Odisha',
      'Central University of Karnataka',
      'Central University of Kerala',
      'Central University of Tamil Nadu',
      'Central University of Andhra Pradesh',
      'Central University of Himachal Pradesh',
      'Guru Ghasidas Vishwavidyalaya',
      'Dr. Harisingh Gour University',
      'Indira Gandhi National Tribal University',
      'HNB Garhwal University',
      'Babasaheb Bhimrao Ambedkar University',
      'English and Foreign Languages University',
      'Indira Gandhi National Open University',
      'Dr. Rajendra Prasad Central Agricultural University',
      'South Asian University',
    ],
    'IITs': <String>[
      'IIT Bombay',
      'IIT Delhi',
      'IIT Kanpur',
      'IIT Kharagpur',
      'IIT Madras',
      'IIT Roorkee',
      'IIT Guwahati',
      'IIT Hyderabad',
      'IIT Indore',
      'IIT BHU Varanasi',
      'IIT (ISM) Dhanbad',
      'IIT Bhubaneswar',
      'IIT Gandhinagar',
      'IIT Jodhpur',
      'IIT Patna',
      'IIT Ropar',
      'IIT Mandi',
      'IIT Palakkad',
      'IIT Tirupati',
      'IIT Bhilai',
      'IIT Dharwad',
      'IIT Jammu',
      'IIT Goa',
    ],
    'NITs': <String>[
      'NIT Trichy',
      'NIT Surathkal (Karnataka)',
      'NIT Warangal',
      'NIT Calicut',
      'NIT Rourkela',
      'MNNIT Allahabad',
      'VNIT Nagpur',
      'SVNIT Surat',
      'MNIT Jaipur',
      'MANIT Bhopal',
      'NIT Delhi',
      'NIT Durgapur',
      'NIT Jamshedpur',
      'NIT Kurukshetra',
      'NIT Jalandhar',
      'NIT Hamirpur',
      'NIT Patna',
      'NIT Raipur',
      'NIT Silchar',
      'NIT Srinagar',
      'NIT Agartala',
      'NIT Andhra Pradesh',
      'NIT Arunachal Pradesh',
      'NIT Goa',
      'NIT Manipur',
      'NIT Meghalaya',
      'NIT Mizoram',
      'NIT Nagaland',
      'NIT Puducherry',
      'NIT Sikkim',
      'NIT Uttarakhand',
    ],
    'IIMs': <String>[
      'IIM Ahmedabad',
      'IIM Bangalore',
      'IIM Calcutta',
      'IIM Lucknow',
      'IIM Indore',
      'IIM Kozhikode',
      'IIM Shillong',
      'IIM Rohtak',
      'IIM Ranchi',
      'IIM Raipur',
      'IIM Tiruchirappalli',
      'IIM Kashipur',
      'IIM Udaipur',
      'IIM Nagpur',
      'IIM Visakhapatnam',
      'IIM Bodh Gaya',
      'IIM Amritsar',
      'IIM Sambalpur',
      'IIM Sirmaur',
      'IIM Jammu',
      'IIM Mumbai',
    ],
    'IIITs': <String>[
      'IIIT Hyderabad',
      'IIIT Delhi',
      'IIIT Bangalore',
      'IIIT Allahabad',
      'ABV-IIITM Gwalior',
      'IIITDM Jabalpur',
      'IIITDM Kancheepuram',
      'IIIT Guwahati',
      'IIIT Lucknow',
      'IIIT Kota',
      'IIIT Pune',
      'IIIT Vadodara',
      'IIIT Sri City',
      'IIIT Nagpur',
      'IIIT Dharwad',
      'IIIT Kalyani',
      'IIIT Bhopal',
      'IIIT Bhagalpur',
      'IIIT Ranchi',
      'IIIT Sonepat',
      'IIIT Una',
      'IIIT Kottayam',
      'IIIT Manipur',
      'IIIT Surat',
      'IIIT Agartala',
      'IIIT Raichur',
      'IIIT Tiruchirappalli',
      'IIIT Bhubaneswar',
    ],
    'Science and research': <String>[
      'IISc Bangalore',
      'IISER Pune',
      'IISER Kolkata',
      'IISER Mohali',
      'IISER Bhopal',
      'IISER Thiruvananthapuram',
      'IISER Tirupati',
      'IISER Berhampur',
      'Indian Statistical Institute',
      'Tata Institute of Social Sciences',
    ],
    'Medical': <String>[
      'AIIMS New Delhi',
      'AIIMS Bhopal',
      'AIIMS Bhubaneswar',
      'AIIMS Jodhpur',
      'AIIMS Patna',
      'AIIMS Raipur',
      'AIIMS Rishikesh',
      'AIIMS Mangalagiri',
      'AIIMS Nagpur',
      'AIIMS Rae Bareli',
      'AIIMS Gorakhpur',
      'AIIMS Bathinda',
      'AIIMS Bibinagar',
      'AIIMS Bilaspur',
      'AIIMS Deoghar',
      'AIIMS Guwahati',
      'AIIMS Kalyani',
      'AIIMS Rajkot',
      'AIIMS Jammu',
      'AIIMS Madurai',
      'PGIMER Chandigarh',
      'JIPMER Puducherry',
      'Christian Medical College Vellore',
      'Armed Forces Medical College',
      'Maulana Azad Medical College',
      'King George\'s Medical University',
      'Lady Hardinge Medical College',
      'Vardhman Mahavir Medical College',
      'Seth GS Medical College',
      'Madras Medical College',
    ],
    'Law': <String>[
      'NLSIU Bangalore',
      'NALSAR Hyderabad',
      'National Law University Delhi',
      'WBNUJS Kolkata',
      'National Law University Jodhpur',
      'Gujarat National Law University',
    ],
    'Engineering and technology': <String>[
      'BITS Pilani',
      'Delhi Technological University',
      'Netaji Subhas University of Technology',
      'IIEST Shibpur',
      'BIT Mesra',
      'Institute of Chemical Technology Mumbai',
      'COEP Technological University',
      'VJTI Mumbai',
      'Punjab Engineering College',
      'Thapar Institute of Engineering and Technology',
      'Anna University',
      'Jadavpur University',
      'Dr. A.P.J. Abdul Kalam Technical University',
      'School of Planning and Architecture Delhi',
    ],
    'Management and design': <String>[
      'XLRI Jamshedpur',
      'Indian Institute of Foreign Trade',
      'National Institute of Design',
      'NIFT Delhi',
    ],
    'State universities': <String>[
      'Mumbai University',
      'Pune University',
      'Calcutta University',
      'Lucknow University',
      'Osmania University',
      'Patna University',
      'Panjab University',
      'University of Kashmir',
      'University of Jammu',
      'University of Rajasthan',
      'Gujarat University',
      'University of Madras',
      'University of Mysore',
      'Bangalore University',
      'University of Kerala',
      'University of Calicut',
      'Cochin University of Science and Technology',
      'Andhra University',
      'Gauhati University',
      'Utkal University',
      'Ranchi University',
      'Chaudhary Charan Singh University',
      'Kurukshetra University',
      'Maharshi Dayanand University',
      'Guru Nanak Dev University',
      'Aliah University',
      'Guru Gobind Singh Indraprastha University',
    ],
    'Private and deemed universities': <String>[
      'Hamdard University',
      'Integral University',
      'Amity University',
      'VIT Vellore',
      'Manipal Academy of Higher Education',
      'SRM Institute of Science and Technology',
      'Amrita Vishwa Vidyapeetham',
      'Kalinga Institute of Industrial Technology',
      'Shiv Nadar University',
      'Ashoka University',
      'Christ University',
      'Symbiosis International University',
      'NMIMS Mumbai',
      'Lovely Professional University',
      'Chandigarh University',
      'B.S. Abdur Rahman Crescent Institute',
      'O.P. Jindal Global University',
    ],
    'United States': <String>[
      'Harvard University',
      'Massachusetts Institute of Technology',
      'New York University',
      'Stanford University',
      'University of Michigan',
      'Yale University',
    ],
    'United Kingdom': <String>[
      'Imperial College London',
      'King\'s College London',
      'University of Cambridge',
      'University of Manchester',
      'University of Oxford',
    ],
    'United Arab Emirates': <String>[
      'American University of Sharjah',
      'Khalifa University',
      'University of Dubai',
    ],
    'Canada': <String>[
      'McGill University',
      'University of British Columbia',
      'University of Toronto',
    ],
    'Pakistan': <String>[
      'Aga Khan University',
      'LUMS',
      'NUST',
      'University of Karachi',
    ],
  };

  /// "West Champaran" for Bettiah, Bihar; null when the district has the
  /// town's own name, or for a place outside India.
  static String? districtOf(String region, String city) => indiaDistricts['$region|$city'];

  /// Country → region → cities.
  static const Map<String, Map<String, List<String>>> locations =
      <String, Map<String, List<String>>>{
    'India': indiaCities,
    'United Arab Emirates': <String, List<String>>{
      'Abu Dhabi': <String>['Abu Dhabi', 'Al Ain'],
      'Dubai': <String>['Dubai'],
      'Sharjah': <String>['Sharjah'],
    },
    'Saudi Arabia': <String, List<String>>{
      'Eastern Province': <String>['Dammam', 'Al Khobar'],
      'Makkah': <String>['Jeddah', 'Makkah'],
      'Riyadh': <String>['Riyadh'],
    },
    'Pakistan': <String, List<String>>{
      'Punjab': <String>['Lahore', 'Rawalpindi'],
      'Sindh': <String>['Karachi'],
      'Islamabad': <String>['Islamabad'],
    },
    'United Kingdom': <String, List<String>>{
      'England': <String>['London', 'Birmingham', 'Manchester', 'Leeds', 'Bradford'],
      'Scotland': <String>['Glasgow', 'Edinburgh'],
    },
    'United States': <String, List<String>>{
      'California': <String>['Los Angeles', 'San Francisco', 'San Jose'],
      'New York': <String>['New York'],
      'New Jersey': <String>['Jersey City'],
      'Texas': <String>['Houston', 'Dallas', 'Austin'],
      'Illinois': <String>['Chicago'],
      'Michigan': <String>['Detroit'],
    },
    'Canada': <String, List<String>>{
      'Ontario': <String>['Toronto', 'Ottawa', 'Mississauga'],
      'Quebec': <String>['Montreal'],
      'British Columbia': <String>['Vancouver'],
      'Alberta': <String>['Calgary', 'Edmonton'],
    },
  };

  static const Map<String, String> countryCodes = <String, String>{
    '+91': 'IN',
    '+971': 'AE',
    '+966': 'SA',
    '+92': 'PK',
    '+44': 'UK',
    '+1': 'US',
  };
}
