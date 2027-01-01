import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nikah_app/config/app_config.dart';
import 'package:nikah_app/widgets/status_gate.dart';

void main() {
  late StreamController<AppStatus> status;

  setUp(() => status = StreamController<AppStatus>());
  // Not awaited: a controller nobody listened to never finishes closing.
  tearDown(() {
    unawaited(status.close());
  });

  Future<void> open(WidgetTester tester, {int build = 9}) async {
    await tester.pumpWidget(MaterialApp(
      home: StatusGate(status: status.stream, build: build, child: const Text('the app')),
    ));
  }

  testWidgets('shows the app until the team asks for something', (WidgetTester tester) async {
    await open(tester);
    status.add(const AppStatus());
    await tester.pump();
    expect(find.text('the app'), findsOneWidget);
    expect(find.byKey(const Key('update_required')), findsNothing);
    expect(find.byKey(const Key('maintenance')), findsNothing);
  });

  testWidgets('an old build must update; the current one carries on', (WidgetTester tester) async {
    await open(tester, build: 9);
    status.add(const AppStatus(minAppBuild: 10));
    await tester.pump();
    expect(find.byKey(const Key('update_required')), findsOneWidget);
    expect(find.byKey(const Key('update_now')), findsOneWidget);

    status.add(const AppStatus(minAppBuild: 9));
    await tester.pump();
    expect(find.byKey(const Key('update_required')), findsNothing);
  });

  testWidgets('maintenance covers the app and lifts when it ends; an update comes first', (WidgetTester tester) async {
    await open(tester);
    status.add(const AppStatus(maintenance: true));
    await tester.pump();
    expect(find.byKey(const Key('maintenance')), findsOneWidget);

    status.add(const AppStatus(maintenance: true, minAppBuild: 50));
    await tester.pump();
    expect(find.byKey(const Key('update_required')), findsOneWidget);
    expect(find.byKey(const Key('maintenance')), findsNothing);

    status.add(const AppStatus());
    await tester.pump();
    expect(find.byKey(const Key('update_required')), findsNothing);
    expect(find.text('the app'), findsOneWidget);
  });

  testWidgets('a broken or missing status never locks members out', (WidgetTester tester) async {
    await open(tester);
    status.addError(StateError('offline'));
    await tester.pump();
    expect(find.byKey(const Key('maintenance')), findsNothing);
    expect(AppStatus.fromMap(null).needsUpdate(1), isFalse);
    expect(AppStatus.fromMap(<String, dynamic>{'minAppBuild': 3, 'maintenance': true}).maintenance, isTrue);
  });

  test('the build number matches pubspec.yaml', () {
    final String version = File('pubspec.yaml').readAsLinesSync().firstWhere((String l) => l.startsWith('version:'));
    expect(int.parse(version.split('+').last.trim()), AppConfig.build);
    expect(version.replaceFirst('version:', '').trim(), AppConfig.version, reason: 'shown in Settings and About');
  });
}
