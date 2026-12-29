/// Hindi-safe Khatauni PDF generator for Windows Desktop.
///
/// Renders each page via Flutter's Canvas + TextPainter (DirectWrite / Nirmala UI)
/// at 2x DPI into PNG bytes, then embeds those pages in a pure-Dart `pdf` document.
/// This guarantees 100% accurate Devanagari matra/conjunct shaping in every viewer
/// without relying on native printing plugins.
///
/// Provides BOTH formats from Android Vrbx84/up-bhulekh:
///  1. Easy Combined Owner PDF (A4 portrait, Bigha/Acre conversions)
///  2. Official Portal-Format Single Khata PDF (A4 landscape, exact 1:1 port of
///     Android OriginalKhatauniPdf.kt with all 19 official columns, diagonal
///     watermark, mutation table, sections 17-19, page numbers & NIC footer)
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/utils/windows_files.dart';

class _Seg {
  final String text;
  final Color color;
  final bool bold;
  final bool underline;

  const _Seg(
    this.text, {
    this.color = const Color(0xFF212121),
    this.bold = false,
    this.underline = false,
  });

  _Seg copyWith({Color? color, bool? bold, bool? underline}) => _Seg(
        text,
        color: color ?? this.color,
        bold: bold ?? this.bold,
        underline: underline ?? this.underline,
      );
}

typedef _StyledLine = List<_Seg>;
typedef _StyledCell = List<_StyledLine>;

_StyledLine _sLine(String text, {bool bold = false, Color color = const Color(0xFF212121)}) =>
    [_Seg(text, color: color, bold: bold)];

class _CanvasPager {
  final double pageW;
  final double pageH;
  final double scale;
  final double margin;
  final double bottomLimit;
  final bool watermark;
  final bool showPageNumbers;
  final List<Uint8List> pages = [];
  int _pageNumber = 1;

  ui.PictureRecorder? _recorder;
  Canvas? _canvas;
  double y = 0;

  static const _dark = Color(0xFF212121);
  static const _grey = Color(0xFF616161);
  static const _border = Color(0xFF787878);
  static const _headerBg = Color(0xFFE8F0FE);
  static const _footerBg = Color(0xFFEEEEEE);

  _CanvasPager({
    required this.pageW,
    required this.pageH,
    this.scale = 2.0,
    this.margin = 34,
    double bottomPad = 36,
    this.watermark = false,
    this.showPageNumbers = false,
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
    if (watermark) {
      final tp = TextPainter(
        text: const TextSpan(
          text: 'अप्रमाणित प्रति',
          style: TextStyle(
            fontSize: 64,
            fontWeight: FontWeight.bold,
            color: Color.fromARGB(30, 110, 110, 110),
            fontFamily: 'Nirmala UI',
            fontFamilyFallback: ['NotoSansDevanagari'],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      _canvas!.save();
      _canvas!.translate(pageW / 2, pageH / 2);
      _canvas!.rotate(-28 * 3.141592653589793 / 180.0);
      tp.paint(_canvas!, Offset(-tp.width / 2, -tp.height / 2));
      _canvas!.restore();
    }
    y = margin;
  }

  Future<void> _finishCurrentPage() async {
    final rec = _recorder;
    if (rec == null) return;
    if (showPageNumbers) {
      final tp = layoutText('पृष्ठ $_pageNumber', size: 8.5, color: _grey, maxWidth: contentW);
      tp.paint(_canvas!, Offset(pageW - margin - tp.width, pageH - 18));
    }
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
    _pageNumber++;
  }

  Future<void> ensureSpace(double needed) async {
    if (y + needed > bottomLimit && y > margin + 10) {
      await _finishCurrentPage();
      _startPage();
    }
  }

  Future<void> space(double pt) async {
    await ensureSpace(pt + 10);
    y += pt;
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
          fontFamilyFallback: const ['NotoSansDevanagari'],
        ),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth ?? contentW);
    return tp;
  }

  TextPainter _layoutSegLine(
    _StyledLine segs, {
    required double size,
    required bool forceBold,
    required double maxWidth,
    TextAlign align = TextAlign.left,
  }) {
    return TextPainter(
      text: TextSpan(
        children: segs
            .map(
              (s) => TextSpan(
                text: s.text,
                style: TextStyle(
                  fontSize: size,
                  color: s.color,
                  fontWeight: (forceBold || s.bold) ? FontWeight.bold : FontWeight.normal,
                  decoration: s.underline ? TextDecoration.underline : TextDecoration.none,
                  decorationColor: s.color,
                  height: 1.26,
                  fontFamily: 'Nirmala UI',
                  fontFamilyFallback: const ['NotoSansDevanagari'],
                ),
              ),
            )
            .toList(),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
  }

  double _measureSegWidth(_Seg seg, double size, {bool forceBold = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: seg.text,
        style: TextStyle(
          fontSize: size,
          color: seg.color,
          fontWeight: (forceBold || seg.bold) ? FontWeight.bold : FontWeight.normal,
          height: 1.3,
          fontFamily: 'Nirmala UI',
          fontFamilyFallback: const ['NotoSansDevanagari'],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    return tp.width;
  }

  List<_StyledLine> _wrapSegLine(_StyledLine line, double size, double maxWidth) {
    final words = <_Seg>[];
    for (final seg in line) {
      final paras = seg.text.split('\n');
      for (int pi = 0; pi < paras.length; pi++) {
        if (pi > 0) words.add(const _Seg('\n'));
        for (final w in paras[pi].split(' ')) {
          if (w.isNotEmpty) {
            words.add(_Seg(w, color: seg.color, bold: seg.bold, underline: seg.underline));
          }
        }
      }
    }
    if (words.isEmpty) return const [[]];
    final spaceW = _measureSegWidth(const _Seg(' '), size);
    final result = <_StyledLine>[];
    var current = <_Seg>[];
    var currentW = 0.0;

    void flush() {
      result.add(current);
      current = <_Seg>[];
      currentW = 0.0;
    }

    for (final word in words) {
      if (word.text == '\n') {
        flush();
        continue;
      }
      var w = word;
      while (_measureSegWidth(w, size) > maxWidth && w.text.length > 1) {
        if (current.isNotEmpty) flush();
        int lo = 1;
        int hi = w.text.length;
        int fit = 1;
        while (lo <= hi) {
          final mid = (lo + hi) >> 1;
          final part = _Seg(w.text.substring(0, mid), color: w.color, bold: w.bold, underline: w.underline);
          if (_measureSegWidth(part, size) <= maxWidth) {
            fit = mid;
            lo = mid + 1;
          } else {
            hi = mid - 1;
          }
        }
        result.add([_Seg(w.text.substring(0, fit), color: w.color, bold: w.bold, underline: w.underline)]);
        w = _Seg(w.text.substring(fit), color: w.color, bold: w.bold, underline: w.underline);
      }
      final wWidth = _measureSegWidth(w, size);
      final needed = current.isEmpty ? wWidth : currentW + spaceW + wWidth;
      if (needed <= maxWidth) {
        current.add(w);
        currentW = needed;
      } else {
        flush();
        current.add(w);
        currentW = wWidth;
      }
    }
    if (current.isNotEmpty || result.isEmpty) flush();
    return result;
  }

  /// Three "label: value" pairs across the page, like the official UP Bhulekh header.
  Future<void> drawInfoRow(List<MapEntry<String, String>> pairs) async {
    const size = 10.5;
    const lineHeight = size * 1.5;
    await ensureSpace(lineHeight);
    final xs = [margin, margin + 270.0, margin + 540.0];
    for (int i = 0; i < pairs.length && i < xs.length; i++) {
      final entry = pairs[i];
      final maxW = (i < xs.length - 1 ? xs[i + 1] - xs[i] - 8 : pageW - margin - xs[i]);
      final tp = TextPainter(
        text: TextSpan(
          children: [
            TextSpan(
              text: '${entry.key}: ',
              style: const TextStyle(
                fontSize: size,
                color: _dark,
                fontWeight: FontWeight.bold,
                fontFamily: 'Nirmala UI',
                fontFamilyFallback: ['NotoSansDevanagari'],
              ),
            ),
            TextSpan(
              text: entry.value,
              style: const TextStyle(
                fontSize: size,
                color: _dark,
                fontWeight: FontWeight.normal,
                fontFamily: 'Nirmala UI',
                fontFamilyFallback: ['NotoSansDevanagari'],
              ),
            ),
          ],
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxW);
      tp.paint(canvas, Offset(xs[i], y));
    }
    y += lineHeight;
  }

  /// Grey disclaimer box with centered lines, matching OriginalKhatauniPdf.kt.
  Future<void> drawOfficialFooterBox(List<String> lines) async {
    const size = 7.8;
    const pad = 7.0;
    final painters = lines
        .map((l) => layoutText(
              l,
              size: size,
              color: _dark,
              maxWidth: contentW - 2 * pad,
              align: TextAlign.center,
            ))
        .toList();
    double h = pad * 2;
    for (final tp in painters) {
      h += tp.height + 2.0;
    }
    await ensureSpace(h);
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(margin, y, contentW, h),
      const Radius.circular(5),
    );
    canvas.drawRRect(rect, Paint()..color = _footerBg);
    canvas.drawRRect(
      rect,
      Paint()
        ..color = _border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7,
    );
    double ly = y + pad;
    for (final tp in painters) {
      tp.paint(canvas, Offset(margin + (contentW - tp.width) / 2, ly));
      ly += tp.height + 2.0;
    }
    y += h;
  }

  /// Single bordered full-width bar (used for official "श्रेणी : 1-क / ..." row).
  Future<void> drawBorderedBar(String text, {double size = 8.8}) async {
    final tp = layoutText(
      text,
      size: size,
      color: _dark,
      weight: FontWeight.bold,
      maxWidth: contentW - 10,
    );
    final h = tp.height + 6;
    await ensureSpace(h);
    final r = Rect.fromLTWH(margin, y, contentW, h);
    canvas.drawRect(r, Paint()..color = const Color(0xFFFFFFFF));
    canvas.drawRect(
      r,
      Paint()
        ..color = _border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
    tp.paint(canvas, Offset(margin + 5, y + 3));
    y += h;
  }

  /// Bordered multi-header table with line-by-line page splitting (1:1 port of Pager.table).
  Future<void> drawOfficialTable({
    required List<double> colWidths,
    required List<MapEntry<int, String>> groupHeaders,
    required List<String> headers,
    required List<List<_StyledCell>> rows,
    List<_StyledCell>? totalRow,
    double minRowHeight = 0,
  }) async {
    final colX = <double>[];
    double acc = margin;
    for (final w in colWidths) {
      colX.add(acc);
      acc += w;
    }
    final borderPaint = Paint()
      ..color = _border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    void drawChunk(
      List<List<_StyledLine>> wrappedCells,
      List<double> widths,
      List<double> xs,
      double size,
      bool bold,
      Color? bgColor,
      bool center,
      int startLine,
      int lineCount,
      double lineHeight, {
      double minHeight = 0,
    }) {
      final chunkHeight = (lineCount * lineHeight + 6.0) < minHeight
          ? minHeight
          : (lineCount * lineHeight + 6.0);
      if (bgColor != null) {
        canvas.drawRect(
          Rect.fromLTWH(xs.first, y, (xs.last + widths.last) - xs.first, chunkHeight),
          Paint()..color = bgColor,
        );
      }
      for (int i = 0; i < wrappedCells.length; i++) {
        canvas.drawRect(Rect.fromLTWH(xs[i], y, widths[i], chunkHeight), borderPaint);
        final lines = wrappedCells[i];
        for (int li = 0; li < lineCount; li++) {
          final idx = startLine + li;
          if (idx >= lines.length) continue;
          final ln = lines[idx];
          if (ln.isEmpty) continue;
          final expanded = <_Seg>[];
          for (int si = 0; si < ln.length; si++) {
            if (si > 0) expanded.add(const _Seg(' '));
            expanded.add(bold ? ln[si].copyWith(bold: true) : ln[si]);
          }
          final tp = _layoutSegLine(
            expanded,
            size: size,
            forceBold: bold,
            maxWidth: widths[i] - 6.0,
          );
          final xPos = center ? xs[i] + (widths[i] - tp.width) / 2 : xs[i] + 4.0;
          tp.paint(canvas, Offset(xPos, y + 3.0 + li * lineHeight));
        }
      }
      y += chunkHeight;
    }

    Future<void> drawCells(
      List<_StyledCell> cells,
      List<double> widths,
      List<double> xs, {
      required double size,
      required bool bold,
      Color? bgColor,
      required bool center,
      double minHeight = 0,
    }) async {
      final lineHeight = size * 1.24;
      final wrappedCells = <List<_StyledLine>>[];
      int maxLines = 1;
      for (int i = 0; i < cells.length; i++) {
        final wLines = <_StyledLine>[];
        for (final ln in cells[i]) {
          wLines.addAll(_wrapSegLine(ln, size, widths[i] - 8.0));
        }
        if (wLines.isEmpty) wLines.add(const []);
        wrappedCells.add(wLines);
        if (wLines.length > maxLines) maxLines = wLines.length;
      }
      int startLine = 0;
      bool firstChunk = true;
      while (firstChunk || startLine < maxLines) {
        firstChunk = false;
        final remainingLines = maxLines - startLine;
        final wantedHeight = (remainingLines * lineHeight + 6.0) < minHeight
            ? minHeight
            : (remainingLines * lineHeight + 6.0);
        if (y + wantedHeight > bottomLimit && y > margin + 2) {
          final fitLines = ((bottomLimit - y - 6.0) / lineHeight).floor();
          if (fitLines < 1) {
            await _finishCurrentPage();
            _startPage();
            continue;
          }
          drawChunk(
            wrappedCells,
            widths,
            xs,
            size,
            bold,
            bgColor,
            center,
            startLine,
            fitLines,
            lineHeight,
          );
          startLine += fitLines;
          if (startLine < maxLines) {
            await _finishCurrentPage();
            _startPage();
          }
        } else {
          drawChunk(
            wrappedCells,
            widths,
            xs,
            size,
            bold,
            bgColor,
            center,
            startLine,
            remainingLines,
            lineHeight,
            minHeight: minHeight,
          );
          startLine = maxLines;
        }
      }
    }

    // Group header row
    final groupWidths = <double>[];
    final groupXs = <double>[];
    int col = 0;
    for (final gh in groupHeaders) {
      groupXs.add(colX[col]);
      double sumW = 0;
      for (int k = 0; k < gh.key; k++) {
        sumW += colWidths[col + k];
      }
      groupWidths.add(sumW);
      col += gh.key;
    }
    await drawCells(
      groupHeaders.map((gh) => [_sLine(gh.value, bold: true)]).toList(),
      groupWidths,
      groupXs,
      size: 8.8,
      bold: true,
      bgColor: _headerBg,
      center: true,
    );

    // Detail header row
    await drawCells(
      headers.map((h) => [_sLine(h, bold: true)]).toList(),
      colWidths,
      colX,
      size: 7.6,
      bold: true,
      bgColor: _headerBg,
      center: true,
    );

    // Body rows
    for (final row in rows) {
      await drawCells(
        row,
        colWidths,
        colX,
        size: 8.8,
        bold: false,
        bgColor: null,
        center: false,
        minHeight: minRowHeight,
      );
    }

    // Optional total row
    if (totalRow != null) {
      await drawCells(
        totalRow,
        colWidths,
        colX,
        size: 8.8,
        bold: true,
        bgColor: _footerBg,
        center: false,
      );
    }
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

  /// "2026-2027" -> "01 जुलाई 2026 से 30 जून 2027"; anything else as-is.
  static String krishiVarsh(String fasli) {
    final m = RegExp(r'^(\d{4})-(\d{4})$').firstMatch(fasli.trim());
    if (m == null) return fasli;
    return '01 जुलाई ${m.group(1)} से 30 जून ${m.group(2)}';
  }

  /// Portal year "1413फ" is printed officially as "1413फ०".
  static String formatYearText(String year) => year.endsWith('फ') ? '$year०' : year;

  /// Strips trailing decimal zeros from land revenue payable.
  static String formatRevenue(String value) {
    final d = double.tryParse(value.trim());
    if (d == null) return value;
    return d.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  /// True only if portal returned a real value (hides blank, "-", "--", "0", "null").
  static bool _isMeaningful(String? value) {
    final v = value?.trim() ?? '';
    return v.isNotEmpty && v != '-' && v != '--' && v != '0' && v.toLowerCase() != 'null';
  }

  /// Masks Aadhaar/PAN keeping only last 4 characters.
  static String maskLast4(String value) {
    if (!_isMeaningful(value)) return '';
    final v = value.trim();
    final tail = v.length > 4 ? v.substring(v.length - 4) : v;
    return '****$tail';
  }

  static String _officialTimestamp() {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final now = DateTime.now();
    final dd = now.day.toString().padLeft(2, '0');
    final month = months[now.month - 1];
    final hh24 = now.hour;
    final ampm = hh24 >= 12 ? 'PM' : 'AM';
    final hh12 = (hh24 % 12 == 0 ? 12 : hh24 % 12).toString().padLeft(2, '0');
    final min = now.minute.toString().padLeft(2, '0');
    final sec = now.second.toString().padLeft(2, '0');
    return '$dd/$month/${now.year} $hh12:$min:$sec $ampm';
  }

  /// Generates & saves the Official Portal-Format Single Khata PDF (A4 landscape).
  /// Exact 1:1 port of Android OriginalKhatauniPdf.kt (columns 1-19, watermark,
  /// mutation table, pending cases/charges/remarks/old orders, NIC footer).
  static Future<File> saveOriginalKhataPdf({
    required District district,
    required Tehsil tehsil,
    required Village village,
    required String fasli,
    required RecordRow record,
    required RorDetail detail,
  }) async {
    const dark = Color(0xFF212121);
    const grey = Color(0xFF616161);
    const red = Color(0xFFC62828);
    const blue = Color(0xFF1565C0);

    final pager = _CanvasPager(
      pageW: 842,
      pageH: 595,
      margin: 24,
      bottomPad: 22,
      watermark: true,
      showPageNumbers: true,
    );

    // Header
    await pager.drawTextBlock(
      'उद्धरण खतौनी (अप्रमाणित प्रति)',
      size: 14.5,
      color: dark,
      weight: FontWeight.bold,
      align: TextAlign.center,
      spaceAfter: 1.5,
    );
    await pager.drawTextBlock(
      'दिनांक: ${_officialTimestamp()}',
      size: 8.5,
      color: grey,
      align: TextAlign.right,
      spaceAfter: 3,
    );
    await pager.drawInfoRow([
      MapEntry('जनपद', district.hindi),
      MapEntry('तहसील', tehsil.hindi),
      MapEntry('ग्राम', village.hindi),
    ]);
    await pager.drawInfoRow([
      MapEntry('ग्राम का क्रमांक (कोड)', village.code),
      MapEntry('कृषि वर्ष', krishiVarsh(fasli)),
      MapEntry('खाता संख्या', detail.khata),
    ]);
    await pager.space(4);

    // Official bordered category bar directly above the main table
    if (detail.landTypes.isNotEmpty) {
      await pager.drawBorderedBar('श्रेणी : ${detail.landTypes.join(" ; ")}');
    }

    // ---- Main table (1)-(9) ----
    final List<RorKhasra> gatas;
    if (detail.khasraDetails.isNotEmpty) {
      gatas = detail.khasraDetails;
    } else if (detail.khasras.isNotEmpty) {
      gatas = detail.khasras.map((e) => RorKhasra(khasra: e.key, area: e.value, year: '')).toList();
    } else {
      gatas = [RorKhasra(khasra: record.khasra, area: record.area, year: '')];
    }

    final owners = detail.owners;
    double totalArea = 0;
    for (final g in gatas) {
      totalArea += double.tryParse(g.area.trim()) ?? 0;
    }
    double totalHissa = 0;
    for (final o in owners) {
      totalHissa += double.tryParse(o.hissa.trim()) ?? 0;
    }

    final _StyledCell ownerCell;
    if (owners.isNotEmpty) {
      final list = <_StyledLine>[];
      for (int i = 0; i < owners.length; i++) {
        final o = owners[i];
        final main = [o.name, o.father, o.address].where(_isMeaningful).join(' / ');
        list.add(_sLine('${i + 1}) $main'));
        final extras = <String>[];
        if (_isMeaningful(o.caste)) {
          extras.add('जाति कोड: ${o.caste.trim()}');
        }
        if (_isMeaningful(o.aadhar)) {
          extras.add('आधार: ${maskLast4(o.aadhar)}');
        }
        if (_isMeaningful(o.pan)) {
          extras.add('पेन: ${maskLast4(o.pan)}');
        }
        if (_isMeaningful(o.dob)) {
          extras.add('जन्मतिथि: ${o.dob.trim()}');
        }
        if (extras.isNotEmpty) list.add(_sLine(extras.join(' / ')));
      }
      ownerCell = list;
    } else if (_isMeaningful(record.name)) {
      final parts = [record.name ?? '', record.father ?? '']
          .where(_isMeaningful)
          .join(' / ');
      ownerCell = [_sLine('1) $parts')];
    } else {
      ownerCell = const [];
    }

    final commencementCell = <_StyledLine>[];
    for (int i = 0; i < detail.commencement.length; i++) {
      final c = detail.commencement[i];
      final hasOrder = _isMeaningful(c.orderNo);
      final prefix = detail.commencement.length > 1 || hasOrder ? '${i + 1}) ' : '';
      if (_isMeaningful(c.designation)) {
        commencementCell.add(_sLine('$prefix${c.designation.trim()} /'));
      }
      if (hasOrder) {
        final orderPrefix = !_isMeaningful(c.designation) ? prefix : '';
        commencementCell.add([
          if (orderPrefix.isNotEmpty) _Seg(orderPrefix),
          _Seg('${c.orderNo.trim()} /', color: red, underline: true),
        ]);
      }
      final tail = [c.orderDate, c.transferDesc].where(_isMeaningful).join(' / ');
      if (tail.isNotEmpty) {
        commencementCell.add(_sLine(tail));
      }
    }

    final shareCell = <_StyledLine>[];
    for (int i = 0; i < owners.length; i++) {
      final sh = owners[i].share.trim();
      shareCell.add(_isMeaningful(sh) ? _sLine('${i + 1}) $sh') : _sLine('${i + 1})'));
    }

    final hissaCell = <_StyledLine>[];
    for (int i = 0; i < owners.length; i++) {
      final h = double.tryParse(owners[i].hissa.trim());
      hissaCell.add((h != null && h > 0) ? _sLine('${i + 1}) ${owners[i].hissa}') : _sLine(''));
    }

    final mainRows = <List<_StyledCell>>[];
    for (int gi = 0; gi < gatas.length; gi++) {
      final gata = gatas[gi];
      final uniqueSegs = (gata.khasra == record.khasra && detail.uniqueCode.trim().isNotEmpty)
          ? [_Seg('${gata.khasra} (${detail.uniqueCode})', color: red, underline: true)]
          : [_Seg(gata.khasra)];
      mainRows.add([
        [_sLine(gata.khasra)], // (1)
        gi == 0 ? ownerCell : const [], // (2)
        gi == 0 ? commencementCell : const [], // (3)
        [_sLine(formatYearText(gata.year))], // (4)
        [uniqueSegs], // (5)
        [_sLine(gata.area)], // (6)
        gi == 0 ? shareCell : const [], // (7)
        gi == 0 ? hissaCell : const [], // (8)
        (gi == 0 && detail.revenuePayable.trim().isNotEmpty)
            ? [_sLine(formatRevenue(detail.revenuePayable))]
            : const [], // (9)
      ]);
    }

    final totalRow = <_StyledCell>[
      const [],
      const [],
      const [],
      const [],
      [_sLine('कुल', bold: true)],
      [_sLine(totalArea.toStringAsFixed(6), bold: true)],
      const [],
      totalHissa > 0 ? [_sLine(totalHissa.toStringAsFixed(6), bold: true)] : const [],
      const [],
    ];

    await pager.drawOfficialTable(
      colWidths: const [52, 194, 132, 44, 120, 66, 52, 66, 68],
      groupHeaders: const [
        MapEntry(1, ''),
        MapEntry(1, 'खातेदार का विवरण'),
        MapEntry(2, 'खातेदारी प्रारम्भ होने का विवरण'),
        MapEntry(2, 'भूमि का विवरण'),
        MapEntry(3, 'खातेदार का अंश'),
      ],
      headers: const [
        '(1)\nखसरा/गाटा\nसंख्या',
        '(2)\nनाम/पिता-पति-संरक्षक-प्रबंधक का नाम / जाति कोड / आधार नं० (अंतिम चार अंक) अथवा पेन नं० (6-9 स्थान के अंक) / पता / जन्मतिथि (आवश्यक हेतु)',
        '(3)\nन्यायालय का नाम / कम्प्यूटरीकृत वाद संख्या अथवा आदेश संख्या / आदेश का दिनांक / जोत का आधार',
        '(4)\nवर्ष',
        '(5)\nगाटा\n(यूनिक कोड)',
        '(6)\nगाटे का कुल\nक्षेत्रफल (हे०)',
        '(7)\nहिस्से\nमें',
        '(8)\nक्षेत्रफल\nमें (हे०)',
        '(9)\nखातेदार द्वारा\nदेय भू-राजस्व',
      ],
      rows: mainRows,
      totalRow: totalRow,
    );

    // ---- Mutation table (10)-(16) ----
    await pager.space(6);
    final removed = detail.mutationRemoved;
    final added = detail.mutationAdded;
    final mutationRowCount = [removed.length, added.length, 1].reduce((a, b) => a > b ? a : b);
    final hasAnyMutation = removed.isNotEmpty || added.isNotEmpty;
    final mutationRows = <List<_StyledCell>>[];
    for (int i = 0; i < mutationRowCount; i++) {
      final r = i < removed.length ? removed[i] : null;
      final a = i < added.length ? added[i] : null;
      final orderNo = (r != null && _isMeaningful(r.orderNo))
          ? r.orderNo.trim()
          : ((a != null && _isMeaningful(a.orderNo)) ? a.orderNo.trim() : '');
      final gataWithCode = detail.uniqueCode.trim().isNotEmpty
          ? '${record.khasra}\n(${detail.uniqueCode})'
          : record.khasra;
      final rText = r == null
          ? ''
          : [r.name, r.father, r.address].where(_isMeaningful).join(' / ');
      final aText = a == null
          ? ''
          : [a.name, a.father, a.address].where(_isMeaningful).join(' / ');
      mutationRows.add([
        hasAnyMutation && orderNo.isNotEmpty ? [_sLine('${i + 1}) $orderNo')] : const [],
        r != null ? [_sLine('${i + 1}.1) ${rText.isEmpty ? "/ /" : rText}')] : const [],
        r != null ? [_sLine(gataWithCode)] : const [],
        (r != null && _isMeaningful(r.hissa)) ? [_sLine(r.hissa)] : const [],
        a != null ? [_sLine('${i + 1}.1) ${aText.isEmpty ? "/ /" : aText}')] : const [],
        a != null ? [_sLine(gataWithCode)] : const [],
        (a != null && _isMeaningful(a.hissa)) ? [_sLine(a.hissa)] : const [],
      ]);
    }

    await pager.drawOfficialTable(
      colWidths: const [152, 172, 76, 62, 172, 76, 84],
      groupHeaders: const [
        MapEntry(1, 'नामान्तरण / परिवर्तन का विवरण'),
        MapEntry(3, 'खारिज किया गया'),
        MapEntry(3, 'दर्ज किया गया'),
      ],
      headers: const [
        '(10)\nन्यायालय का नाम / कम्प्यूटरीकृत वाद संख्या अथवा आदेश संख्या / आदेश का दिनांक / नामान्तरण का आधार / डिजिटल हस्ताक्षर नाम (पदनाम) / डिजिटल हस्ताक्षर दिनांक',
        '(11)\nनाम/पिता-पति-संरक्षक-प्रबंधक का नाम / जाति कोड / आधार नं० (अंतिम चार अंक) अथवा पेन नं० (6-9 स्थान के अंक) / पता / जन्मतिथि (आवश्यक हेतु)',
        '(12)\nगाटे का खसरा\nनम्बर / यूनिक\nकोड',
        '(13)\nक्षेत्रफल (हे०)',
        '(14)\nनाम/पिता-पति-संरक्षक-प्रबंधक का नाम / जाति कोड / आधार नं० (अंतिम चार अंक) अथवा पेन नं० (6-9 स्थान के अंक) / पता / जन्मतिथि (आवश्यक हेतु)',
        '(15)\nगाटे का खसरा नम्बर /\nयूनिक कोड',
        '(16)\nक्षेत्रफल (हे०)',
      ],
      rows: mutationRows,
      minRowHeight: 24,
    );

    // ---- Sections (17)-(19) + पूर्व आदेश ----
    await pager.space(6);
    await pager.ensureSpace(14);
    final s17 = TextPainter(
      text: const TextSpan(
        text: '(17) भूमि के सम्बन्ध में विचाराधीन राजस्व वाद की कम्प्यूटरीकृत संख्या',
        style: TextStyle(
          fontSize: 9.2,
          color: blue,
          decoration: TextDecoration.underline,
          decorationColor: blue,
          fontFamily: 'Nirmala UI',
          fontFamilyFallback: ['NotoSansDevanagari'],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: pager.contentW);
    s17.paint(pager.canvas, Offset(pager.margin, pager.y));
    pager.y += s17.height + 1.5;
    for (int i = 0; i < detail.pendingCaseTexts.length; i++) {
      await pager.drawTextBlock('${i + 1}) ${detail.pendingCaseTexts[i]}',
          size: 8.5, color: dark, indent: 10, spaceAfter: 1.0);
    }

    await pager.space(3);
    await pager.drawTextBlock(
      '(18) बंधक/बंधक-मुक्त होने की स्थिति',
      size: 9.2,
      color: dark,
      weight: FontWeight.bold,
      spaceAfter: 1.5,
    );
    await pager.drawTextBlock(
      '(18.1) बंधक होने की स्थिति (संस्था अथवा बैंक का नाम/कोड/बंधक का दिनांक/धनराशि/आवेदन संख्या/खातेदार(पिता-पति-संरक्षक)) :',
      size: 8.4,
      color: dark,
      weight: FontWeight.bold,
      spaceAfter: 1.0,
    );
    for (int i = 0; i < detail.chargeTexts.length; i++) {
      await pager.drawTextBlock('${i + 1}) ${detail.chargeTexts[i]}',
          size: 8.2, color: dark, indent: 10, spaceAfter: 1.0);
    }
    await pager.drawTextBlock(
      '(18.2) बंधक-मुक्त होने की स्थिति (संस्था अथवा बैंक का नाम/कोड/बंधक-मुक्त का दिनांक/धनराशि/आवेदन संख्या/खातेदार(पिता-पति-संरक्षक)) :',
      size: 8.4,
      color: dark,
      weight: FontWeight.bold,
      spaceAfter: 1.0,
    );
    for (int i = 0; i < detail.dechargeTexts.length; i++) {
      await pager.drawTextBlock('${i + 1}) ${detail.dechargeTexts[i]}',
          size: 8.2, color: dark, indent: 10, spaceAfter: 1.0);
    }

    await pager.space(3);
    await pager.drawTextBlock(
      '(19) अभ्युक्ति :',
      size: 9.2,
      color: dark,
      weight: FontWeight.bold,
      spaceAfter: 1.0,
    );
    if (detail.abhyukti.isEmpty) {
      await pager.drawTextBlock('--', size: 8.2, color: dark, spaceAfter: 1.5);
    } else {
      for (int i = 0; i < detail.abhyukti.length; i++) {
        await pager.drawTextBlock('${i + 1}) ${detail.abhyukti[i]}',
            size: 8.2, color: dark, indent: 6, spaceAfter: 1.0);
      }
    }

    await pager.space(3);
    await pager.drawTextBlock(
      'पूर्व आदेशों का विवरण :',
      size: 9.2,
      color: dark,
      weight: FontWeight.bold,
      spaceAfter: 1.0,
    );
    if (detail.oldOrders.isEmpty) {
      await pager.drawTextBlock('--', size: 8.2, color: dark, spaceAfter: 1.5);
    } else {
      for (int i = 0; i < detail.oldOrders.length; i++) {
        await pager.drawTextBlock('${i + 1}) ${detail.oldOrders[i]}',
            size: 8.2, color: dark, indent: 6, spaceAfter: 1.0);
      }
    }

    // ---- Official NIC disclaimer box (exact 4-line upbhulekh.gov.in footer) ----
    await pager.space(6);
    await pager.drawOfficialFooterBox(const [
      'कृपया उक्त खसरे की प्रस्थिति (भूखंड (गाटा) के वाद ग्रस्त /विक्रय /भू-नक्शा /नामांतरण बही ) हेतु खसरा संख्या पर क्लिक करें।',
      'Disclaimer: उक्त आँकडे मात्र अवलोकनार्थ हैं, उक्त विवरण अद्यतन है, तहसील कम्प्यूटर केन्द्र एवम सी.एस.सी /लोकवाणी केन्द्र से उद्धरण की प्रमाणित प्रति प्राप्त की जा सकती है।',
      'Above content is for information. The information provided online is updated and no physical visit is required. '
          'For Certified copy, apply through e-district portal/CSC/Tehsil Computer Centre.',
      'Software Powered By: National Informatics Center, Uttar Pradesh State Unit, Lucknow.',
    ]);

    final bytes = await pager.buildPdf(landscape: true);
    final dir = await getSafeDownloadsDir();
    final vPart = _cleanFilePart(village.english.isNotEmpty ? village.english : village.hindi);
    final kPart = _cleanFilePart(detail.khata);
    final file = File(p.join(dir.path, 'Khatauni-$vPart-Khata$kPart-original.pdf'));
    await file.writeAsBytes(bytes);
    return file;
  }
}
