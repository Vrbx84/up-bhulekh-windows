/// Hindi-safe Khatauni PDF generator for Windows Desktop.
///
/// Renders each page via Flutter's Canvas + TextPainter (DirectWrite / Nirmala UI)
/// at 2x DPI into PNG bytes, then embeds those pages in a pure-Dart `pdf` document.
/// This guarantees 100% accurate Devanagari matra/conjunct shaping in every viewer
/// without relying on native printing plugins.
///
/// Provides BOTH formats from Android Vrbx84/up-bhulekh:
///  1. Easy Combined Owner PDF (A4 portrait, Bigha/Acre conversions)
///  2. Official Portal-Format Single Khata PDF (A4 landscape, columns 1-19 summary)
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/utils/windows_files.dart';

class _CanvasPager {
  final double pageW;
  final double pageH;
  final double scale;
  final double margin;
  final double bottomLimit;
  final List<Uint8List> pages = [];

  ui.PictureRecorder? _recorder;
  Canvas? _canvas;
  double y = 0;

  _CanvasPager({
    required this.pageW,
    required this.pageH,
    this.scale = 2.0,
    this.margin = 34,
    double bottomPad = 36,
  }) : bottomLimit = pageH - bottomPad {
    _startPage();
  }

  double get contentW => pageW - 2 * margin;

  void _startPage() {
    _recorder = ui.PictureRecorder();
    _canvas = Canvas(_recorder!);
    _canvas!.scale(scale, scale);
    _canvas!.drawRect(
      Rect.fromLTWH(0, 0, pageW, pageH),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    y = margin;
  }

  Future<void> _finishCurrentPage() async {
    final rec = _recorder;
    if (rec == null) return;
    final picture = rec.endRecording();
    final image = await picture.toImage(
      (pageW * scale).round(),
      (pageH * scale).round(),
    );
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData != null) {
      pages.add(byteData.buffer.asUint8List());
    }
    picture.dispose();
    image.dispose();
    _recorder = null;
    _canvas = null;
  }

  Future<void> ensureSpace(double needed) async {
    if (y + needed > bottomLimit && y > margin + 10) {
      await _finishCurrentPage();
      _startPage();
    }
  }

  Canvas get canvas => _canvas!;

  TextPainter layoutText(
    String text, {
    double size = 11,
    Color color = const Color(0xFF1F2937),
    FontWeight weight = FontWeight.normal,
    double? maxWidth,
    TextAlign align = TextAlign.left,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          color: color,
          fontWeight: weight,
          height: 1.32,
          fontFamily: 'Nirmala UI',
        ),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth ?? contentW);
    return tp;
  }

  Future<void> drawTextBlock(
    String text, {
    double size = 11,
    Color color = const Color(0xFF1F2937),
    FontWeight weight = FontWeight.normal,
    TextAlign align = TextAlign.left,
    double spaceAfter = 4,
    double? indent,
  }) async {
    final x = margin + (indent ?? 0);
    final w = contentW - (indent ?? 0);
    final tp = layoutText(text, size: size, color: color, weight: weight, maxWidth: w, align: align);
    await ensureSpace(tp.height + spaceAfter);
    double dx = x;
    if (align == TextAlign.center) dx = margin + (contentW - tp.width) / 2;
    if (align == TextAlign.right) dx = margin + contentW - tp.width;
    tp.paint(canvas, Offset(dx, y));
    y += tp.height + spaceAfter;
  }

  Future<void> drawBox(
    List<String> lines, {
    Color bg = const Color(0xFFEFF6FF),
    Color border = const Color(0xFF93C5FD),
    Color textColor = const Color(0xFF1E293B),
    double size = 10.5,
    FontWeight weight = FontWeight.normal,
    double spaceAfter = 10,
  }) async {
    const pad = 10.0;
    final painters = lines
        .map((l) => layoutText(l, size: size, color: textColor, weight: weight, maxWidth: contentW - pad * 2))
        .toList();
    double h = pad * 2;
    for (final tp in painters) {
      h += tp.height + 2;
    }
    await ensureSpace(h + spaceAfter);
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(margin, y, contentW, h),
      const Radius.circular(6),
    );
    canvas.drawRRect(rect, Paint()..color = bg);
    canvas.drawRRect(
      rect,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
    double cy = y + pad;
    for (final tp in painters) {
      tp.paint(canvas, Offset(margin + pad, cy));
      cy += tp.height + 2;
    }
    y += h + spaceAfter;
  }

  Future<void> drawTableRow(
    List<String> cells,
    List<double> widths, {
    Color bg = const Color(0xFFFFFFFF),
    Color border = const Color(0xFF94A3B8),
    Color textColor = const Color(0xFF1F2937),
    double size = 9.2,
    FontWeight weight = FontWeight.normal,
    bool repeatCheck = true,
  }) async {
    const padX = 5.0;
    const padY = 5.0;
    final painters = <TextPainter>[];
    double maxH = 0;
    for (int i = 0; i < cells.length; i++) {
      final tp = layoutText(
        cells[i],
        size: size,
        color: textColor,
        weight: weight,
        maxWidth: widths[i] - padX * 2,
      );
      painters.add(tp);
      if (tp.height > maxH) maxH = tp.height;
    }
    final rowH = maxH + padY * 2;
    if (repeatCheck) await ensureSpace(rowH);
    double x = margin;
    final bgPaint = Paint()..color = bg;
    final borderPaint = Paint()
      ..color = border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6;
    for (int i = 0; i < cells.length; i++) {
      final r = Rect.fromLTWH(x, y, widths[i], rowH);
      canvas.drawRect(r, bgPaint);
      canvas.drawRect(r, borderPaint);
      painters[i].paint(canvas, Offset(x + padX, y + padY));
      x += widths[i];
    }
    y += rowH;
  }

  Future<Uint8List> buildPdf({required bool landscape}) async {
    await _finishCurrentPage();
    final pdf = pw.Document();
    final format = landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4;
    for (final pngBytes in pages) {
      final img = pw.MemoryImage(pngBytes);
      pdf.addPage(
        pw.Page(
          pageFormat: format,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Center(
            child: pw.Image(img, fit: pw.BoxFit.contain),
          ),
        ),
      );
    }
    return pdf.save();
  }
}

class KhatauniPdf {
  KhatauniPdf._();

  static String _cleanFilePart(String s) {
    final cleaned = s
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '-');
    return cleaned.length > 55 ? cleaned.substring(0, 55) : cleaned;
  }

  static String _timestamp() {
    final now = DateTime.now();
    final dd = now.day.toString().padLeft(2, '0');
    final mm = now.month.toString().padLeft(2, '0');
    final yy = now.year;
    final hh = now.hour.toString().padLeft(2, '0');
    final min = now.minute.toString().padLeft(2, '0');
    return '$dd-$mm-$yy $hh:$min';
  }

  /// Generates & saves the Easy Combined Owner PDF (A4 portrait) to Downloads.
  static Future<File> saveEasyOwnerPdf({
    required District district,
    required Tehsil tehsil,
    required Village village,
    required String fasli,
    required Owner owner,
    required List<RecordRow> records,
    required Map<String, RorDetail> details,
  }) async {
    final pager = _CanvasPager(pageW: 595, pageH: 842, margin: 36);
    await pager.drawTextBlock(
      'उद्धरण खतौनी — सरल सारांश (अप्रमाणित प्रति)',
      size: 15,
      color: const Color(0xFF1565C0),
      weight: FontWeight.bold,
      align: TextAlign.center,
      spaceAfter: 2,
    );
    await pager.drawTextBlock(
      'दिनांक: ${_timestamp()}',
      size: 8.5,
      color: const Color(0xFF64748B),
      align: TextAlign.right,
      spaceAfter: 8,
    );
    await pager.drawBox([
      'खातेदार: ${owner.name}${owner.father.isNotEmpty ? "   |   पिता/पति: ${owner.father}" : ""}',
      'ग्राम: ${village.hindi} (${village.code})   |   तहसील: ${tehsil.hindi}   |   जनपद: ${district.hindi}',
      'फसली वर्ष: ${fasli.isEmpty ? "-" : fasli}   |   कुल रिकॉर्ड: ${records.length}',
    ], bg: const Color(0xFFE3F2FD), border: const Color(0xFF64B5F6), size: 10);

    final widths = [34.0, 74.0, 76.0, 82.0, 82.0, 82.0, 93.0];
    await pager.drawTableRow(
      ['क्र.', 'खाता सं.', 'गाटा/खसरा', 'क्षेत्रफल (हे.)', 'बीघा (लगभग)', 'एकड़ (लगभग)', 'यूनिक कोड'],
      widths,
      bg: const Color(0xFF1565C0),
      border: const Color(0xFF0D47A1),
      textColor: Colors.white,
      size: 8.5,
      weight: FontWeight.bold,
    );

    double totalHa = 0;
    for (int i = 0; i < records.length; i++) {
      final r = records[i];
      final detail = details['${r.khata}|${r.uniqueCode}'];
      final ha = double.tryParse(r.area.trim()) ?? detail?.totalAreaHectare ?? 0;
      totalHa += ha;
      final bigha = AreaConverter.hectareToBigha(ha);
      final acre = AreaConverter.hectareToAcre(ha);
      await pager.drawTableRow(
        [
          '${i + 1}',
          r.khata,
          r.khasra,
          ha > 0 ? ha.toStringAsFixed(4) : r.area,
          ha > 0 ? bigha.toStringAsFixed(3) : '-',
          ha > 0 ? acre.toStringAsFixed(3) : '-',
          r.uniqueCode,
        ],
        widths,
        bg: i.isEven ? Colors.white : const Color(0xFFF8FAFC),
        size: 8.3,
      );
    }

    await pager.drawBox(
      [
        'कुल क्षेत्रफल: ${totalHa.toStringAsFixed(6)} हेक्टेयर  |  लगभग ${AreaConverter.hectareToBigha(totalHa).toStringAsFixed(3)} बीघा  |  लगभग ${AreaConverter.hectareToAcre(totalHa).toStringAsFixed(3)} एकड़',
      ],
      bg: const Color(0xFFE8F5E9),
      border: const Color(0xFF66BB6A),
      textColor: const Color(0xFF1B5E20),
      size: 10,
      weight: FontWeight.bold,
    );

    // Remarks & orders per khata
    final allRemarks = <String>[];
    details.forEach((k, d) {
      for (final rem in d.remarks) {
        allRemarks.add('[खाता ${d.khata}] $rem');
      }
    });
    if (allRemarks.isNotEmpty) {
      await pager.drawTextBlock(
        'आदेश / अभ्युक्ति:',
        size: 11,
        color: const Color(0xFF0F172A),
        weight: FontWeight.bold,
        spaceAfter: 3,
      );
      for (final rem in allRemarks) {
        await pager.drawTextBlock('• $rem', size: 8.8, color: const Color(0xFF334155), spaceAfter: 2);
      }
    }

    await pager.drawBox(
      [
        'नोट: यह अप्रमाणित प्रति (केवल जानकारी के लिए) है। कोर्ट, बैंक या सरकारी कार्य के लिए तहसील / CSC से प्रमाणित प्रति लें।',
      ],
      bg: const Color(0xFFFFF8E1),
      border: const Color(0xFFFFCA28),
      textColor: const Color(0xFF5D4037),
      size: 8.5,
      spaceAfter: 0,
    );

    final bytes = await pager.buildPdf(landscape: false);
    final dir = await getSafeDownloadsDir();
    final vPart = _cleanFilePart(village.english.isNotEmpty ? village.english : village.hindi);
    final oPart = _cleanFilePart(owner.name.isNotEmpty ? owner.name : 'khatedaar');
    final file = File(p.join(dir.path, 'Khatauni-$vPart-$oPart.pdf'));
    await file.writeAsBytes(bytes);
    return file;
  }

  /// Generates & saves the Official Portal-Format Single Khata PDF (A4 landscape).
  static Future<File> saveOriginalKhataPdf({
    required District district,
    required Tehsil tehsil,
    required Village village,
    required String fasli,
    required RecordRow record,
    required RorDetail detail,
  }) async {
    final pager = _CanvasPager(pageW: 842, pageH: 595, margin: 26, bottomPad: 28);
    await pager.drawTextBlock(
      'उद्धरण खतौनी (अप्रमाणित प्रति) — मूल प्रारूप',
      size: 14,
      color: const Color(0xFF111827),
      weight: FontWeight.bold,
      align: TextAlign.center,
      spaceAfter: 2,
    );
    await pager.drawTextBlock(
      'दिनांक: ${_timestamp()}',
      size: 8.2,
      color: const Color(0xFF64748B),
      align: TextAlign.right,
      spaceAfter: 6,
    );
    await pager.drawBox(
      [
        'ग्राम: ${village.hindi}   |   ग्राम कोड: ${village.code}   |   परगना: ${village.pargana}   |   तहसील: ${tehsil.hindi}   |   जनपद: ${district.hindi}   |   फसली: ${fasli.isEmpty ? "-" : fasli}',
        'खाता संख्या: ${detail.khata}   |   यूनीक कोड: ${detail.uniqueCode}   |   भूमि श्रेणी: ${detail.landTypes.isEmpty ? "-" : detail.landTypes.join(", ")}   |   देय भू-राजस्व: ${detail.revenuePayable.isEmpty ? "-" : "₹${detail.revenuePayable}"}',
      ],
      bg: const Color(0xFFE8F0FE),
      border: const Color(0xFF90CAF9),
      size: 8.8,
      spaceAfter: 8,
    );

    final ownerText = detail.owners.isEmpty
        ? '-'
        : detail.owners
            .map((o) =>
                '${o.name} / ${o.father}${o.address.isNotEmpty ? " (${o.address})" : ""}${o.caste.isNotEmpty ? " [${o.caste}]" : ""}')
            .join('\n');
    final hissaText = detail.owners.isEmpty
        ? '-'
        : detail.owners
            .map((o) => '${o.share.isEmpty ? "-" : o.share} / ${o.hissa.isEmpty ? "-" : "${o.hissa} हे."}')
            .join('\n');
    final khasraText = detail.khasraDetails.isEmpty
        ? record.khasra
        : detail.khasraDetails
            .map((k) => '${k.khasra}${k.year.isNotEmpty ? " (${k.year})" : ""}')
            .join('\n');
    final areaText = detail.khasraDetails.isEmpty
        ? record.area
        : detail.khasraDetails.map((k) => k.area).join('\n');
    final startText = detail.commencement.isEmpty
        ? '-'
        : detail.commencement
            .map((c) => '${c.designation} ${c.orderNo} ${c.orderDate} ${c.transferDesc}'.trim())
            .join('\n');
    final removedText = detail.mutationRemoved.isEmpty
        ? '-'
        : detail.mutationRemoved
            .map((m) => '${m.name}/${m.father} (${m.hissa}) [${m.orderNo}]')
            .join('\n');
    final addedText = detail.mutationAdded.isEmpty
        ? '-'
        : detail.mutationAdded
            .map((m) => '${m.name}/${m.father} (${m.hissa}) [${m.orderNo}]')
            .join('\n');

    final widths = [62.0, 175.0, 95.0, 58.0, 80.0, 105.0, 105.0, 110.0];
    await pager.drawTableRow(
      [
        '(1) गाटा / वर्ष',
        '(2) खातेदार / पिता / पता',
        '(3) खातेदारी प्रारम्भ विवरण',
        '(6) क्षेत्रफल (हे.)',
        '(7-8) अंश / हिस्सा',
        '(11-13) खारिज नाम',
        '(14-16) दर्ज नाम',
        '(9) भू-राजस्व व श्रेणी',
      ],
      widths,
      bg: const Color(0xFFE8F0FE),
      border: const Color(0xFF64748B),
      textColor: const Color(0xFF0F172A),
      size: 7.8,
      weight: FontWeight.bold,
    );

    await pager.drawTableRow(
      [
        khasraText,
        ownerText,
        startText,
        areaText,
        hissaText,
        removedText,
        addedText,
        '₹${detail.revenuePayable.isEmpty ? "-" : detail.revenuePayable}\nकुल: ${detail.totalAreaHectare.toStringAsFixed(6)} हे.',
      ],
      widths,
      size: 7.6,
    );

    final extraRows = <String>[];
    if (detail.pendingCaseTexts.isNotEmpty) {
      extraRows.add('(17) विचाराधीन वाद: ${detail.pendingCaseTexts.join(" | ")}');
    }
    if (detail.chargeTexts.isNotEmpty) {
      extraRows.add('(18.1) बंधक / भार: ${detail.chargeTexts.join(" | ")}');
    }
    if (detail.dechargeTexts.isNotEmpty) {
      extraRows.add('(18.2) बंधक-मुक्त: ${detail.dechargeTexts.join(" | ")}');
    }
    if (detail.abhyukti.isNotEmpty) {
      extraRows.add('(19) अभ्युक्ति: ${detail.abhyukti.join(" | ")}');
    }
    if (detail.oldOrders.isNotEmpty) {
      extraRows.add('पूर्व आदेश: ${detail.oldOrders.join(" | ")}');
    }
    if (extraRows.isNotEmpty) {
      await pager.drawTextBlock('', spaceAfter: 6);
      await pager.drawBox(
        extraRows,
        bg: const Color(0xFFF8FAFC),
        border: const Color(0xFF94A3B8),
        size: 8.0,
        spaceAfter: 8,
      );
    }

    await pager.drawBox(
      [
        'अप्रमाणित प्रति: यह केवल जानकारी हेतु है। न्यायालय / बैंक / सरकारी कार्य हेतु प्रमाणित प्रति तहसील या CSC से प्राप्त करें।',
      ],
      bg: const Color(0xFFEEEEEE),
      border: const Color(0xFF9E9E9E),
      textColor: const Color(0xFF424242),
      size: 8.0,
      spaceAfter: 0,
    );

    final bytes = await pager.buildPdf(landscape: true);
    final dir = await getSafeDownloadsDir();
    final vPart = _cleanFilePart(village.english.isNotEmpty ? village.english : village.hindi);
    final kPart = _cleanFilePart(detail.khata);
    final file = File(p.join(dir.path, 'Khatauni-$vPart-Khata$kPart-original.pdf'));
    await file.writeAsBytes(bytes);
    return file;
  }
}
