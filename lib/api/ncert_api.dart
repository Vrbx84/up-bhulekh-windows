/// Dynamic NCERT textbook catalog & direct official PDF URL builder.
/// Direct Dart port of verified Android NcertApi.kt.
/// Never bundles PDFs — opens official PDFs/ZIPs directly from ncert.nic.in.
import 'dart:convert';
import 'dart:io';

import 'package:up_bhulekh_windows/utils/offline_cache.dart';

class NcertBook {
  final int classValue;
  final String classLabel;
  final String subject;
  final String title;
  final String bookCode;
  final int startChapter;
  final int endChapter;

  const NcertBook({
    required this.classValue,
    required this.classLabel,
    required this.subject,
    required this.title,
    required this.bookCode,
    required this.startChapter,
    required this.endChapter,
  });

  String get prelimsPdfUrl =>
      'https://ncert.nic.in/textbook/pdf/${bookCode}ps.pdf';
  String get fullBookZipUrl =>
      'https://ncert.nic.in/textbook/pdf/${bookCode}dd.zip';
  String get portalUrl =>
      'https://ncert.nic.in/textbook.php?$bookCode=$startChapter-$endChapter';

  String chapterPdfUrl(int chapter) =>
      'https://ncert.nic.in/textbook/pdf/$bookCode${chapter.toString().padLeft(2, '0')}.pdf';

  Map<String, dynamic> toJson() => {
        'classValue': classValue,
        'classLabel': classLabel,
        'subject': subject,
        'title': title,
        'bookCode': bookCode,
        'startChapter': startChapter,
        'endChapter': endChapter,
      };

  factory NcertBook.fromJson(Map<String, dynamic> m) => NcertBook(
        classValue: (m['classValue'] as num?)?.toInt() ?? 0,
        classLabel: m['classLabel']?.toString() ?? '',
        subject: m['subject']?.toString() ?? '',
        title: m['title']?.toString() ?? '',
        bookCode: m['bookCode']?.toString() ?? '',
        startChapter: (m['startChapter'] as num?)?.toInt() ?? 0,
        endChapter: (m['endChapter'] as num?)?.toInt() ?? 0,
      );
}

class NcertApi {
  NcertApi._();

  static const String portalUrl = 'https://ncert.nic.in/textbook.php';
  static const String _cacheKey = 'ncert_catalog';
  static const int _freshMs = 7 * 24 * 60 * 60 * 1000;
  static const String _ua =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120.0.0.0 Safari/537.36';

  static List<NcertBook>? _memCache;

  static const Map<int, String> _classLabels = {
    1: 'Class I',
    2: 'Class II',
    3: 'Class III',
    4: 'Class IV',
    5: 'Class V',
    6: 'Class VI',
    7: 'Class VII',
    8: 'Class VIII',
    9: 'Class IX',
    10: 'Class X',
    11: 'Class XI',
    12: 'Class XII',
    13: 'Class XI & XII Combined',
    14: 'Vocational',
  };

  static Future<({List<NcertBook> books, bool fromCache, int savedAtMs})>
      fetchCatalogWithCache({bool forceRefresh = false}) async {
    final diskEntry = await OfflineCache.instance.get(_cacheKey);
    List<NcertBook>? diskBooks;
    if (diskEntry != null) {
      try {
        final arr = jsonDecode(diskEntry.payload) as List<dynamic>;
        diskBooks = arr
            .whereType<Map>()
            .map((e) => NcertBook.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (_) {}
    }

    if (!forceRefresh) {
      if (_memCache != null && _memCache!.isNotEmpty) {
        return (
          books: _memCache!,
          fromCache: true,
          savedAtMs: diskEntry?.savedAtMs ?? 0,
        );
      }
      if (diskBooks != null && diskBooks.isNotEmpty) {
        final age = DateTime.now().millisecondsSinceEpoch - diskEntry!.savedAtMs;
        if (age < _freshMs) {
          _memCache = diskBooks;
          return (
            books: diskBooks,
            fromCache: true,
            savedAtMs: diskEntry.savedAtMs,
          );
        }
      }
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse(portalUrl));
      req.headers.set(HttpHeaders.userAgentHeader, _ua);
      req.headers.set(HttpHeaders.acceptHeader, 'text/html,application/xhtml+xml');
      final resp = await req.close().timeout(const Duration(seconds: 30));
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw StateError('HTTP ${resp.statusCode}');
      }
      final html = await utf8.decoder.bind(resp).join();
      final parsed = parseTextbookCatalog(html);
      final now = DateTime.now().millisecondsSinceEpoch;
      if (parsed.isNotEmpty) {
        _memCache = parsed;
        await OfflineCache.instance.put(
          'ncert',
          _cacheKey,
          jsonEncode(parsed.map((e) => e.toJson()).toList()),
          label: 'NCERT सूची (${parsed.length})',
        );
      }
      return (books: parsed, fromCache: false, savedAtMs: now);
    } catch (_) {
      if (diskBooks != null && diskBooks.isNotEmpty) {
        _memCache = diskBooks;
        return (
          books: diskBooks,
          fromCache: true,
          savedAtMs: diskEntry!.savedAtMs,
        );
      }
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  /// Strips JS line (`//...`) and block (`/*...*/`) comments safely while preserving `://`.
  static String _stripJsComments(String js) {
    final noBlock = js.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
    return noBlock.split('\n').map((line) {
      final idx = line.indexOf('//');
      if (idx >= 0 && !line.contains('://')) {
        return line.substring(0, idx);
      }
      return line;
    }).join('\n');
  }

  /// Parses NCERT `textbook.php` `function change1(sind)` JS block into [NcertBook] items.
  static List<NcertBook> parseTextbookCatalog(String html) {
    final startIdx = html.indexOf('function change1(');
    if (startIdx < 0) return const [];
    final scriptEnd = html.indexOf('</script>', startIdx);
    final endIdx = scriptEnd > startIdx ? scriptEnd : html.length;
    final cleanJs = _stripJsComments(html.substring(startIdx, endIdx));

    final condRe = RegExp(
      r'if\s*\(\s*\(document\.test\.tclass\.value\s*==\s*(\d+)\)\s*&&\s*\(document\.test\.tsubject\.options\[sind\]\.text\s*==\s*"([^"]+)"\)\s*\)',
    );
    final textRe = RegExp(
      r'document\.test\.tbook\.options\[(\d+)\]\.text\s*=\s*"([^"]*)"',
    );
    final valueRe = RegExp(
      r'document\.test\.tbook\.options\[(\d+)\]\.value\s*=\s*"textbook\.php\?([a-zA-Z0-9]+)=(\d+)-(\d+)"',
    );

    final matches = condRe.allMatches(cleanJs).toList();
    final books = <NcertBook>[];
    final seen = <String>{};

    for (var i = 0; i < matches.length; i++) {
      final m = matches[i];
      final classVal = int.tryParse(m.group(1) ?? '');
      if (classVal == null) continue;
      final subject = (m.group(2) ?? '').trim();
      final blockStart = m.end;
      final blockEnd = (i + 1 < matches.length) ? matches[i + 1].start : cleanJs.length;
      final block = cleanJs.substring(blockStart, blockEnd);

      final titles = <int, String>{};
      for (final tm in textRe.allMatches(block)) {
        final idx = int.tryParse(tm.group(1) ?? '');
        if (idx == null || idx == 0) continue;
        final t = (tm.group(2) ?? '').trim();
        if (t.isNotEmpty && !t.startsWith('..')) {
          titles[idx] = t;
        }
      }

      for (final vm in valueRe.allMatches(block)) {
        final idx = int.tryParse(vm.group(1) ?? '');
        if (idx == null) continue;
        final title = titles[idx];
        if (title == null) continue;
        final code = (vm.group(2) ?? '').trim();
        final startCh = int.tryParse(vm.group(3) ?? '') ?? 0;
        final endCh = int.tryParse(vm.group(4) ?? '');
        if (endCh == null || endCh <= 0) continue;
        final key = '$classVal|$subject|$code';
        if (!seen.add(key)) continue;
        books.add(NcertBook(
          classValue: classVal,
          classLabel: _classLabels[classVal] ?? 'Class $classVal',
          subject: subject,
          title: title,
          bookCode: code,
          startChapter: startCh,
          endChapter: endCh,
        ));
      }
    }
    return books;
  }
}
