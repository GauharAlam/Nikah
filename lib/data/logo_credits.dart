// Where each university logo in assets/universities/ came from. Listed in
// About → Logo credits. CC BY and CC BY-SA require it; public-domain files are
// listed too, so every logo has a source. See docs/UNIVERSITY_LOGOS.md.

class LogoCredit {
  const LogoCredit(this.university, this.author, this.licence, this.source);

  final String university;
  final String author;
  final String licence;
  final String source;
}

const List<LogoCredit> logoCredits = <LogoCredit>[
  LogoCredit('Aligarh Muslim University', 'Aligarh Muslim University', 'Public domain',
      'https://commons.wikimedia.org/wiki/File:ALMU-logo.jpg'),
  LogoCredit('Jawaharlal Nehru University', 'Jawaharlal Nehru University', 'Public domain',
      'https://commons.wikimedia.org/wiki/File:Jawaharlal_Nehru_University_Logo_vectorized.svg'),
  LogoCredit('University of Delhi', 'Pt. Lachmi Dhar Kalla', 'Public domain',
      'https://commons.wikimedia.org/wiki/File:Delhi_University%27s_official_logo.png'),
  LogoCredit('Visva-Bharati University', 'Jayantanth', 'CC BY-SA 3.0',
      'https://commons.wikimedia.org/wiki/File:Biswabharati_logo.svg'),
  LogoCredit('IIT Madras', 'Indian Institute of Technology Madras', 'CC BY-SA 4.0',
      'https://commons.wikimedia.org/wiki/File:IIT_Madras_Logo_(Black_and_White).svg'),
  LogoCredit('AIIMS New Delhi', 'Kulbhushan Jhadav', 'Public domain',
      'https://commons.wikimedia.org/wiki/File:AIIMS_New_Delhi.png'),
  LogoCredit('IIEST Shibpur', 'Kulbhushan Jhadav', 'Public domain',
      'https://commons.wikimedia.org/wiki/File:Indian_Institute_of_Engineering_Science_and_Technology,_Shibpur_Logo.png'),
  LogoCredit('University of Calcutta', 'Jayantanth', 'CC BY-SA 3.0',
      'https://commons.wikimedia.org/wiki/File:Calcutta_University_Logo.svg'),
  LogoCredit('Yale University', 'Yale University', 'Public domain',
      'https://commons.wikimedia.org/wiki/File:Yale_University_Shield_1.svg'),
];
