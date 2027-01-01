import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nikah_app/theme/app_theme.dart';

/// The colours of the app live in one class, [AppTheme]. A page that writes a
/// colour of its own would stay behind when the palette changes.
void main() {
  test('no file but the theme writes a colour code', () {
    // The logo of Google keeps the colours Google gave it.
    const Set<String> allowed = <String>{'lib/widgets/google_logo.dart'};
    // A code such as Color(0xFF…), or a named colour such as Colors.teal. White,
    // black and transparent are the same in every palette.
    final RegExp code = RegExp(
      r'0x[0-9A-Fa-f]{8}\b|\bColor\.from|\bColors\.(?!white|black|transparent)\w+|\bCupertinoColors\.',
    );

    final List<String> found = <String>[];
    for (final FileSystemEntity file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      if (file.path.startsWith('lib/theme/') || allowed.contains(file.path)) continue;
      final List<String> lines = file.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        if (code.hasMatch(lines[i])) found.add('${file.path}:${i + 1} ${lines[i].trim()}');
      }
    }
    expect(found, isEmpty, reason: 'Take a name from AppTheme instead of a colour code.');
  });

  test('no page repeats the background the theme already gives', () {
    final List<String> found = <String>[
      for (final FileSystemEntity file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart') && !file.path.startsWith('lib/theme/'))
          if (file.readAsStringSync().contains('backgroundColor: AppTheme.paper')) file.path,
    ];
    expect(found, isEmpty, reason: 'A Scaffold has this colour by itself.');
  });

  testWidgets('a page that names no colour is in the palette', (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: Column(
          children: <Widget>[
            FilledButton(onPressed: () {}, child: const Text('Filled')),
            ElevatedButton(onPressed: () {}, child: const Text('Elevated')),
            TextButton(onPressed: () {}, child: const Text('Text')),
          ],
        ),
      ),
    ));

    Color? behind(String label) => tester
        .widget<Material>(find.ancestor(of: find.text(label), matching: find.byType(Material)).first)
        .color;
    Color? wordsOf(String label) =>
        tester.renderObject<RenderParagraph>(find.text(label)).text.style?.color;

    expect(behind('Filled'), AppTheme.brand);
    expect(wordsOf('Filled'), Colors.white);
    expect(behind('Elevated'), AppTheme.brand);
    expect(wordsOf('Text'), AppTheme.brand);
    expect(
      Theme.of(tester.element(find.byType(Scaffold))).scaffoldBackgroundColor,
      AppTheme.paper,
    );
  });

  group('text is easy to read:', () {
    // 4.5 to 1 is the least for small text (WCAG AA).
    const Map<String, (Color, Color)> pairs = <String, (Color, Color)>{
      'white on brand': (Colors.white, AppTheme.brand),
      'white on brandBright': (Colors.white, AppTheme.brandBright),
      'white on night': (Colors.white, AppTheme.night),
      'white on midnight': (Colors.white, AppTheme.midnight),
      'white on rose': (Colors.white, AppTheme.rose),
      'gold on night': (AppTheme.gold, AppTheme.night),
      'gold on midnight': (AppTheme.gold, AppTheme.midnight),
      'goldInk on gold': (AppTheme.goldInk, AppTheme.gold),
      'goldInk on goldAccent': (AppTheme.goldInk, AppTheme.goldAccent),
      'goldDeep on gold': (AppTheme.goldDeep, AppTheme.gold),
      'goldDeep on ivoryWarm': (AppTheme.goldDeep, AppTheme.ivoryWarm),
      'brand on paper': (AppTheme.brand, AppTheme.paper),
      'brand on brandSoft': (AppTheme.brand, AppTheme.brandSoft),
      'rose on white': (AppTheme.rose, AppTheme.ivory),
      'rose on roseSoft': (AppTheme.rose, AppTheme.roseSoft),
      'ink on paper': (AppTheme.ink, AppTheme.paper),
      'slate500 on white': (AppTheme.slate500, AppTheme.ivory),
      'slate500 on paper': (AppTheme.slate500, AppTheme.paper),
      'slate700 on slate100': (AppTheme.slate700, AppTheme.slate100),
      'success on successBg': (AppTheme.success, AppTheme.successBg),
      'warningInk on warningBg': (AppTheme.warningInk, AppTheme.warningBg),
      'dangerInk on dangerBg': (AppTheme.dangerInk, AppTheme.dangerBg),
      'info on infoBg': (AppTheme.info, AppTheme.infoBg),
    };
    pairs.forEach((String name, (Color, Color) pair) {
      test(name, () => expect(_contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5)));
    });
  });

  test('Android, the web page and the logo script use the same colours', () {
    // These cannot read the class, so they are checked against it.
    void holds(String path, List<Color> colours) {
      final String text = File(path).readAsStringSync().toUpperCase();
      for (final Color colour in colours) {
        expect(text, contains(_hex(colour)), reason: '$path does not have ${_hex(colour)}');
      }
    }

    holds('android/app/src/main/res/values/colors.xml', <Color>[AppTheme.night, AppTheme.brand]);
    holds('android/app/src/main/res/drawable/ic_launcher_background.xml', AppTheme.brandWash.colors);
    holds('web/manifest.json', <Color>[AppTheme.paper, AppTheme.brand]);
    holds('tool/brand/render_brand.py', <Color>[
      ...AppTheme.brandWash.colors,
      AppTheme.brand,
      AppTheme.gold,
      AppTheme.goldAccent,
    ]);
  });
}

String _hex(Color colour) =>
    '#${(colour.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

double _contrast(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}
