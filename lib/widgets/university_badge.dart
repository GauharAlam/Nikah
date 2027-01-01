import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/option_lists.dart';
import '../theme/app_theme.dart';

/// A university from the app's list, found in a profile's free-text
/// "university" line, with the short form its badge shows.
class University {
  const University(this.name, this.code);

  final String name;
  final String code;

  /// Where logo files go. A file named after the badge code, with anything
  /// but letters and digits as "_", is that university's logo: IIT_B.png for
  /// "IIT B", U_of_T.png for "U of T". PNG, WebP or JPEG. No code change is
  /// needed for a new one; without a file the badge shows a crest instead.
  /// See docs/UNIVERSITY_LOGOS.md.
  static const String logoFolder = 'assets/universities/';
  static const List<String> _logoTypes = <String>['png', 'webp', 'jpg'];
  static Set<String> _logoFiles = <String>{};

  /// The file name, without its type, that holds [code]'s logo.
  static String logoName(String code) => code.replaceAll(RegExp('[^A-Za-z0-9]+'), '_');

  /// Reads which logo files the app was built with. Called once at start.
  static Future<void> loadLogos([AssetBundle? bundle]) async {
    try {
      final AssetManifest manifest = await AssetManifest.loadFromAssetBundle(bundle ?? rootBundle);
      useLogoFiles(manifest.listAssets());
    } on Object {
      // No logos is fine: every badge shows its crest.
    }
  }

  /// Sets the logo files directly. For [loadLogos] and tests.
  static void useLogoFiles(Iterable<String> assets) {
    _logoFiles = assets.where((String a) => a.startsWith(logoFolder)).toSet();
  }

  /// This university's logo file, when the app has one.
  String? get logo {
    final String base = '$logoFolder${logoName(code)}';
    for (final String type in _logoTypes) {
      if (_logoFiles.contains('$base.$type')) return '$base.$type';
    }
    return null;
  }

  /// Short forms for every university in OptionLists.universities.
  static const Map<String, String> codes = <String, String>{
    // An older list had one AIIMS; profiles may still name it so.
    'AIIMS': 'AIIMS',
    'Aligarh Muslim University': 'AMU',
    'Jamia Millia Islamia': 'JMI',
    'Jawaharlal Nehru University': 'JNU',
    'Delhi University': 'DU',
    'Banaras Hindu University': 'BHU',
    'University of Hyderabad': 'UoH',
    'Maulana Azad National Urdu University': 'MANUU',
    'University of Allahabad': 'AU',
    'Pondicherry University': 'PU',
    'Visva-Bharati University': 'VBU',
    'Tezpur University': 'TU',
    'Assam University': 'AUS',
    'North-Eastern Hill University': 'NEHU',
    'Manipur University': 'MU IMP',
    'Mizoram University': 'MZU',
    'Nagaland University': 'NU',
    'Tripura University': 'TRU',
    'Rajiv Gandhi University': 'RGU',
    'Sikkim University': 'SU',
    'Central University of Kashmir': 'CUK',
    'Central University of Jammu': 'CUJ',
    'Central University of Punjab': 'CUPB',
    'Central University of Haryana': 'CUH',
    'Central University of Rajasthan': 'CURAJ',
    'Central University of Gujarat': 'CUG',
    'Central University of South Bihar': 'CUSB',
    'Mahatma Gandhi Central University, Motihari': 'MGCU',
    'Central University of Jharkhand': 'CUJ JH',
    'Central University of Odisha': 'CUO',
    'Central University of Karnataka': 'CUKA',
    'Central University of Kerala': 'CUKE',
    'Central University of Tamil Nadu': 'CUTN',
    'Central University of Andhra Pradesh': 'CUAP',
    'Central University of Himachal Pradesh': 'CUHP',
    'Guru Ghasidas Vishwavidyalaya': 'GGV',
    'Dr. Harisingh Gour University': 'DHSGU',
    'Indira Gandhi National Tribal University': 'IGNTU',
    'HNB Garhwal University': 'HNBGU',
    'Babasaheb Bhimrao Ambedkar University': 'BBAU',
    'English and Foreign Languages University': 'EFLU',
    'Indira Gandhi National Open University': 'IGNOU',
    'Dr. Rajendra Prasad Central Agricultural University': 'RPCAU',
    'South Asian University': 'SAU',
    'IIT Bombay': 'IIT B',
    'IIT Delhi': 'IIT D',
    'IIT Kanpur': 'IIT K',
    'IIT Kharagpur': 'IIT KGP',
    'IIT Madras': 'IIT M',
    'IIT Roorkee': 'IIT R',
    'IIT Guwahati': 'IIT G',
    'IIT Hyderabad': 'IIT H',
    'IIT Indore': 'IIT I',
    'IIT BHU Varanasi': 'IIT BHU',
    'IIT (ISM) Dhanbad': 'IIT ISM',
    'IIT Bhubaneswar': 'IIT BBS',
    'IIT Gandhinagar': 'IIT GN',
    'IIT Jodhpur': 'IIT J',
    'IIT Patna': 'IIT P',
    'IIT Ropar': 'IIT RPR',
    'IIT Mandi': 'IIT MANDI',
    'IIT Palakkad': 'IIT PKD',
    'IIT Tirupati': 'IIT TP',
    'IIT Bhilai': 'IIT BH',
    'IIT Dharwad': 'IIT DH',
    'IIT Jammu': 'IIT JMU',
    'IIT Goa': 'IIT GOA',
    'NIT Trichy': 'NIT T',
    'NIT Surathkal (Karnataka)': 'NITK',
    'NIT Warangal': 'NIT W',
    'NIT Calicut': 'NIT C',
    'NIT Rourkela': 'NIT RKL',
    'MNNIT Allahabad': 'MNNIT',
    'VNIT Nagpur': 'VNIT',
    'SVNIT Surat': 'SVNIT',
    'MNIT Jaipur': 'MNIT',
    'MANIT Bhopal': 'MANIT',
    'NIT Delhi': 'NIT D',
    'NIT Durgapur': 'NIT DGP',
    'NIT Jamshedpur': 'NIT JSR',
    'NIT Kurukshetra': 'NIT KKR',
    'NIT Jalandhar': 'NIT J',
    'NIT Hamirpur': 'NIT H',
    'NIT Patna': 'NIT P',
    'NIT Raipur': 'NIT RPR',
    'NIT Silchar': 'NIT S',
    'NIT Srinagar': 'NIT SGR',
    'NIT Agartala': 'NIT AGT',
    'NIT Andhra Pradesh': 'NIT AP',
    'NIT Arunachal Pradesh': 'NIT ARP',
    'NIT Goa': 'NIT GOA',
    'NIT Manipur': 'NIT MN',
    'NIT Meghalaya': 'NIT MEG',
    'NIT Mizoram': 'NIT MZ',
    'NIT Nagaland': 'NIT NL',
    'NIT Puducherry': 'NIT PY',
    'NIT Sikkim': 'NIT SKM',
    'NIT Uttarakhand': 'NIT UK',
    'IIM Ahmedabad': 'IIM A',
    'IIM Bangalore': 'IIM B',
    'IIM Calcutta': 'IIM C',
    'IIM Lucknow': 'IIM L',
    'IIM Indore': 'IIM I',
    'IIM Kozhikode': 'IIM K',
    'IIM Shillong': 'IIM S',
    'IIM Rohtak': 'IIM R',
    'IIM Ranchi': 'IIM RAN',
    'IIM Raipur': 'IIM RPR',
    'IIM Tiruchirappalli': 'IIM T',
    'IIM Kashipur': 'IIM KPR',
    'IIM Udaipur': 'IIM U',
    'IIM Nagpur': 'IIM N',
    'IIM Visakhapatnam': 'IIM V',
    'IIM Bodh Gaya': 'IIM BG',
    'IIM Amritsar': 'IIM AMR',
    'IIM Sambalpur': 'IIM SBP',
    'IIM Sirmaur': 'IIM SIR',
    'IIM Jammu': 'IIM J',
    'IIM Mumbai': 'IIM MUM',
    'IIIT Hyderabad': 'IIIT H',
    'IIIT Delhi': 'IIIT D',
    'IIIT Bangalore': 'IIIT B',
    'IIIT Allahabad': 'IIIT A',
    'ABV-IIITM Gwalior': 'IIITM G',
    'IIITDM Jabalpur': 'IIITDM J',
    'IIITDM Kancheepuram': 'IIITDM K',
    'IIIT Guwahati': 'IIIT G',
    'IIIT Lucknow': 'IIIT L',
    'IIIT Kota': 'IIIT KOTA',
    'IIIT Pune': 'IIIT P',
    'IIIT Vadodara': 'IIIT V',
    'IIIT Sri City': 'IIIT SC',
    'IIIT Nagpur': 'IIIT N',
    'IIIT Dharwad': 'IIIT DWD',
    'IIIT Kalyani': 'IIIT K',
    'IIIT Bhopal': 'IIIT BPL',
    'IIIT Bhagalpur': 'IIIT BGP',
    'IIIT Ranchi': 'IIIT R',
    'IIIT Sonepat': 'IIIT SNP',
    'IIIT Una': 'IIIT UNA',
    'IIIT Kottayam': 'IIIT KTM',
    'IIIT Manipur': 'IIIT MN',
    'IIIT Surat': 'IIIT S',
    'IIIT Agartala': 'IIIT AGT',
    'IIIT Raichur': 'IIIT RCR',
    'IIIT Tiruchirappalli': 'IIIT T',
    'IIIT Bhubaneswar': 'IIIT BBS',
    'IISc Bangalore': 'IISc',
    'IISER Pune': 'IISER P',
    'IISER Kolkata': 'IISER K',
    'IISER Mohali': 'IISER M',
    'IISER Bhopal': 'IISER B',
    'IISER Thiruvananthapuram': 'IISER TVM',
    'IISER Tirupati': 'IISER T',
    'IISER Berhampur': 'IISER BPR',
    'Indian Statistical Institute': 'ISI',
    'Tata Institute of Social Sciences': 'TISS',
    'AIIMS New Delhi': 'AIIMS D',
    'AIIMS Bhopal': 'AIIMS BPL',
    'AIIMS Bhubaneswar': 'AIIMS BBS',
    'AIIMS Jodhpur': 'AIIMS J',
    'AIIMS Patna': 'AIIMS P',
    'AIIMS Raipur': 'AIIMS RPR',
    'AIIMS Rishikesh': 'AIIMS R',
    'AIIMS Mangalagiri': 'AIIMS MG',
    'AIIMS Nagpur': 'AIIMS N',
    'AIIMS Rae Bareli': 'AIIMS RBL',
    'AIIMS Gorakhpur': 'AIIMS GKP',
    'AIIMS Bathinda': 'AIIMS BTI',
    'AIIMS Bibinagar': 'AIIMS BBN',
    'AIIMS Bilaspur': 'AIIMS BLP',
    'AIIMS Deoghar': 'AIIMS DGH',
    'AIIMS Guwahati': 'AIIMS G',
    'AIIMS Kalyani': 'AIIMS K',
    'AIIMS Rajkot': 'AIIMS RJK',
    'AIIMS Jammu': 'AIIMS JMU',
    'AIIMS Madurai': 'AIIMS MDU',
    'PGIMER Chandigarh': 'PGI',
    'JIPMER Puducherry': 'JIPMER',
    'Christian Medical College Vellore': 'CMC',
    'Armed Forces Medical College': 'AFMC',
    'Maulana Azad Medical College': 'MAMC',
    'King George\'s Medical University': 'KGMU',
    'Lady Hardinge Medical College': 'LHMC',
    'Vardhman Mahavir Medical College': 'VMMC',
    'Seth GS Medical College': 'GSMC',
    'Madras Medical College': 'MMC',
    'NLSIU Bangalore': 'NLSIU',
    'NALSAR Hyderabad': 'NALSAR',
    'National Law University Delhi': 'NLU D',
    'WBNUJS Kolkata': 'NUJS',
    'National Law University Jodhpur': 'NLU J',
    'Gujarat National Law University': 'GNLU',
    'BITS Pilani': 'BITS',
    'Delhi Technological University': 'DTU',
    'Netaji Subhas University of Technology': 'NSUT',
    'IIEST Shibpur': 'IIEST',
    'BIT Mesra': 'BIT',
    'Institute of Chemical Technology Mumbai': 'ICT',
    'COEP Technological University': 'COEP',
    'VJTI Mumbai': 'VJTI',
    'Punjab Engineering College': 'PEC',
    'Thapar Institute of Engineering and Technology': 'TIET',
    'Anna University': 'ANNA',
    'Jadavpur University': 'JU',
    'Dr. A.P.J. Abdul Kalam Technical University': 'AKTU',
    'School of Planning and Architecture Delhi': 'SPA',
    'XLRI Jamshedpur': 'XLRI',
    'Indian Institute of Foreign Trade': 'IIFT',
    'National Institute of Design': 'NID',
    'NIFT Delhi': 'NIFT',
    'Mumbai University': 'MU',
    'Pune University': 'SPPU',
    'Calcutta University': 'CU',
    'Lucknow University': 'LU',
    'Osmania University': 'OU',
    'Patna University': 'PTU',
    'Panjab University': 'PU CHD',
    'University of Kashmir': 'KU',
    'University of Jammu': 'JU JMU',
    'University of Rajasthan': 'UOR',
    'Gujarat University': 'GU',
    'University of Madras': 'UNOM',
    'University of Mysore': 'UoM',
    'Bangalore University': 'BU',
    'University of Kerala': 'KU TVM',
    'University of Calicut': 'CU CLT',
    'Cochin University of Science and Technology': 'CUSAT',
    'Andhra University': 'ANDHRA',
    'Gauhati University': 'GAU',
    'Utkal University': 'UTKAL',
    'Ranchi University': 'RU',
    'Chaudhary Charan Singh University': 'CCSU',
    'Kurukshetra University': 'KUK',
    'Maharshi Dayanand University': 'MDU',
    'Guru Nanak Dev University': 'GNDU',
    'Aliah University': 'ALIAH',
    'Guru Gobind Singh Indraprastha University': 'IPU',
    'Hamdard University': 'JH',
    'Integral University': 'IUL',
    'Amity University': 'AMITY',
    'VIT Vellore': 'VIT',
    'Manipal Academy of Higher Education': 'MAHE',
    'SRM Institute of Science and Technology': 'SRM',
    'Amrita Vishwa Vidyapeetham': 'AMRITA',
    'Kalinga Institute of Industrial Technology': 'KIIT',
    'Shiv Nadar University': 'SNU',
    'Ashoka University': 'ASHOKA',
    'Christ University': 'CHRIST',
    'Symbiosis International University': 'SIU',
    'NMIMS Mumbai': 'NMIMS',
    'Lovely Professional University': 'LPU',
    'Chandigarh University': 'CHD U',
    'B.S. Abdur Rahman Crescent Institute': 'CRESCENT',
    'O.P. Jindal Global University': 'JGU',
    'Harvard University': 'HARVARD',
    'Massachusetts Institute of Technology': 'MIT',
    'New York University': 'NYU',
    'Stanford University': 'STANFORD',
    'University of Michigan': 'UMICH',
    'Yale University': 'YALE',
    'Imperial College London': 'IMPERIAL',
    'King\'s College London': 'KCL',
    'University of Cambridge': 'CAMBRIDGE',
    'University of Manchester': 'MANCHESTER',
    'University of Oxford': 'OXFORD',
    'American University of Sharjah': 'AUS',
    'Khalifa University': 'KU',
    'University of Dubai': 'UD',
    'McGill University': 'McGILL',
    'University of British Columbia': 'UBC',
    'University of Toronto': 'U of T',
    'Aga Khan University': 'AKU',
    'LUMS': 'LUMS',
    'NUST': 'NUST',
    'University of Karachi': 'UoK',
  };

  /// The first listed university named in [text], in the order written; of
  /// two starting there, the longer ("AIIMS Patna" over "AIIMS"). Free text
  /// that names none of them gets no badge.
  static University? find(String text) {
    final String lower = text.toLowerCase();
    University? best;
    int at = -1;
    final Map<String, String> all = <String, String>{
      ...codes,
      for (final ({String name, String code, String group}) u in OptionLists.addedUniversities) u.name: u.code,
    }..removeWhere((String name, String _) => OptionLists.hiddenUniversities.contains(name.toLowerCase()));
    all.forEach((String name, String code) {
      final int i = lower.indexOf(name.toLowerCase());
      if (i < 0) return;
      if (at < 0 || i < at || (i == at && name.length > best!.name.length)) {
        at = i;
        best = University(name, code);
      }
    });
    return best;
  }
}

/// A round seal for the profile's university: its logo when the app has one,
/// otherwise a crest with its initials. Shows nothing for an unknown one.
class UniversityBadge extends StatelessWidget {
  const UniversityBadge({super.key, required this.university, this.size = 46});

  /// The profile's "university" line, as written.
  final String university;
  final double size;

  @override
  Widget build(BuildContext context) {
    final University? u = University.find(university);
    if (u == null) return const SizedBox.shrink();
    final String? logo = u.logo;
    return Tooltip(
      message: u.name,
      child: Semantics(
        key: const Key('university_badge'),
        label: u.name,
        child: Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[AppTheme.gold, AppTheme.goldAccent],
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(color: AppTheme.night.withValues(alpha: 0.22), blurRadius: 10, offset: const Offset(0, 3)),
            ],
          ),
          child: ClipOval(
            child: ColoredBox(
              color: Colors.white,
              child: logo != null
                  ? Padding(
                      padding: EdgeInsets.all(size * 0.1),
                      child: Image.asset(
                        logo,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => _Crest(code: u.code, size: size),
                      ),
                    )
                  : _Crest(code: u.code, size: size),
            ),
          ),
        ),
      ),
    );
  }
}

/// A cap above the initials, in midnight, inside a thin inner ring.
class _Crest extends StatelessWidget {
  const _Crest({required this.code, required this.size});

  final String code;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppTheme.midnight.withValues(alpha: 0.18)),
      ),
      padding: EdgeInsets.symmetric(horizontal: size * 0.1),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(Icons.school_rounded, size: size * 0.26, color: AppTheme.goldAccent),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              code,
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: AppTheme.ts(size * 0.22, FontWeight.w800, color: AppTheme.midnight, height: 1.05),
            ),
          ),
        ],
      ),
    );
  }
}
