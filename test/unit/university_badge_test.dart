import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nikah_app/data/option_lists.dart';
import 'package:nikah_app/widgets/university_badge.dart';

void main() {
  test('every listed university has a short form for its badge', () {
    for (final String name in OptionLists.universities.values.expand((List<String> l) => l)) {
      expect(University.codes[name], isNotNull, reason: name);
    }
  });

  test('finds the university in a free-text line, the first one written', () {
    expect(University.find('Aligarh Muslim University')?.code, 'AMU');
    expect(University.find('MBBS — Jamia Millia Islamia, Delhi University')?.code, 'JMI');
    expect(University.find('M.Sc. Computer Science • Imperial College London')?.code, 'IMPERIAL');
    expect(University.find('iit delhi')?.code, 'IIT D');
    expect(University.find('MBBS, AIIMS Patna')?.code, 'AIIMS P', reason: 'the longer name wins');
    expect(University.find('AIIMS')?.code, 'AIIMS', reason: 'the old single entry still has a badge');
    expect(University.find('B.Tech, IIIT Delhi')?.code, 'IIIT D', reason: 'not IIT Delhi');
    expect(University.find('NIT Surathkal (Karnataka)')?.code, 'NITK');
  });

  test('a university not in the list gets no badge', () {
    expect(University.find('MArch, Manchester School of Architecture'), isNull);
    expect(University.find(''), isNull);
  });

  test('India has every IIT, NIT and IIM', () {
    int count(String group) => OptionLists.universities[group]!.length;
    expect(count('IITs'), 23);
    expect(count('NITs'), 31);
    expect(count('IIMs'), 21);
  });

  test('a logo file is found by its badge code', () {
    addTearDown(() => University.useLogoFiles(const <String>[]));
    expect(University.logoName('IIT B'), 'IIT_B');
    expect(University.logoName('U of T'), 'U_of_T');
    expect(University.logoName('IIT (ISM)'), 'IIT_ISM_');
    University.useLogoFiles(const <String>['assets/universities/IIT_B.png', 'assets/universities/AMU.webp', 'assets/brand/x.png']);
    expect(University.find('IIT Bombay')!.logo, 'assets/universities/IIT_B.png');
    expect(University.find('Aligarh Muslim University')!.logo, 'assets/universities/AMU.webp');
    expect(University.find('IIT Delhi')!.logo, isNull, reason: 'no file, so the crest');
  });

  testWidgets('the badge shows the logo when there is one, else the crest', (WidgetTester tester) async {
    addTearDown(() => University.useLogoFiles(const <String>[]));
    University.useLogoFiles(const <String>['assets/universities/IIT_B.png']);
    await tester.pumpWidget(const MaterialApp(
      home: Column(children: <Widget>[
        UniversityBadge(university: 'B.Tech, IIT Bombay'),
        UniversityBadge(university: 'IIT Delhi'),
      ]),
    ));
    final Image logo = tester.widget<Image>(find.byType(Image));
    expect((logo.image as AssetImage).assetName, 'assets/universities/IIT_B.png');
    expect(find.text('IIT D'), findsOneWidget, reason: 'IIT Delhi has no file yet');
  });
}
