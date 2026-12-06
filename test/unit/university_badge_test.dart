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
  });

  test('a university not in the list gets no badge', () {
    expect(University.find('MArch, Manchester School of Architecture'), isNull);
    expect(University.find(''), isNull);
  });
}
