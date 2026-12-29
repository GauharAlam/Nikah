
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../l10n/app_strings.dart';
import '../models/ward_profile.dart';
import '../theme/app_theme.dart';

/// Builds a one-page biodata a member can send to families. No photo, and no
/// phone number unless the member chooses to add it.
class BiodataPdf {
  BiodataPdf._();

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

  static Future<pw.ThemeData?> _theme() async {
    try {
      return pw.ThemeData.withFont(
        base: pw.Font.ttf(await rootBundle.load('assets/fonts/PlusJakartaSans-Regular.ttf')),
        bold: pw.Font.ttf(await rootBundle.load('assets/fonts/PlusJakartaSans-Bold.ttf')),
      );
    } on Object {
      // Without the bundle the built-in font still prints plain Latin text.
      return null;
    }
  }

  static Future<Uint8List> build(
    WardProfile p, {
    required String appName,
    required String link,
    bool includePhone = false,
  }) async {
    final PdfColor brand = PdfColor.fromInt(AppTheme.brand.toARGB32());
    final pw.Document doc = pw.Document(title: localized('Biodata'), theme: await _theme());
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.Text(localized('Biodata'),
              style: pw.TextStyle(fontSize: 26, fontWeight: pw.FontWeight.bold, color: brand)),
          pw.SizedBox(height: 18),
          for (final (String label, String value) in rows(p, includePhone: includePhone))
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 9),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: <pw.Widget>[
                  pw.SizedBox(
                    width: 130,
                    child: pw.Text(localized(label), style: const pw.TextStyle(color: PdfColors.grey700)),
                  ),
                  // A picked option has a translation; a typed value is printed as typed.
                  pw.Expanded(child: pw.Text(_printable(localized(value)))),
                ],
              ),
            ),
          if (_printable(p.aboutMe).isNotEmpty) ...<pw.Widget>[
            pw.SizedBox(height: 12),
            pw.Text(localized('About'), style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: brand)),
            pw.SizedBox(height: 5),
            pw.Text(_printable(p.aboutMe)),
          ],
          pw.Spacer(),
          pw.Divider(color: PdfColors.grey400),
          pw.Text(
            '${_printable(trArgs('Made with {app}', <String, Object>{'app': appName}))}  |  $link',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
        ],
      ),
    ));
    return doc.save();
  }
}
