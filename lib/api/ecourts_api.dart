/// Hybrid client for eCourts District Courts (services.ecourts.gov.in/ecourtindia_v6/).
///
/// Exact Dart port of verified Vrbx84/up-info-hub Android EcourtsApi.kt:
///  - Reuses `assets/isrg_root_yr.pem` via SecurityContext (strict TLS preserved)
///  - Pinned cookie jar (`SERVICES_SESSID` / `JSESSION`)
///  - `delimeter: hd4rfsf4` & `P7df4rf: hd4rfsf4` headers
///  - Rotating `app_token` on every JSON response
///  - Securimage captcha (`vendor/securimage/securimage_show.php?...`)
///  - Offline caching of fetched case results in `OfflineCache` (never caches captchas)
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';

class EcourtsCaseResult {
  final List<MapEntry<String, String>> pairs;
  final String fullText;
  final bool notFound;
  final bool fromCache;
  final int savedAtMs;

  const EcourtsCaseResult({
    required this.pairs,
    required this.fullText,
    this.notFound = false,
    this.fromCache = false,
    this.savedAtMs = 0,
  });
}

class EcourtsCaptchaException implements Exception {
  final String message;
  const EcourtsCaptchaException(this.message);
  @override
  String toString() => message;
}

class EcourtsSession {
  final Map<String, String> _cookies = {};
  String _appToken = '';
  SecurityContext? _securityContext;

  Future<SecurityContext> _getSecurityContext() async {
    final existing = _securityContext;
    if (existing != null) return existing;
    final ctx = SecurityContext(withTrustedRoots: true);
    try {
      final certData = await rootBundle.load('assets/isrg_root_yr.pem');
      ctx.setTrustedCertificatesBytes(
        certData.buffer.asUint8List(
          certData.offsetInBytes,
          certData.lengthInBytes,
        ),
      );
    } on TlsException {
      // Root may already exist in OS trust store.
    }
    _securityContext = ctx;
    return ctx;
  }

  void _saveCookies(List<Cookie> list) {
    for (final c in list) {
      _cookies[c.name] = c.value;
    }
  }

  String _cookieHeader() =>
      _cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');

  void _rotateToken(Map<String, dynamic> json) {
    final next = json['app_token']?.toString().trim() ?? '';
    if (next.isNotEmpty) {
      _appToken = next;
    }
  }

  static String _encodeForm(Map<String, String> fields) => fields.entries
      .map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
      .join('&');

  Future<Map<String, dynamic>> _postAjax(
    String path,
    Map<String, String> fields,
  ) async {
    final ctx = await _getSecurityContext();
    final client = HttpClient(context: ctx)
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final uri = Uri.parse('${EcourtsApi.baseUrl}?p=$path');
      final req = await client.postUrl(uri);
      req.headers.set(HttpHeaders.userAgentHeader, EcourtsApi._ua);
      req.headers.set(
        HttpHeaders.acceptHeader,
        'application/json, text/javascript, */*; q=0.01',
      );
      req.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/x-www-form-urlencoded; charset=UTF-8',
      );
      req.headers.set('X-Requested-With', 'XMLHttpRequest');
      req.headers.set('Origin', EcourtsApi._origin);
      req.headers.set('Referer', EcourtsApi.baseUrl);
      req.headers.set('delimeter', EcourtsApi._delimeter);
      req.headers.set('P7df4rf', EcourtsApi._delimeter);
      if (_cookies.isNotEmpty) {
        req.headers.set(HttpHeaders.cookieHeader, _cookieHeader());
      }
      final payload = <String, String>{
        ...fields,
        'ajax_req': 'true',
        'app_token': _appToken,
      };
      final body = utf8.encode(_encodeForm(payload));
      req.contentLength = body.length;
      req.add(body);
      final resp = await req.close().timeout(const Duration(seconds: 25));
      _saveCookies(resp.cookies);
      final raw = await utf8.decoder.bind(resp).join();
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw StateError('HTTP ${resp.statusCode}');
      }
      final json = jsonDecode(raw) as Map<String, dynamic>;
      _rotateToken(json);
      return json;
    } finally {
      client.close(force: true);
    }
  }

  Future<Uint8List> _downloadCaptchaFromDiv(String divCaptcha) async {
    final match = EcourtsApi.extractCaptchaPath(divCaptcha) ??
        'securimage_show.php?${DateTime.now().millisecondsSinceEpoch}';
    final url = Uri.parse('${EcourtsApi.baseUrl}vendor/securimage/$match');
    final ctx = await _getSecurityContext();
    final client = HttpClient(context: ctx)
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(url);
      req.headers.set(HttpHeaders.userAgentHeader, EcourtsApi._ua);
      req.headers.set(
        HttpHeaders.acceptHeader,
        'image/png,image/webp,image/*,*/*;q=0.8',
      );
      req.headers.set('Referer', EcourtsApi.baseUrl);
      if (_cookies.isNotEmpty) {
        req.headers.set(HttpHeaders.cookieHeader, _cookieHeader());
      }
      final resp = await req.close().timeout(const Duration(seconds: 25));
      _saveCookies(resp.cookies);
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw StateError('कैप्चा लोड नहीं हुआ (HTTP ${resp.statusCode})');
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in resp) {
        builder.add(chunk);
      }
      final bytes = builder.takeBytes();
      if (bytes.length < 16) {
        throw StateError('कैप्चा इमेज खाली मिली।');
      }
      return bytes;
    } finally {
      client.close(force: true);
    }
  }

  /// Opens home/index for SERVICES_SESSID + initial app_token, then fetches captcha.
  Future<Uint8List> startAndLoadCaptcha() async {
    _cookies.clear();
    _appToken = '';
    final ctx = await _getSecurityContext();
    final client = HttpClient(context: ctx)
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse('${EcourtsApi.baseUrl}?p=home/index'));
      req.headers.set(HttpHeaders.userAgentHeader, EcourtsApi._ua);
      req.headers.set(HttpHeaders.acceptHeader, 'text/html,application/xhtml+xml');
      final resp = await req.close().timeout(const Duration(seconds: 25));
      _saveCookies(resp.cookies);
      final html = await utf8.decoder.bind(resp).join();
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw StateError('HTTP ${resp.statusCode}');
      }
      _appToken = EcourtsApi.extractAppToken(html);
      if (_appToken.isEmpty) {
        throw StateError('पोर्टल से सेशन टोकन नहीं मिला। वेबसाइट खोलें।');
      }
    } finally {
      client.close(force: true);
    }
    return refreshCaptcha();
  }

  Future<Uint8List> refreshCaptcha() async {
    final json = await _postAjax('casestatus/getCaptcha', const {});
    final err = json['errormsg']?.toString().trim() ?? '';
    if (err.isNotEmpty) {
      throw StateError(EcourtsApi._stripHtml(err));
    }
    return _downloadCaptchaFromDiv(json['div_captcha']?.toString() ?? '');
  }

  /// Searches a 16-char CNR number and returns parsed result + optional fresh captcha.
  Future<({EcourtsCaseResult result, Uint8List? freshCaptcha})> searchByCnr(
    String rawCnr,
    String captcha,
  ) async {
    final cnr = EcourtsApi.normalizeCnr(rawCnr);
    if (cnr.length != 16) {
      throw StateError('सही 16 अंकों/अक्षरों का CNR नंबर दर्ज करें।');
    }
    final cleanCap = captcha.trim();
    if (cleanCap.isEmpty) {
      throw StateError('कृपया कैप्चा कोड दर्ज करें।');
    }
    final json = await _postAjax(
      'cnr_status/searchByCNR/',
      {'cino': cnr, 'fcaptcha_code': cleanCap},
    );
    Uint8List? freshCap;
    try {
      final div = json['div_captcha']?.toString() ?? '';
      if (div.trim().isNotEmpty) {
        freshCap = await _downloadCaptchaFromDiv(div);
      }
    } catch (_) {}

    final err = json['errormsg']?.toString().trim() ?? '';
    if (err.isNotEmpty) {
      final cleanErr = EcourtsApi._stripHtml(err);
      if (cleanErr.toLowerCase().contains('captcha')) {
        throw const EcourtsCaptchaException('कैप्चा गलत है। नया कैप्चा दर्ज करें।');
      }
      throw StateError(cleanErr);
    }

    final caseList = json['casetype_list']?.toString() ?? '';
    final html = caseList.trim().isNotEmpty
        ? caseList
        : (json['historytable']?.toString() ?? '');
    final parsed = EcourtsApi.parseCaseHtml(html);
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!parsed.notFound && parsed.fullText.trim().isNotEmpty) {
      final key = EcourtsApi.cnrCacheKey(cnr);
      if (key != null) {
        await OfflineCache.instance.put('ecourts', key, html, label: cnr);
      }
    }
    return (
      result: EcourtsCaseResult(
        pairs: parsed.pairs,
        fullText: parsed.fullText,
        notFound: parsed.notFound,
        fromCache: false,
        savedAtMs: now,
      ),
      freshCaptcha: freshCap,
    );
  }
}

class EcourtsApi {
  EcourtsApi._();

  static const String baseUrl = 'https://services.ecourts.gov.in/ecourtindia_v6/';
  static const String _origin = 'https://services.ecourts.gov.in';
  static const String _delimeter = 'hd4rfsf4';
  static const String _ua =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';

  static String normalizeCnr(String input) =>
      input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  static String? cnrCacheKey(String rawCnr) {
    final cnr = normalizeCnr(rawCnr);
    return cnr.length == 16 ? 'ecourts_cnr:$cnr' : null;
  }

  static Future<EcourtsCaseResult?> loadCachedByCnr(String rawCnr) async {
    final key = cnrCacheKey(rawCnr);
    if (key == null) return null;
    final entry = await OfflineCache.instance.get(key);
    if (entry == null) return null;
    final parsed = parseCaseHtml(entry.payload);
    if (parsed.notFound || parsed.fullText.trim().isEmpty) return null;
    return EcourtsCaseResult(
      pairs: parsed.pairs,
      fullText: parsed.fullText,
      notFound: false,
      fromCache: true,
      savedAtMs: entry.savedAtMs,
    );
  }

  static String extractAppToken(String html) {
    final m = RegExp(
      r'''id\s*=\s*['"]app_token['"][^>]*value\s*=\s*['"]([^'"]*)['"]''',
      caseSensitive: false,
    ).firstMatch(html);
    return m?.group(1)?.trim() ?? '';
  }

  static String? extractCaptchaPath(String divCaptcha) =>
      RegExp(r'securimage_show\.php\?[A-Za-z0-9_=-]+')
          .firstMatch(divCaptcha)
          ?.group(0);

  static EcourtsCaseResult parseCaseHtml(String html) {
    if (html.trim().isEmpty) {
      return const EcourtsCaseResult(
        pairs: [],
        fullText: 'कोई विवरण नहीं मिला।',
        notFound: true,
      );
    }
    final plain = _stripHtml(html);
    final plainLow = plain.toLowerCase();
    if (plainLow.contains('does not exist') || plainLow.contains('no record found')) {
      return EcourtsCaseResult(pairs: const [], fullText: plain, notFound: true);
    }

    final pairs = <MapEntry<String, String>>[];
    final rowRe = RegExp(r'<tr\b[^>]*>([\s\S]*?)</tr>', caseSensitive: false);
    final cellRe = RegExp(r'<t[dh]\b[^>]*>([\s\S]*?)</t[dh]>', caseSensitive: false);
    for (final rm in rowRe.allMatches(html)) {
      final cells = cellRe
          .allMatches(rm.group(1) ?? '')
          .map((cm) => _stripHtml(cm.group(1) ?? ''))
          .where((c) => c.isNotEmpty)
          .toList();
      if (cells.length == 2) {
        final k = cells[0].replaceAll(RegExp(r':+$'), '').trim();
        if (k.length >= 2 && k.length <= 100 && cells[1].isNotEmpty) {
          pairs.add(MapEntry(k, cells[1]));
        }
      } else if (cells.length == 4) {
        final k1 = cells[0].replaceAll(RegExp(r':+$'), '').trim();
        final k2 = cells[2].replaceAll(RegExp(r':+$'), '').trim();
        if (k1.isNotEmpty && cells[1].isNotEmpty) pairs.add(MapEntry(k1, cells[1]));
        if (k2.isNotEmpty && cells[3].isNotEmpty) pairs.add(MapEntry(k2, cells[3]));
      }
    }

    final scriptStyle = RegExp(r'<(script|style)\b[\s\S]*?</\1>', caseSensitive: false);
    final lines = html
        .replaceAll(scriptStyle, ' ')
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</(tr|p|div|li|h[1-6]|table)>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .split('\n')
        .map((line) => _decodeEntities(line).replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((line) => line.length > 1)
        .join('\n');

    return EcourtsCaseResult(
      pairs: pairs,
      fullText: lines,
      notFound: false,
    );
  }

  static String _stripHtml(String raw) {
    final scriptStyle = RegExp(r'<(script|style)\b[\s\S]*?</\1>', caseSensitive: false);
    return _decodeEntities(
      raw.replaceAll(scriptStyle, ' ').replaceAll(RegExp(r'<[^>]+>'), ' '),
    ).replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _decodeEntities(String s) => s
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'");
}
