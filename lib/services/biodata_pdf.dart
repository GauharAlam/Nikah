
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../l10n/app_strings.dart';
import '../models/ward_profile.dart';
import '../theme/app_theme.dart';

/// Builds the biodata a member can send to families: one page, or two when the
/// member wrote a lot. No photo, and no phone number unless the member chooses
/// to add it.
class BiodataPdf {
  BiodataPdf._();

  /// The groups on the page and the [rows] in each, for the left and the right
  /// column. Name, Interests and Contact have a place of their own.
  static const List<Map<String, List<String>>> groups = <Map<String, List<String>>>[
    <String, List<String>>{
      'Personal': <String>[
        'Age', 'Height', 'Marital status', 'Children', 'Marriage plans', 'Permanent address', 'Current address',
      ],
      'Religion': <String>['Sect', 'School of thought', 'Caste'],
    },
    <String, List<String>>{
      'Education and work': <String>['Education', 'University', 'Profession', 'Company'],
      'Family': <String>['Brothers', 'Sisters'],
      'Lifestyle': <String>['Smoking', 'Fitness'],
    },
  ];

  /// The rows printed, so what is shared can be tested without reading a PDF.
  static List<(String, String)> rows(WardProfile p, {required bool includePhone}) {
    final List<(String, String)> all = <(String, String)>[
      ('Name', p.displayName),
      ('Age', p.age?.toString() ?? ''),
      ('Height', p.height),
      ('Marital status', p.maritalStatus),
      ('Children', p.children),
      ('Permanent address', p.permanentAddress),
      if (!p.workSameAsHome) ('Current address', p.currentAddress),
      ('Education', p.qualification),
      ('University', p.almaMaters.join(', ')),
      ('Profession', p.profession),
      ('Company', p.company),
      ('Sect', p.sect == 'Prefer not to say' ? '' : p.sect),
      ('School of thought', p.madhab),
      ('Caste', p.showCaste && p.caste != 'Prefer not to say' ? p.caste : ''),
      ('Marriage plans', p.marriageReadiness),
      ('Brothers', p.brothers),
      ('Sisters', p.sisters),
      ('Interests', p.interests.join(', ')),
      ('Smoking', p.smoking),
      ('Fitness', p.fitness),
      if (includePhone) ('Contact', p.e164Phone),
    ];
    return all.where(((String, String) r) => r.$2.isNotEmpty).toList();
  }

  /// The bundled font covers Latin text, with accents, and common punctuation.
  /// It has no Devanagari or Arabic letters, and the PDF library cannot join
  /// those scripts correctly even with a font that has them, so such text is
  /// left out rather than printed as boxes.
  static String _printable(String text) =>
      text.replaceAll(RegExp(r'[^\x20-\x7E -ſ‐-‧₹]'), '').trim();

  /// A label or option in the app's language, where the font can print it.
  /// Hinglish prints as it is. Hindi falls back to English.
  static String localized(String english) {
    final String translated = tr(english);
    return _printable(translated) == translated ? translated : english;
  }

  static Future<Uint8List> build(
    WardProfile p, {
    required String appName,
    required String link,
    bool includePhone = false,
  }) async {
    final _Art art = await _Art.load();
    pw.Document draw(double gap) =>
        _BiodataPage(p, art: art, gap: gap, appName: appName, link: link, includePhone: includePhone).document();
    // A full profile moves closer together to stay on one page. What does not
    // fit even then goes on to a second page, with the normal space.
    for (final double gap in const <double>[1, .9, .8, .7]) {
      final pw.Document doc = draw(gap);
      if (doc.document.pdfPageList.pages.length == 1) return doc.save();
    }
    return draw(1).save();
  }
}

/// The fonts and pictures on the page.
class _Art {
  const _Art({
    required this.regular,
    required this.medium,
    required this.bold,
    required this.serif,
    this.bismillah,
    this.logo,
  });

  final pw.Font regular;
  final pw.Font medium;
  final pw.Font bold;
  final pw.Font serif;
  final String? bismillah;
  final pw.ImageProvider? logo;

  static Future<_Art> load() async {
    Future<pw.Font> font(String name) async => pw.Font.ttf(await rootBundle.load('assets/fonts/$name.ttf'));
    try {
      return _Art(
        regular: await font('PlusJakartaSans-Regular'),
        medium: await font('PlusJakartaSans-Medium'),
        bold: await font('PlusJakartaSans-Bold'),
        serif: await font('DMSerifDisplay-Regular'),
        bismillah: await rootBundle.loadString('assets/brand/bismillah.svg'),
        logo: pw.MemoryImage((await rootBundle.load('assets/brand/nikah-logo.png')).buffer.asUint8List()),
      );
    } on Object {
      // Without the bundle the built-in fonts still print plain Latin text.
      return _Art(
        regular: pw.Font.helvetica(),
        medium: pw.Font.helvetica(),
        bold: pw.Font.helveticaBold(),
        serif: pw.Font.timesBold(),
      );
    }
  }
}

PdfColor _ink(Color color) => PdfColor.fromInt(color.toARGB32());

/// Draws one biodata. [gap] makes every space between lines smaller or larger.
class _BiodataPage {
  _BiodataPage(
    this.p, {
    required this.art,
    required this.gap,
    required this.appName,
    required this.link,
    required this.includePhone,
  });

  final WardProfile p;
  final _Art art;
  final double gap;
  final String appName;
  final String link;
  final bool includePhone;

  static const double _side = 42;

  static final PdfColor _night = _ink(AppTheme.night);
  static final PdfColor _gold = _ink(AppTheme.gold);
  static final PdfColor _goldAccent = _ink(AppTheme.goldAccent);
  static final PdfColor _paper = _ink(AppTheme.ivory);

  /// What a member picked or typed, as the font can print it.
  static String _shown(String value) => BiodataPdf._printable(BiodataPdf.localized(value));

  late final Map<String, String> _values = <String, String>{
    for (final (String label, String value) in BiodataPdf.rows(p, includePhone: includePhone))
      if (_shown(value).isNotEmpty) label: _shown(value),
  };

  pw.TextStyle _text(pw.Font font, double size, Color color, {double? lineSpacing}) =>
      pw.TextStyle(font: font, fontSize: size, color: _ink(color), lineSpacing: lineSpacing);

  /// The serif has no letter for a few rare accents; those come from the other font.
  pw.TextStyle _heading(double size, Color color) => pw.TextStyle(
      font: art.serif, fontFallback: <pw.Font>[art.bold], fontSize: size, color: _ink(color), wordSpacing: 1);

  pw.Document document() {
    final pw.Document doc = pw.Document(
      title: BiodataPdf.localized('Biodata'),
      theme: pw.ThemeData(
        defaultTextStyle: pw.TextStyle.defaultStyle().copyWith(
          font: art.regular,
          fontNormal: art.regular,
          fontBold: art.bold,
          // The space in Plus Jakarta Sans is narrow, and "I try" reads as "Itry".
          wordSpacing: 1.3,
        ),
      ),
    );
    final String about =
        p.aboutMe.split('\n').map(BiodataPdf._printable).where((String line) => line.isNotEmpty).join('\n');
    final List<String> interests = p.interests.map(_shown).where((String i) => i.isNotEmpty).toList();

    doc.addPage(pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        // White of its own, or a viewer with a dark background shows dark words on black.
        buildBackground: (_) => pw.FullPage(ignoreMargins: true, child: pw.Container(color: _paper)),
      ),
      header: (pw.Context context) => pw.SizedBox(height: context.pageNumber > 1 ? _side : 0),
      footer: (_) => _inset(_footer()),
      build: (_) => <pw.Widget>[
        _top(),
        pw.SizedBox(height: 16 * gap),
        _inset(pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: <pw.Widget>[
            pw.Expanded(child: _column(BiodataPdf.groups.first)),
            pw.SizedBox(width: 26),
            pw.Expanded(child: _column(BiodataPdf.groups.last)),
          ],
        )),
        if (about.isNotEmpty) ...<pw.Widget>[
          // Never the title alone at the end of a page.
          pw.NewPage(freeSpace: 80),
          _inset(_title('About')),
          _inset(pw.Text(
            about,
            overflow: pw.TextOverflow.span,
            style: _text(art.regular, 11.5, AppTheme.ink, lineSpacing: 4),
          )),
          pw.SizedBox(height: 16 * gap),
        ],
        if (interests.isNotEmpty) pw.Inseparable(child: _inset(_interests(interests))),
        if (_values.containsKey('Contact')) pw.Inseparable(child: _inset(_contact())),
      ],
    ));
    return doc;
  }

  pw.Widget _inset(pw.Widget child) =>
      pw.Padding(padding: const pw.EdgeInsets.symmetric(horizontal: _side), child: child);

  /// The dark panel: Bismillah, the name, and the work and city under it.
  pw.Widget _top() {
    final String typed = BiodataPdf._printable(p.displayName);
    final String name = typed.isEmpty ? BiodataPdf.localized('Biodata') : typed;
    final List<String> under = <String>[
      for (final String s in <String>[p.profession, p.workSameAsHome ? p.city : p.workCity])
        if (_shown(s).isNotEmpty) _shown(s),
    ];
    return pw.Stack(
      alignment: pw.Alignment.bottomCenter,
      children: <pw.Widget>[
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 11),
          child: pw.CustomPaint(
            painter: _stars,
            child: pw.Container(
              width: double.infinity,
              padding: pw.EdgeInsets.symmetric(horizontal: 60, vertical: 32 * gap),
              decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _goldAccent, width: 2))),
              child: pw.Column(children: <pw.Widget>[
                if (art.bismillah case final String svg) ...<pw.Widget>[
                  pw.SvgImage(svg: svg, width: 236, height: 33, colorFilter: _gold),
                  pw.SizedBox(height: 22 * gap),
                ],
                pw.Text(
                  name,
                  textAlign: pw.TextAlign.center,
                  style: _heading(
                    switch (name.length) { > 30 => 24, > 20 => 34, _ => 42 },
                    AppTheme.ivory,
                  ),
                ),
                if (under.isNotEmpty) ...<pw.Widget>[
                  pw.SizedBox(height: 9 * gap),
                  pw.Wrap(
                    alignment: pw.WrapAlignment.center,
                    crossAxisAlignment: pw.WrapCrossAlignment.center,
                    spacing: 9,
                    runSpacing: 3,
                    children: <pw.Widget>[
                      for (int i = 0; i < under.length; i++) ...<pw.Widget>[
                        if (i > 0) _star(6, <(double, PdfColor)>[(3, _gold)]),
                        pw.Text(under[i],
                            textAlign: pw.TextAlign.center, style: _text(art.medium, 13, AppTheme.mist)),
                      ],
                    ],
                  ),
                ],
              ]),
            ),
          ),
        ),
        _star(24, <(double, PdfColor)>[(16, _paper), (11, _goldAccent), (5, _night)]),
      ],
    );
  }

  pw.Widget _title(String label) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.Text(BiodataPdf.localized(label), style: _heading(17, AppTheme.brand)),
          pw.SizedBox(height: 5),
          pw.Container(height: 1, color: _goldAccent),
          pw.SizedBox(height: 9 * gap),
        ],
      );

  pw.Widget _column(Map<String, List<String>> groups) => pw.Column(
        children: <pw.Widget>[
          for (final MapEntry<String, List<String>> group in groups.entries)
            if (group.value.any(_values.containsKey)) ...<pw.Widget>[
              _title(group.key),
              for (final String label in group.value)
                if (_values[label] case final String value) _row(label, value),
              pw.SizedBox(height: 12 * gap),
            ],
        ],
      );

  pw.Widget _row(String label, String value) => pw.Padding(
        padding: pw.EdgeInsets.only(bottom: 7.5 * gap),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: <pw.Widget>[
            pw.Container(
              width: 105,
              padding: const pw.EdgeInsets.only(top: .9, right: 6),
              child: pw.Text(BiodataPdf.localized(label), style: _text(art.regular, 10.5, AppTheme.slate500)),
            ),
            pw.Expanded(
              child: pw.Text(value, style: _text(art.medium, 11.5, AppTheme.ink, lineSpacing: 1.5)),
            ),
          ],
        ),
      );

  pw.Widget _interests(List<String> interests) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          _title('Interests'),
          pw.Wrap(
            spacing: 7,
            runSpacing: 7,
            children: <pw.Widget>[
              for (final String interest in interests)
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                  decoration: pw.BoxDecoration(
                    color: _ink(AppTheme.brandSoft),
                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(10)),
                  ),
                  child: pw.Text(interest, style: _text(art.medium, 10.5, AppTheme.brand)),
                ),
            ],
          ),
          pw.SizedBox(height: 16 * gap),
        ],
      );

  pw.Widget _contact() {
    final String digits = p.phone.replaceAll(RegExp(r'[^0-9]'), '');
    final String number = digits.length == 10
        ? '${p.phoneCode} ${digits.substring(0, 5)} ${digits.substring(5)}'
        : '${p.phoneCode} $digits';
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      decoration: pw.BoxDecoration(
        color: _ink(AppTheme.ivoryWarm),
        border: pw.Border.all(color: _goldAccent, width: .8),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(9)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: <pw.Widget>[
          pw.Text(BiodataPdf.localized('Contact'), style: _heading(15, AppTheme.brand)),
          pw.Text(number, style: _text(art.bold, 14, AppTheme.night)),
        ],
      ),
    );
  }

  pw.Widget _footer() => pw.Container(
        margin: const pw.EdgeInsets.only(top: 10),
        padding: const pw.EdgeInsets.only(top: 10, bottom: 24),
        decoration: pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _ink(AppTheme.slate200)))),
        child: pw.Row(
          children: <pw.Widget>[
            if (art.logo case final pw.ImageProvider logo) ...<pw.Widget>[
              pw.Container(
                width: 20,
                height: 20,
                padding: const pw.EdgeInsets.all(3.5),
                decoration: pw.BoxDecoration(
                  color: _night,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
                ),
                child: pw.Image(logo),
              ),
              pw.SizedBox(width: 8),
            ],
            pw.Text(
              BiodataPdf.localized('Made with {app}').replaceAll('{app}', appName),
              style: _text(art.medium, 10, AppTheme.ink),
            ),
            pw.Spacer(),
            pw.UrlLink(
              destination: link,
              child: pw.Text(
                link.replaceFirst(RegExp('^https?://'), ''),
                style: _text(art.medium, 10, AppTheme.brand),
              ),
            ),
          ],
        ),
      );

  /// Stars on top of each other, each with its radius and colour.
  static pw.Widget _star(double size, List<(double, PdfColor)> layers) => pw.CustomPaint(
        size: PdfPoint(size, size),
        painter: (PdfGraphics canvas, PdfPoint box) {
          for (final (double radius, PdfColor color) in layers) {
            canvas.setFillColor(color);
            _starPath(canvas, box.x / 2, box.y / 2, radius);
            canvas.fillPath();
          }
        },
      );

  /// An eight-pointed star: two squares, one turned by 45 degrees.
  static void _starPath(PdfGraphics canvas, double x, double y, double radius) {
    final double inner = radius * math.cos(math.pi / 4) / math.cos(math.pi / 8);
    for (int i = 0; i < 16; i++) {
      final double angle = i * math.pi / 8;
      final double reach = i.isEven ? radius : inner;
      final double px = x + reach * math.cos(angle);
      final double py = y + reach * math.sin(angle);
      i == 0 ? canvas.moveTo(px, py) : canvas.lineTo(px, py);
    }
    canvas.closePath();
  }

  /// Dark teal with star tiles: clear at the two sides, gone behind the words.
  static void _stars(PdfGraphics canvas, PdfPoint box) {
    canvas
      ..saveContext()
      ..drawRect(0, 0, box.x, box.y)
      ..clipPath()
      ..setFillColor(_night)
      ..drawRect(0, 0, box.x, box.y)
      ..fillPath()
      ..setLineWidth(.7);
    const double radius = 17;
    final double middle = box.x / 2;
    final int columns = (middle / (2 * radius)).ceil();
    for (int c = -columns; c <= columns; c++) {
      final double x = middle + c * 2 * radius;
      final double out = (((x - middle).abs() / middle - .3) / .7).clamp(0, 1).toDouble();
      final double strength = math.pow(out, 1.9) * .5;
      if (strength < .01) continue;
      canvas.setStrokeColor(_ink(Color.lerp(AppTheme.night, AppTheme.goldAccent, strength)!));
      for (double y = box.y; y > -2 * radius; y -= 2 * radius) {
        _starPath(canvas, x, y, radius);
        canvas.strokePath();
        _starPath(canvas, x, y, radius * .42);
        canvas.strokePath();
      }
    }
    canvas.restoreContext();
  }
}
