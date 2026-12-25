/// upbhunaksha.gov.in public API client (no login, no captcha).
/// Direct 1:1 Dart port of Vrbx84/up-bhulekh Android NakshaApi.kt.
import 'dart:convert';
import 'dart:io';

import 'package:up_bhulekh_windows/models/land_record_models.dart';

class NakshaSession {
  final Map<String, String> _cookies = {};
  bool _primed = false;

  void _saveCookies(List<Cookie> list) {
    for (final c in list) {
      _cookies[c.name] = c.value;
    }
  }

  String _cookieHeader() =>
      _cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');

  Future<String> _execute({
    required Uri url,
    String method = 'GET',
    String? contentType,
    String? body,
    bool acceptEmpty = false,
  }) async {
    Object? lastError;
    for (int attempt = 0; attempt < 6; attempt++) {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      try {
        final req = method == 'POST'
            ? await client.postUrl(url)
            : await client.getUrl(url);
        req.headers.set(
          HttpHeaders.userAgentHeader,
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120 Safari/537.36',
        );
        req.headers.set('Referer', NakshaApi._home);
        if (_cookies.isNotEmpty) {
          req.headers.set(HttpHeaders.cookieHeader, _cookieHeader());
        }
        if (contentType != null) {
          req.headers.set(HttpHeaders.contentTypeHeader, contentType);
        }
        if (body != null) {
          final bytes = utf8.encode(body);
          req.contentLength = bytes.length;
          req.add(bytes);
        }
        final resp = await req.close().timeout(const Duration(seconds: 30));
        _saveCookies(resp.cookies);
        final text = await utf8.decoder.bind(resp).join();
        if (resp.statusCode >= 200 &&
            resp.statusCode <= 299 &&
            (acceptEmpty || text.trim().isNotEmpty)) {
          return text;
        }
      } catch (e) {
        lastError = e;
      } finally {
        client.close(force: true);
      }
      if (attempt < 5) {
        await Future<void>.delayed(const Duration(milliseconds: 700));
      }
    }
    throw lastError ?? StateError('bhunaksha empty reply');
  }

  Future<void> _prime() async {
    if (_primed) return;
    try {
      await _execute(url: Uri.parse(NakshaApi._home), acceptEmpty: true);
    } catch (_) {}
    _primed = true;
  }

  /// level 1: codes="" ; 2: codes=district ; 3: codes=district,tehsil
  Future<List<NakshaPlace>> levelValues(int level, String codes) async {
    await _prime();
    final encoded =
        'level=${Uri.encodeQueryComponent('$level')}&codes=${Uri.encodeQueryComponent(codes)}';
    final text = await _execute(
      url: Uri.parse('${NakshaApi._base}/masterdata/levelvalue'),
      method: 'POST',
      contentType: 'application/x-www-form-urlencoded; charset=UTF-8',
      body: encoded,
    );
    return NakshaApi.parsePlaces(text);
  }

  /// Plain-text plot info (khata, area, owner, etc.).
  Future<String> plotInfo(String gisCode, String plotNo) async {
    await _prime();
    final jsonBody = jsonEncode({'gisCode': gisCode, 'plotNo': plotNo.trim()});
    final text = await _execute(
      url: Uri.parse('${NakshaApi._base}/MapInfo/getPlotInfo'),
      method: 'POST',
      contentType: 'application/json; charset=UTF-8',
      body: jsonBody,
    );
    return text.trim();
  }

  /// Base64 PNG of the plot map, or null if unavailable.
  Future<String?> plotImageBase64(String gisCode, String plotNo) async {
    await _prime();
    final url = Uri.https('upbhunaksha.gov.in', '/bhunakshaserver/api/plots', {
      'gisCode': gisCode,
      'plotNo': plotNo.trim(),
      'type': 'plot',
    });
    final text = await _execute(url: url);
    try {
      final obj = jsonDecode(text);
      if (obj is Map) {
        final b64 = obj['imageBase64']?.toString().trim() ?? '';
        return b64.isEmpty ? null : b64;
      }
    } catch (_) {}
    return null;
  }
}

class NakshaApi {
  NakshaApi._();

  static const String _home = 'https://upbhunaksha.gov.in/';
  static const String _base = 'https://upbhunaksha.gov.in/bhunakshaserver';

  static List<NakshaPlace> parsePlaces(String text) {
    final trimmed = text.trimLeft();
    List<dynamic> array = const [];
    if (trimmed.startsWith('[')) {
      array = jsonDecode(text) as List<dynamic>;
    } else {
      final obj = jsonDecode(text);
      if (obj is Map) {
        for (final v in obj.values) {
          if (v is List) {
            array = v;
            break;
          }
        }
      }
    }
    final places = <NakshaPlace>[];
    for (final raw in array) {
      if (raw is! Map) continue;
      final extra = raw['extraParams'] is Map ? raw['extraParams'] as Map : null;
      if (extra != null && extra.containsKey('hasData') && extra['hasData'] == false) {
        continue;
      }
      final code = raw['code']?.toString().trim() ?? '';
      final name = raw['value']?.toString().trim() ?? '';
      if (code.isEmpty || name.isEmpty) continue;
      places.add(NakshaPlace(
        code,
        name,
        extra?['nameEn']?.toString().trim() ?? '',
      ));
    }
    return places;
  }
}
