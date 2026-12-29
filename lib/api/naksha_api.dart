/// upbhunaksha.gov.in public API client (no login, no captcha).
/// Direct 1:1 Dart port of Vrbx84/up-bhulekh Android NakshaApi.kt.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';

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
    final cacheKey = 'naksha_lvl:$level:$codes';
    final cached = await OfflineCache.instance.get(cacheKey);
    List<NakshaPlace>? diskList;
    if (cached != null) {
      try {
        final arr = jsonDecode(cached.payload) as List<dynamic>;
        diskList = arr
            .whereType<Map>()
            .map((e) => NakshaPlace.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (diskList.isNotEmpty) {
          final age = DateTime.now().millisecondsSinceEpoch - cached.savedAtMs;
          if (age < 30 * 24 * 60 * 60 * 1000) return diskList;
        }
      } catch (_) {}
    }
    try {
      await _prime();
      final encoded =
          'level=${Uri.encodeQueryComponent('$level')}&codes=${Uri.encodeQueryComponent(codes)}';
      final text = await _execute(
        url: Uri.parse('${NakshaApi._base}/masterdata/levelvalue'),
        method: 'POST',
        contentType: 'application/x-www-form-urlencoded; charset=UTF-8',
        body: encoded,
      );
      final places = NakshaApi.parsePlaces(text);
      if (places.isNotEmpty) {
        await OfflineCache.instance.put(
          'naksha_meta',
          cacheKey,
          jsonEncode(places.map((e) => e.toJson()).toList()),
          label: 'नक्शा स्तर $level',
        );
      }
      return places;
    } catch (_) {
      if (diskList != null && diskList.isNotEmpty) return diskList;
      rethrow;
    }
  }

  /// Plain-text plot info (khata, area, owner, etc.).
  Future<String> plotInfo(String gisCode, String plotNo) async {
    final cleanPlot = plotNo.trim();
    final key = 'naksha_info:$gisCode|$cleanPlot';
    try {
      await _prime();
      final jsonBody = jsonEncode({'gisCode': gisCode, 'plotNo': cleanPlot});
      final text = await _execute(
        url: Uri.parse('${NakshaApi._base}/MapInfo/getPlotInfo'),
        method: 'POST',
        contentType: 'application/json; charset=UTF-8',
        body: jsonBody,
      );
      final trimmed = text.trim();
      if (trimmed.isNotEmpty) {
        await OfflineCache.instance.put(
          'naksha',
          key,
          trimmed,
          label: 'गाटा $cleanPlot ($gisCode)',
        );
      }
      return trimmed;
    } catch (_) {
      final cached = await OfflineCache.instance.get(key);
      if (cached != null && cached.payload.trim().isNotEmpty) {
        return cached.payload;
      }
      rethrow;
    }
  }

  /// Base64 PNG of the plot map, or null if unavailable.
  Future<String?> plotImageBase64(String gisCode, String plotNo) async {
    final cleanPlot = plotNo.trim();
    final imgKey = 'naksha_img:$gisCode|$cleanPlot';
    try {
      await _prime();
      final url = Uri.https('upbhunaksha.gov.in', '/bhunakshaserver/api/plots', {
        'gisCode': gisCode,
        'plotNo': cleanPlot,
        'type': 'plot',
      });
      final text = await _execute(url: url);
      final obj = jsonDecode(text);
      if (obj is Map) {
        final b64 = obj['imageBase64']?.toString().trim() ?? '';
        if (b64.isEmpty) return null;
        final cleaned = (b64.contains(',') ? b64.split(',').last : b64)
            .replaceAll(RegExp(r'\s+'), '');
        try {
          final pngBytes = base64Decode(cleaned);
          if (pngBytes.isNotEmpty) {
            await OfflineCache.instance.putBytes(
              'naksha_img',
              imgKey,
              pngBytes,
              label: 'नक्शा गाटा $cleanPlot',
            );
          }
        } catch (_) {}
        return b64;
      }
      return null;
    } catch (_) {
      final cachedImg = await OfflineCache.instance.getBytes(imgKey);
      if (cachedImg != null && cachedImg.bytes.isNotEmpty) {
        return base64Encode(cachedImg.bytes);
      }
      return null;
    }
  }

  /// Fetches plot info + optional PNG bytes with explicit offline fallback metadata.
  Future<({String info, Uint8List? imageBytes, bool fromCache, int savedAtMs})>
      fetchPlotWithMeta(String gisCode, String plotNo) async {
    final cleanPlot = plotNo.trim();
    final infoKey = 'naksha_info:$gisCode|$cleanPlot';
    final imgKey = 'naksha_img:$gisCode|$cleanPlot';
    try {
      await _prime();
      final jsonBody = jsonEncode({'gisCode': gisCode, 'plotNo': cleanPlot});
      final infoRaw = await _execute(
        url: Uri.parse('${NakshaApi._base}/MapInfo/getPlotInfo'),
        method: 'POST',
        contentType: 'application/json; charset=UTF-8',
        body: jsonBody,
      );
      final info = infoRaw.trim();
      if (info.isNotEmpty) {
        await OfflineCache.instance.put(
          'naksha',
          infoKey,
          info,
          label: 'गाटा $cleanPlot ($gisCode)',
        );
      }
      Uint8List? pngBytes;
      try {
        final imgUrl = Uri.https('upbhunaksha.gov.in', '/bhunakshaserver/api/plots', {
          'gisCode': gisCode,
          'plotNo': cleanPlot,
          'type': 'plot',
        });
        final imgText = await _execute(url: imgUrl);
        final obj = jsonDecode(imgText);
        if (obj is Map) {
          final b64 = obj['imageBase64']?.toString().trim() ?? '';
          if (b64.isNotEmpty) {
            final cleaned = (b64.contains(',') ? b64.split(',').last : b64)
                .replaceAll(RegExp(r'\s+'), '');
            pngBytes = base64Decode(cleaned);
            if (pngBytes.isNotEmpty) {
              await OfflineCache.instance.putBytes(
                'naksha_img',
                imgKey,
                pngBytes,
                label: 'नक्शा गाटा $cleanPlot',
              );
            }
          }
        }
      } catch (_) {
        final cachedImg = await OfflineCache.instance.getBytes(imgKey);
        pngBytes = cachedImg?.bytes;
      }
      return (
        info: info,
        imageBytes: pngBytes,
        fromCache: false,
        savedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
    } catch (_) {
      final cached = await loadCachedPlot(gisCode, cleanPlot);
      if (cached != null) {
        return (
          info: cached.info ?? '',
          imageBytes: cached.imageBytes,
          fromCache: true,
          savedAtMs: cached.savedAtMs,
        );
      }
      rethrow;
    }
  }

  static Future<({String? info, Uint8List? imageBytes, int savedAtMs})?>
      loadCachedPlot(String gisCode, String plotNo) async {
    final cleanPlot = plotNo.trim();
    final infoEntry = await OfflineCache.instance.get('naksha_info:$gisCode|$cleanPlot');
    final imgEntry = await OfflineCache.instance.getBytes('naksha_img:$gisCode|$cleanPlot');
    if (infoEntry == null && imgEntry == null) return null;
    final savedAt = (imgEntry?.savedAtMs ?? 0) > (infoEntry?.savedAtMs ?? 0)
        ? (imgEntry?.savedAtMs ?? 0)
        : (infoEntry?.savedAtMs ?? 0);
    return (
      info: infoEntry?.payload,
      imageBytes: imgEntry?.bytes,
      savedAtMs: savedAt,
    );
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
