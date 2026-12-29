/// Native Jansunwai / IGRS UP (jansunwai.up.nic.in) Complaint Tracker client.
///
/// Verified live 2026-12-26:
///  1. GET /ComplaintTracker -> save IGRSSESSIONID cookie + hidden `randomkey`
///  2. GET /getCaptcha (with cookie) -> raw JPEG image bytes
///  3. GET /varifyCaptchawithRandomkey?capthca=<6>&randomkey=<k> -> "OK" on match
///  4. GET /fullCompDetailsOfUser?complanitcode=<14>&iemail=&mob=<10>&randomkey=<k>&captcha=<6>&comtype=0
///     -> full complaint status HTML report
/// (Note: exact portal parameter spellings `capthca` and `complanitcode` are preserved!)
///
/// TLS note: jansunwai.up.nic.in uses Sectigo Public Server Authentication CA DV R36
/// chained to Root R46, which may be missing from Flutter 3.22's bundled 2024 root store.
/// We load the official public Sectigo R46 + DV R36 PEM bundle from assets/sectigo_r46.pem
/// into a dedicated SecurityContext (strict TLS stays fully enabled).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';

class JansunwaiResult {
  final List<MapEntry<String, String>> pairs;
  final String fullText;
  final bool fromCache;
  final int savedAtMs;

  const JansunwaiResult({
    required this.pairs,
    required this.fullText,
    this.fromCache = false,
    this.savedAtMs = 0,
  });

  Map<String, dynamic> toJson() => {
        'pairs': pairs.map((e) => {'k': e.key, 'v': e.value}).toList(),
        'fullText': fullText,
      };

  factory JansunwaiResult.fromJson(
    Map<String, dynamic> m, {
    bool fromCache = false,
    int savedAtMs = 0,
  }) =>
      JansunwaiResult(
        pairs: (m['pairs'] as List? ?? [])
            .whereType<Map>()
            .map((e) => MapEntry(e['k']?.toString() ?? '', e['v']?.toString() ?? ''))
            .toList(),
        fullText: m['fullText']?.toString() ?? '',
        fromCache: fromCache,
        savedAtMs: savedAtMs,
      );
}

class JansunwaiSession {
  static const String baseUrl = 'https://jansunwai.up.nic.in';
  static const String trackerUrl = '$baseUrl/ComplaintTracker';
  static const String _ua =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120 Safari/537.36';

  final Map<String, String> _cookies = {};
  String _randomKey = '';
  SecurityContext? _securityContext;

  Future<SecurityContext> _getSecurityContext() async {
    final existing = _securityContext;
    if (existing != null) return existing;
    final ctx = SecurityContext(withTrustedRoots: true);
    try {
      final pem = await rootBundle.load('assets/sectigo_r46.pem');
      ctx.setTrustedCertificatesBytes(pem.buffer.asUint8List());
    } catch (_) {}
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

  Future<Uint8List> _getBytes(
    Uri uri, {
    String referer = trackerUrl,
    String accept = '*/*',
  }) async {
    final ctx = await _getSecurityContext();
    Object? lastError;
    for (int attempt = 0; attempt < 3; attempt++) {
      final client = HttpClient(context: ctx)
        ..connectionTimeout = const Duration(seconds: 15);
      try {
        final req = await client.getUrl(uri);
        req.headers.set(HttpHeaders.userAgentHeader, _ua);
        req.headers.set(HttpHeaders.acceptHeader, accept);
        req.headers.set('Referer', referer);
        if (_cookies.isNotEmpty) {
          req.headers.set(HttpHeaders.cookieHeader, _cookieHeader());
        }
        final resp = await req.close().timeout(const Duration(seconds: 30));
        _saveCookies(resp.cookies);
        final builder = BytesBuilder(copy: false);
        await for (final chunk in resp) {
          builder.add(chunk);
        }
        if (resp.statusCode < 200 || resp.statusCode >= 300) {
          throw StateError('HTTP ${resp.statusCode}');
        }
        return builder.takeBytes();
      } catch (e) {
        lastError = e;
        if (attempt < 2) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      } finally {
        client.close(force: true);
      }
    }
    throw lastError ?? StateError('Request failed');
  }

  Future<String> _getText(Uri uri, {String referer = trackerUrl}) async {
    final bytes = await _getBytes(uri, referer: referer);
    return utf8.decode(bytes, allowMalformed: true);
  }

  /// Opens tracker page, extracts `randomkey`, and downloads fresh captcha JPEG bytes.
  Future<Uint8List> startAndLoadCaptcha() async {
    final html = await _getText(Uri.parse(trackerUrl), referer: baseUrl);
    final match = RegExp(
      r'name\s*=\s*"randomkey"[^>]*value\s*=\s*"([^"]+)"',
      caseSensitive: false,
    ).firstMatch(html);
    if (match != null && (match.group(1)?.isNotEmpty ?? false)) {
      _randomKey = match.group(1)!;
    } else {
      final alt = RegExp(
        r'id\s*=\s*"randomkey"[^>]*value\s*=\s*"([^"]+)"',
        caseSensitive: false,
      ).firstMatch(html);
      _randomKey = alt?.group(1) ?? '';
    }
    return refreshCaptcha();
  }

  /// Fetches a new JPEG captcha within the active session.
  Future<Uint8List> refreshCaptcha() async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final uri = Uri.parse('$baseUrl/getCaptcha?t=$ts');
    final bytes = await _getBytes(
      uri,
      accept: 'image/jpeg,image/webp,image/*,*/*;q=0.8',
    );
    if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) {
      throw StateError('कैप्चा इमेज सही रूप में नहीं मिली (${bytes.length} bytes)।');
    }
    return bytes;
  }

  /// Verifies captcha and fetches full complaint details.
  Future<JansunwaiResult> trackComplaint({
    required String complaintCode,
    required String mobile,
    required String captcha,
    String email = '',
  }) async {
    final cleanCode = complaintCode.trim();
    final cleanMob = mobile.trim();
    final cleanCap = captcha.trim();
    if (cleanCode.isEmpty || !RegExp(r'^\d+$').hasMatch(cleanCode)) {
      throw StateError('कृपया सही शिकायत संख्या (केवल अंक) डालें।');
    }
    if (cleanMob.length != 10 || !RegExp(r'^\d{10}$').hasMatch(cleanMob)) {
      throw StateError('कृपया 10 अंकों का मोबाइल नंबर डालें।');
    }
    if (cleanCap.length != 6) {
      throw StateError('कृपया 6 अंकों का कैप्चा कोड डालें।');
    }
    if (_randomKey.isEmpty) {
      throw StateError('सेशन समाप्त हो गया है — कृपया "नया कैप्चा" दबाएं।');
    }

    final verifyUri = Uri.parse('$baseUrl/varifyCaptchawithRandomkey').replace(
      queryParameters: {
        'capthca': cleanCap,
        'randomkey': _randomKey,
      },
    );
    final verifyRes = (await _getText(verifyUri)).trim();
    if (verifyRes != 'OK') {
      throw StateError(
        verifyRes.isEmpty ? 'कैप्चा गलत है। कृपया नया कैप्चा देखकर फिर डालें।' : verifyRes,
      );
    }

    final detailUri = Uri.parse('$baseUrl/fullCompDetailsOfUser').replace(
      queryParameters: {
        'complanitcode': cleanCode,
        'iemail': email.trim(),
        'mob': cleanMob,
        'randomkey': _randomKey,
        'captcha': cleanCap,
        'comtype': '0',
      },
    );
    final html = await _getText(detailUri);
    final result = parseComplaintHtml(html);
    final now = DateTime.now().millisecondsSinceEpoch;
    if (result.pairs.isNotEmpty || result.fullText.trim().isNotEmpty) {
      await OfflineCache.instance.put(
        'jansunwai',
        'jansunwai:$cleanCode|$cleanMob',
        jsonEncode(result.toJson()),
        label: '$cleanCode ($cleanMob)',
      );
    }
    return JansunwaiResult(
      pairs: result.pairs,
      fullText: result.fullText,
      fromCache: false,
      savedAtMs: now,
    );
  }

  static Future<JansunwaiResult?> loadCached(String complaintCode, String mobile) async {
    final cleanCode = complaintCode.trim();
    final cleanMob = mobile.trim();
    if (cleanCode.isEmpty) return null;
    final entry = await OfflineCache.instance.get('jansunwai:$cleanCode|$cleanMob');
    if (entry == null) return null;
    try {
      return JansunwaiResult.fromJson(
        Map<String, dynamic>.from(jsonDecode(entry.payload) as Map),
        fromCache: true,
        savedAtMs: entry.savedAtMs,
      );
    } catch (_) {
      return null;
    }
  }

  static JansunwaiResult parseComplaintHtml(String html) {
    final scriptStyle = RegExp(r'<(script|style)\b[\s\S]*?</\1>', caseSensitive: false);
    final tagRe = RegExp(r'<[^>]+>');
    String decode(String s) => s
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    String clean(String frag) =>
        decode(frag.replaceAll(scriptStyle, ' ').replaceAll(tagRe, ' '));

    final pairs = <MapEntry<String, String>>[];
    final rowRe = RegExp(r'<tr\b[^>]*>([\s\S]*?)</tr>', caseSensitive: false);
    final cellRe = RegExp(r'<t[dh]\b[^>]*>([\s\S]*?)</t[dh]>', caseSensitive: false);
    for (final rm in rowRe.allMatches(html)) {
      final cells = cellRe
          .allMatches(rm.group(1) ?? '')
          .map((cm) => clean(cm.group(1) ?? ''))
          .where((c) => c.isNotEmpty)
          .toList();
      if (cells.length == 2) {
        final k = cells[0].replaceAll(RegExp(r':+$'), '').trim();
        final v = cells[1];
        if (k.length >= 2 && k.length <= 100 && v.isNotEmpty) {
          pairs.add(MapEntry(k, v));
        }
      } else if (cells.length == 4) {
        final k1 = cells[0].replaceAll(RegExp(r':+$'), '').trim();
        final v1 = cells[1];
        final k2 = cells[2].replaceAll(RegExp(r':+$'), '').trim();
        final v2 = cells[3];
        if (k1.isNotEmpty && v1.isNotEmpty) pairs.add(MapEntry(k1, v1));
        if (k2.isNotEmpty && v2.isNotEmpty) pairs.add(MapEntry(k2, v2));
      }
    }

    var text = html.replaceAll(scriptStyle, ' ');
    text = text.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
    text = text.replaceAll(RegExp(r'</(tr|p|div|li|h[1-6]|table)>', caseSensitive: false), '\n');
    text = decode(text.replaceAll(tagRe, ''));
    final lines = html
        .replaceAll(scriptStyle, ' ')
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</(tr|p|div|li|h[1-6]|table)>', caseSensitive: false), '\n')
        .replaceAll(tagRe, '')
        .split('\n')
        .map((l) => decode(l))
        .where((l) => l.length > 2)
        .join('\n');

    return JansunwaiResult(
      pairs: pairs,
      fullText: lines.isEmpty ? text : lines,
    );
  }
}
