import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A university from the app's list, found in a profile's free-text
/// "university" line, with the short form its badge shows.
class University {
  const University(this.name, this.code);

  final String name;
  final String code;

  /// Logo files, by university name. A university listed here shows its logo;
  /// any other shows a crest with its initials. To add one, put the file in
  /// assets/universities/, list the folder in pubspec.yaml and add a line.
  static const Map<String, String> logos = <String, String>{};

  /// Short forms for every university in OptionLists.universities.
  static const Map<String, String> codes = <String, String>{
    'Aligarh Muslim University': 'AMU',
    'Jamia Millia Islamia': 'JMI',
    'AIIMS': 'AIIMS',
    'Amity University': 'AMITY',
    'Anna University': 'ANNA',
    'Banaras Hindu University': 'BHU',
    'BITS Pilani': 'BITS',
    'Calcutta University': 'CU',
    'Delhi University': 'DU',
    'Guru Gobind Singh Indraprastha University': 'IPU',
    'Hamdard University': 'JH',
    'IISc Bangalore': 'IISc',
    'IIM Ahmedabad': 'IIM A',
    'IIM Bangalore': 'IIM B',
    'IIM Calcutta': 'IIM C',
    'IIT Bombay': 'IIT B',
    'IIT Delhi': 'IIT D',
    'IIT Kanpur': 'IIT K',
    'IIT Kharagpur': 'IIT KGP',
    'IIT Madras': 'IIT M',
    'Integral University': 'IUL',
    'Jadavpur University': 'JU',
    'Jawaharlal Nehru University': 'JNU',
    'Lucknow University': 'LU',
    'Maulana Azad National Urdu University': 'MANUU',
    'Mumbai University': 'MU',
    'NIT Srinagar': 'NIT SGR',
    'NIT Trichy': 'NIT T',
    'Osmania University': 'OU',
    'Pune University': 'SPPU',
    'University of Hyderabad': 'UoH',
    'VIT Vellore': 'VIT',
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

  /// The first listed university named in [text], in the order written.
  /// Free text that names none of them gets no badge.
  static University? find(String text) {
    final String lower = text.toLowerCase();
    University? best;
    int at = -1;
    codes.forEach((String name, String code) {
      final int i = lower.indexOf(name.toLowerCase());
      if (i >= 0 && (at < 0 || i < at)) {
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
    final String? logo = University.logos[u.name];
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
                      child: Image.asset(logo, fit: BoxFit.contain),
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
