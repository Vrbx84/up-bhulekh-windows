/// Generates crisp A4 Hindi Application PDFs using bundled Noto Serif Devanagari fonts.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:up_bhulekh_windows/utils/windows_files.dart';

class DraftPdfExporter {
  DraftPdfExporter._();

  static Future<File> saveHindiDraftPdf({
    required String title,
    required String bodyText,
  }) async {
    final regData = await rootBundle.load('assets/fonts/NotoSerifDevanagari-Regular.ttf');
    final boldData = await rootBundle.load('assets/fonts/NotoSerifDevanagari-Bold.ttf');
    final regularFont = pw.Font.ttf(regData);
    final boldFont = pw.Font.ttf(boldData);

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(42),
        build: (_) => [
          pw.Text(
            title,
            style: pw.TextStyle(
              font: boldFont,
              fontSize: 15,
              color: PdfColors.black,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Divider(thickness: 1.0, color: PdfColors.grey700),
          pw.SizedBox(height: 14),
          pw.Text(
            bodyText,
            style: pw.TextStyle(
              font: regularFont,
              fontSize: 12.2,
              lineSpacing: 5,
              color: PdfColors.black,
            ),
          ),
          pw.SizedBox(height: 24),
          pw.Divider(thickness: 0.5, color: PdfColors.grey500),
          pw.SizedBox(height: 4),
          pw.Text(
            'UP Info Hub (Windows) द्वारा जनित ड्राफ़्ट • कृपया जमा करने से पहले विवरण व संलग्नक जांच लें।',
            style: pw.TextStyle(
              font: regularFont,
              fontSize: 8.5,
              color: PdfColors.grey700,
            ),
          ),
        ],
      ),
    );

    final dir = await getSafeDownloadsDir();
    final safeName = title
        .replaceAll(RegExp(r'[^\p{L}\p{N}_-]+', unicode: true), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final file = File(p.join(dir.path, 'Draft_${safeName}_$stamp.pdf'));
    await file.writeAsBytes(await doc.save(), flush: true);
    return file;
  }
}
