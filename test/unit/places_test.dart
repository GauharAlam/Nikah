import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nikah_app/data/india_places.dart';
import 'package:nikah_app/data/option_lists.dart';
import 'package:nikah_app/widgets/picker_sheets.dart';

/// Every district in a state: the town's own name, or the one beside it.
Set<String> districtsOf(String state) => <String>{
      for (final String town in indiaCities[state]!) indiaDistricts['$state|$town'] ?? town,
    };

void main() {
  test('every state and union territory of India is listed', () {
    expect(indiaCities.length, 36);
    expect(OptionLists.locations['India'], same(indiaCities));
  });

  test('each state has all its districts', () {
    const Map<String, int> official = <String, int>{
      'Bihar': 38, 'Uttar Pradesh': 75, 'Madhya Pradesh': 55, 'Maharashtra': 36, 'Tamil Nadu': 38,
      'Rajasthan': 41, 'Karnataka': 31, 'West Bengal': 23, 'Andhra Pradesh': 26, 'Telangana': 33,
      'Gujarat': 34, 'Assam': 35, 'Odisha': 30, 'Chhattisgarh': 33, 'Jharkhand': 24, 'Punjab': 23,
      'Haryana': 22, 'Kerala': 14, 'Jammu & Kashmir': 20, 'Uttarakhand': 13, 'Himachal Pradesh': 12,
    };
    official.forEach((String state, int count) => expect(districtsOf(state).length, count, reason: state));
  });

  test('a town shows its district when the names differ', () {
    expect(OptionLists.districtOf('Bihar', 'Bettiah'), 'West Champaran');
    expect(OptionLists.districtOf('Bihar', 'Motihari'), 'East Champaran');
    expect(OptionLists.districtOf('Bihar', 'Patna'), isNull, reason: 'same name, nothing to add');
    expect(OptionLists.districtOf('Dubai', 'Dubai'), isNull);
  });

  test('every city a member could pick before is still there, spelled the same', () {
    const Map<String, List<String>> before = <String, List<String>>{
      'Andhra Pradesh': <String>['Visakhapatnam', 'Vijayawada', 'Kurnool'],
      'Assam': <String>['Guwahati', 'Silchar'],
      'Bihar': <String>['Patna', 'Gaya', 'Bettiah', 'Darbhanga', 'Muzaffarpur', 'Siwan'],
      'Delhi': <String>['Delhi', 'Okhla (Jamia Nagar)', 'Rohini', 'Dwarka'],
      'Gujarat': <String>['Ahmedabad', 'Surat', 'Vadodara'],
      'Haryana': <String>['Gurugram', 'Faridabad'],
      'Jammu & Kashmir': <String>['Srinagar', 'Jammu'],
      'Jharkhand': <String>['Ranchi', 'Jamshedpur', 'Dhanbad'],
      'Karnataka': <String>['Bengaluru', 'Mangaluru', 'Mysuru', 'Gulbarga'],
      'Kerala': <String>['Kochi', 'Kozhikode', 'Malappuram', 'Thiruvananthapuram'],
      'Madhya Pradesh': <String>['Bhopal', 'Indore'],
      'Maharashtra': <String>['Mumbai', 'Pune', 'Aurangabad', 'Nagpur', 'Malegaon'],
      'Rajasthan': <String>['Jaipur', 'Ajmer', 'Jodhpur'],
      'Tamil Nadu': <String>['Chennai', 'Coimbatore', 'Madurai'],
      'Telangana': <String>['Hyderabad'],
      'Uttar Pradesh': <String>['Aligarh', 'Lucknow', 'Noida', 'Ghaziabad', 'Kanpur', 'Meerut', 'Moradabad', 'Prayagraj', 'Rampur', 'Varanasi'],
      'Uttarakhand': <String>['Dehradun', 'Haridwar'],
      'West Bengal': <String>['Kolkata', 'Asansol', 'Murshidabad'],
    };
    before.forEach((String state, List<String> towns) {
      for (final String town in towns) {
        expect(indiaCities[state], contains(town), reason: '$town, $state');
      }
    });
  });

  test('no town is listed twice in a state, and every district note names a listed town', () {
    indiaCities.forEach((String state, List<String> towns) {
      expect(towns.toSet().length, towns.length, reason: state);
    });
    for (final String key in indiaDistricts.keys) {
      final List<String> parts = key.split('|');
      expect(indiaCities[parts[0]], contains(parts[1]), reason: key);
    }
  });

  testWidgets('a long list can be searched, by town or by district', (WidgetTester tester) async {
    String? picked;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (BuildContext context) => TextButton(
          onPressed: () async => picked = await showOptionSheet(
            context,
            title: 'City',
            options: indiaCities['Bihar']!,
            subtitleOf: (String town) => OptionLists.districtOf('Bihar', town),
          ),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('option_search')), 'champaran');
    await tester.pumpAndSettle();
    expect(find.text('Bettiah'), findsOneWidget);
    expect(find.text('Motihari'), findsOneWidget);
    expect(find.text('Patna'), findsNothing);
    await tester.tap(find.text('Bettiah'));
    await tester.pumpAndSettle();
    expect(picked, 'Bettiah');
  });
}
