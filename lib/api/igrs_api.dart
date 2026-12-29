/// IGRSUP (igrsup.gov.in) public registry index + circle-rate client.
/// Direct 1:1 Dart port of Vrbx84/up-bhulekh Android IgrsApi.kt.
///
/// Includes pinned JSESSIONID node-lottery retry, Struts token extraction,
/// server captcha image loading, captcha verification, HTML table parsing,
/// and circle-rate PDF streaming downloads.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';

class CaptchaWrongException implements Exception {
  @override
  String toString() => 'कैप्चा गलत है। कृपया नया कैप्चा देखकर फिर से डालें।';
}

class PortalServerException implements Exception {
  @override
  String toString() =>
      'IGRSUP पोर्टल ने अस्थायी सर्वर त्रुटि ("Sorry for inconvenience") लौटाई। कृपया वेबसाइट पर भी जांचें।';
}

class _IgrsResp {
  final int code;
  final Uint8List body;
  final String? responseSid;
  final String contentDisposition;

  _IgrsResp(this.code, this.body, this.responseSid, [this.contentDisposition = '']);

  String get text => utf8.decode(body, allowMalformed: true);
}

class IgrsSession {
  final String pagePath;
  String _token = '';
  String? _pinnedSid;

  IgrsSession(this.pagePath);

  static String _encodeForm(Map<String, String> fields) => fields.entries
      .map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
      .join('&');

  static String? _extractSid(List<Cookie> cookies, HttpHeaders headers) {
    for (final c in cookies) {
      if (c.name.toUpperCase() == 'JSESSIONID' && c.value.isNotEmpty) {
        return c.value;
      }
    }
    final rawList = headers['set-cookie'];
    if (rawList != null) {
      final re = RegExp(r'JSESSIONID=([A-Za-z0-9]+)');
      for (final h in rawList) {
        final m = re.firstMatch(h);
        if (m != null) return m.group(1);
      }
    }
    return null;
  }

  Future<_IgrsResp> _request(
    String path, {
    Map<String, String>? fields,
    bool ajax = false,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final uri = Uri.parse('${IgrsApi._base}$path');
      final req = fields != null
          ? await client.postUrl(uri)
          : await client.getUrl(uri);
      req.followRedirects = false;
      req.headers.set('Referer', '${IgrsApi._base}$pagePath');
      req.headers.set(HttpHeaders.userAgentHeader, IgrsApi._ua);
      if (_pinnedSid != null) {
        req.headers.set(HttpHeaders.cookieHeader, 'JSESSIONID=$_pinnedSid');
      }
      if (ajax) {
        req.headers.set('X-Requested-With', 'XMLHttpRequest');
      }
      if (fields != null) {
        req.headers.set(
          HttpHeaders.contentTypeHeader,
          'application/x-www-form-urlencoded; charset=UTF-8',
        );
        final encoded = utf8.encode(_encodeForm(fields));
        req.contentLength = encoded.length;
        req.add(encoded);
      }
      final resp = await req.close().timeout(const Duration(seconds: 30));
      final builder = BytesBuilder(copy: false);
      await for (final chunk in resp) {
        builder.add(chunk);
      }
      final sid = _extractSid(resp.cookies, resp.headers);
      final disp = resp.headers.value('content-disposition') ?? '';
      return _IgrsResp(resp.statusCode, builder.takeBytes(), sid, disp);
    } finally {
      client.close(force: true);
    }
  }

  void _extractToken(String html) {
    final m = RegExp(r'name="token"\s+value="([^"]+)"').firstMatch(html);
    if (m != null && (m.group(1)?.isNotEmpty ?? false)) {
      _token = m.group(1)!;
    }
  }

  Future<_IgrsResp> _untilSameNode({
    int tries = 12,
    required Future<_IgrsResp> Function() block,
  }) async {
    _IgrsResp? last;
    for (int attempt = 0; attempt < tries; attempt++) {
      try {
        final resp = await block();
        last = resp;
        if (resp.code >= 200 &&
            resp.code <= 299 &&
            resp.responseSid == _pinnedSid &&
            resp.body.isNotEmpty) {
          return resp;
        }
      } catch (e) {
        if (attempt == tries - 1 && last == null) rethrow;
      }
      if (attempt < tries - 1) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
      }
    }
    if (last == null) throw StateError('सर्वर से जवाब नहीं मिला');
    return last;
  }

  Future<void> _loadPageOnly() async {
    bool ok = false;
    for (int i = 0; i < 6 && !ok; i++) {
      try {
        final resp = await _request(pagePath);
        if (resp.code >= 200 && resp.code <= 299 && resp.body.isNotEmpty) {
          _pinnedSid = resp.responseSid ?? _pinnedSid;
          _extractToken(resp.text);
          ok = true;
        }
      } catch (_) {}
      if (!ok) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
    }
    if (!ok) throw StateError('सर्वर से जवाब नहीं मिला');
  }

  Future<Uint8List> _fetchCaptchaImage() async {
    final resp = await _untilSameNode(block: () => _request('/CaptchaImageAction'));
    if (resp.code < 200 || resp.code > 299 || resp.body.isEmpty) {
      throw StateError('कैप्चा नहीं मिला (HTTP ${resp.code})');
    }
    if (resp.responseSid != _pinnedSid && resp.responseSid != null) {
      _pinnedSid = resp.responseSid;
    }
    return resp.body;
  }

  /// Registry session primed identically to the browser (district -> SRO -> gaon -> captcha).
  Future<Uint8List> startRegistry({
    required String districtCode,
    required String sroCode,
    required String address,
  }) async {
    await _loadPageOnly();
    await _untilSameNode(
      block: () => _request(
        '/setDistrictCodeAction',
        fields: {'districtCode': districtCode},
        ajax: true,
      ),
    );
    await _untilSameNode(
      block: () => _request(
        '/fehristNEWOderedSroList',
        fields: {'districtCode': districtCode},
      ),
    );
    final gaon = await _untilSameNode(
      block: () => _request(
        '/fehristNEWOderedGaonList',
        fields: {
          'districtCode': districtCode,
          'sroCode': sroCode,
          'propNEWAddress': address,
        },
      ),
    );
    _extractToken(gaon.text);
    return _fetchCaptchaImage();
  }

  /// Circle-rate session primed with Struts token + SRO AJAX + captcha.
  Future<Uint8List> startCircleRate(String districtCode) async {
    await _loadPageOnly();
    try {
      await _untilSameNode(
        tries: 6,
        block: () => _request(
          '/getSroListJson',
          fields: {'districtCode': districtCode},
          ajax: true,
        ),
      );
    } catch (_) {}
    return _fetchCaptchaImage();
  }

  Future<bool?> checkCaptcha(String captcha) async {
    for (int attempt = 0; attempt < 12; attempt++) {
      try {
        final resp = await _request(
          '/checkCaptchaJson',
          fields: {'enteredCaptcha': captcha.trim()},
          ajax: true,
        );
        if (resp.code >= 200 &&
            resp.code <= 299 &&
            resp.responseSid == _pinnedSid) {
          return resp.text.contains('"true"');
        }
      } catch (_) {}
      if (attempt < 11) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
      }
    }
    return null;
  }

  Future<List<RegistryRow>> searchRegistry({
    required String districtCode,
    required String sroCode,
    required String villageCode,
    required String address,
    required String year,
    required String captcha,
    void Function(int attempt)? onAttempt,
  }) async {
    if (await checkCaptcha(captcha) == false) throw CaptchaWrongException();
    final fields = <String, String>{
      'districtCode': districtCode,
      '': 'MaxAutoid',
      'string': '',
      'tehsilCode': '-1',
      'regyears': '',
      'partyName': '',
      'partyFName': '',
      'sroCode': '-1',
      'registrationNo': '0',
      'regyear': '0',
      'propNEWAddress': address,
      'tehsilCode3': sroCode,
      'gaonCode1': villageCode,
      'yearCode': year,
      'enteredCaptcha': captcha.trim(),
      'action:getPropNEWAddDetail': 'विवरण देखें',
    };
    int rightNodeErrors = 0;
    for (int attempt = 0; attempt < 14; attempt++) {
      onAttempt?.call(attempt + 1);
      try {
        final resp = await _request('/fehristNEWOderedGaonList', fields: fields);
        final html = resp.text;
        if (resp.code >= 200 &&
            resp.code <= 299 &&
            !html.contains('Sorry for inconvenience')) {
          if (html.contains('कैप्चा पुनः') || html.contains('कैप्चा अमान्य')) {
            throw CaptchaWrongException();
          }
          return IgrsApi.parseTableRows(html);
        }
        if (resp.responseSid == _pinnedSid) {
          rightNodeErrors++;
          if (rightNodeErrors >= 3) throw PortalServerException();
        }
      } on CaptchaWrongException {
        rethrow;
      } on PortalServerException {
        rethrow;
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    throw PortalServerException();
  }

  Future<List<RateDoc>> circleRateDocs({
    required String districtCode,
    required String sroCode,
    required String captcha,
    void Function(int attempt)? onAttempt,
  }) async {
    if (await checkCaptcha(captcha) == false) throw CaptchaWrongException();
    final fields = <String, String>{
      'districtCode': districtCode,
      'sroOfficeCode': sroCode,
      'enteredCaptcha': captcha.trim(),
      'struts.token.name': 'token',
      'token': _token,
      'action:getUploadRateListDocForUser': 'मूल्यांकन सूची देखें',
    };
    int rightNodeErrors = 0;
    for (int attempt = 0; attempt < 14; attempt++) {
      onAttempt?.call(attempt + 1);
      try {
        final resp = await _request('/getUploadedRateList', fields: fields);
        final html = resp.text;
        if (resp.code >= 200 &&
            resp.code <= 299 &&
            !html.contains('Sorry for inconvenience')) {
          if (html.contains('कैप्चा पुनः') || html.contains('कैप्चा अमान्य')) {
            throw CaptchaWrongException();
          }
          return IgrsApi.parseRateDocs(html);
        }
        if (resp.responseSid == _pinnedSid) {
          rightNodeErrors++;
          if (rightNodeErrors >= 3) throw PortalServerException();
        }
      } on CaptchaWrongException {
        rethrow;
      } on PortalServerException {
        rethrow;
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    throw PortalServerException();
  }
}

class IgrsApi {
  IgrsApi._();

  static const String _base = 'https://igrsup.gov.in/igrsup';
  static const String _ua =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120 Safari/537.36';

  static final Map<String, List<SroOffice>> _sroCache = {};
  static final Map<String, List<IgrsVillage>> _villageCache = {};
  static const int _catalogFreshMs = 30 * 24 * 60 * 60 * 1000;

  static void clearMemCaches() {
    _sroCache.clear();
    _villageCache.clear();
  }

  static IgrsSession registrySession() => IgrsSession('/fehristNEWOderedGaonList');
  static IgrsSession circleRateSession() => IgrsSession('/getUploadedRateList');

  static Future<Map<String, dynamic>> _postJson(
    String path,
    Map<String, String> fields,
  ) async {
    Object? lastError;
    for (int attempt = 0; attempt < 4; attempt++) {
      try {
        return await _postJsonOnce(path, fields);
      } catch (e) {
        lastError = e;
        if (attempt < 3) {
          await Future<void>.delayed(Duration(milliseconds: 600 * (attempt + 1)));
        }
      }
    }
    throw lastError ?? StateError('Request failed');
  }

  static Future<Map<String, dynamic>> _postJsonOnce(
    String path,
    Map<String, String> fields,
  ) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final req = await client.postUrl(Uri.parse('$_base$path'));
      req.headers.set('X-Requested-With', 'XMLHttpRequest');
      req.headers.set('Referer', '$_base/fehristNEWOderedGaonList');
      req.headers.set(HttpHeaders.userAgentHeader, _ua);
      req.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/x-www-form-urlencoded; charset=UTF-8',
      );
      final encoded = utf8.encode(IgrsSession._encodeForm(fields));
      req.contentLength = encoded.length;
      req.add(encoded);
      final resp = await req.close().timeout(const Duration(seconds: 30));
      final text = await utf8.decoder.bind(resp).join();
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw StateError('Server error HTTP ${resp.statusCode}');
      }
      return jsonDecode(text) as Map<String, dynamic>;
    } finally {
      client.close(force: true);
    }
  }

  static Future<List<SroOffice>> sroList(String districtCode) async {
    final mem = _sroCache[districtCode];
    if (mem != null && mem.isNotEmpty) return mem;
    final key = 'igrs_sro:$districtCode';
    final cached = await OfflineCache.instance.get(key);
    List<SroOffice>? diskList;
    if (cached != null) {
      try {
        final arr = jsonDecode(cached.payload) as List<dynamic>;
        diskList = arr
            .whereType<Map>()
            .map((e) => SroOffice.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (diskList.isNotEmpty) {
          _sroCache[districtCode] = diskList;
          final age = DateTime.now().millisecondsSinceEpoch - cached.savedAtMs;
          if (age < _catalogFreshMs) return diskList;
        }
      } catch (_) {}
    }
    try {
      final obj = await _postJson('/fehristNEWSroList', {'districtCode': districtCode});
      final list = obj.entries
          .map((e) => SroOffice(e.key, e.value?.toString() ?? ''))
          .toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      if (list.isNotEmpty) {
        _sroCache[districtCode] = list;
        await OfflineCache.instance.put(
          'igrs_sro',
          key,
          jsonEncode(list.map((e) => e.toJson()).toList()),
          label: 'SRO $districtCode',
        );
      }
      return list;
    } catch (_) {
      if (diskList != null && diskList.isNotEmpty) return diskList;
      rethrow;
    }
  }

  static Future<List<IgrsVillage>> villageList(
    String districtCode,
    String sroCode,
  ) async {
    final cacheKey = '$districtCode|$sroCode';
    final mem = _villageCache[cacheKey];
    if (mem != null && mem.isNotEmpty) return mem;
    final diskKey = 'igrs_village:$cacheKey';
    final cached = await OfflineCache.instance.get(diskKey);
    List<IgrsVillage>? diskList;
    if (cached != null) {
      try {
        final arr = jsonDecode(cached.payload) as List<dynamic>;
        diskList = arr
            .whereType<Map>()
            .map((e) => IgrsVillage.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (diskList.isNotEmpty) {
          _villageCache[cacheKey] = diskList;
          final age = DateTime.now().millisecondsSinceEpoch - cached.savedAtMs;
          if (age < _catalogFreshMs) return diskList;
        }
      } catch (_) {}
    }
    try {
      final obj = await _postJson(
        '/fehristNEWGaonList',
        {'districtCode': districtCode, 'sroCode': sroCode},
      );
      final list = obj.entries
          .map((e) => IgrsVillage(e.key, e.value?.toString() ?? ''))
          .toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      if (list.isNotEmpty) {
        _villageCache[cacheKey] = list;
        await OfflineCache.instance.put(
          'igrs_village',
          diskKey,
          jsonEncode(list.map((e) => e.toJson()).toList()),
          label: 'IGRS ग्राम $cacheKey',
        );
      }
      return list;
    } catch (_) {
      if (diskList != null && diskList.isNotEmpty) return diskList;
      rethrow;
    }
  }

  static String _cleanCell(String raw) => raw
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static List<RegistryRow> parseTableRows(String html) {
    final rows = <RegistryRow>[];
    final rowRe = RegExp(r'<tr[^>]*>([\s\S]*?)</tr>', caseSensitive: false);
    final cellRe = RegExp(r'<t[dh][^>]*>([\s\S]*?)</t[dh]>', caseSensitive: false);
    for (final rm in rowRe.allMatches(html)) {
      final cells = cellRe
          .allMatches(rm.group(1) ?? '')
          .map((cm) => _cleanCell(cm.group(1) ?? ''))
          .toList();
      if (cells.length < 6) continue;
      final joined = cells.join(' ');
      if (joined.contains('पक्षकार का नाम') && joined.contains('पंजीकरण तिथि')) {
        continue;
      }
      if (cells.every((c) => c.isEmpty)) continue;
      rows.add(RegistryRow(cells));
    }
    return rows;
  }

  static List<RateDoc> parseRateDocs(String html) {
    final docs = <RateDoc>[];
    final rowRe = RegExp(r'<tr[^>]*>([\s\S]*?)</tr>', caseSensitive: false);
    String hidden(String row, String name) {
      final m = RegExp('name="$name"\\s+value="([^"]*)"').firstMatch(row);
      return (m?.group(1) ?? '').trim();
    }

    for (final rm in rowRe.allMatches(html)) {
      final row = rm.group(1) ?? '';
      if (!row.contains('getUploadDoc')) continue;
      final from = hidden(row, 'uploadRateListDate');
      final to = hidden(row, 'uploadRateListEndDate');
      final district = hidden(row, 'districtCode');
      final sro = hidden(row, 'sroOfficeCode');
      if (from.isEmpty || district.isEmpty || sro.isEmpty) continue;
      final label = to.isEmpty
          ? 'अवधि: $from से अब तक (वर्तमान सूची)'
          : 'अवधि: $from से $to';
      docs.add(RateDoc(
        label: label,
        districtCode: district,
        sroCode: sro,
        fromDate: from,
        toDate: to,
      ));
    }
    if (docs.isNotEmpty) {
      final seen = <String>{};
      return docs.where((d) => seen.add('${d.districtCode}|${d.sroCode}|${d.fromDate}')).toList();
    }
    return parsePdfLinks(html);
  }

  static List<RateDoc> parsePdfLinks(String html) {
    final docs = <RateDoc>[];
    final linkRe = RegExp(r'<a[^>]+href="([^"]+)"[^>]*>([\s\S]*?)</a>', caseSensitive: false);
    for (final m in linkRe.allMatches(html)) {
      final href = (m.group(1) ?? '').trim();
      final label = _cleanCell(m.group(2) ?? '');
      final lower = href.toLowerCase();
      if (!lower.contains('.pdf') &&
          !lower.contains('download') &&
          !lower.contains('getupload') &&
          !lower.contains('rate')) {
        continue;
      }
      if (href.startsWith('#') || href.startsWith('javascript')) continue;
      final url = href.startsWith('http')
          ? href
          : href.startsWith('/')
              ? 'https://igrsup.gov.in$href'
              : '$_base/$href';
      docs.add(RateDoc(
        label: label.isEmpty ? 'मूल्यांकन सूची PDF' : label,
        url: url,
      ));
    }
    final seen = <String>{};
    return docs.where((d) => seen.add(d.url)).toList();
  }

  /// Download one circle-rate PDF and return (bytes, safeFileName).
  static Future<MapEntry<Uint8List, String>> downloadRateDoc(RateDoc doc) async {
    Object? lastError;
    for (int attempt = 0; attempt < 4; attempt++) {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      try {
        final HttpClientRequest req;
        if (doc.fromDate.isNotEmpty) {
          req = await client.postUrl(Uri.parse('$_base/getUploadRateListDocAction'));
          req.headers.set('Referer', '$_base/getUploadedRateList');
          req.headers.set(HttpHeaders.userAgentHeader, _ua);
          req.headers.set(
            HttpHeaders.contentTypeHeader,
            'application/x-www-form-urlencoded; charset=UTF-8',
          );
          final body = utf8.encode(IgrsSession._encodeForm({
            'districtCode': doc.districtCode,
            'sroOfficeCode': doc.sroCode,
            'uploadRateListDate': doc.fromDate,
          }));
          req.contentLength = body.length;
          req.add(body);
        } else {
          req = await client.getUrl(Uri.parse(doc.url));
          req.headers.set(HttpHeaders.userAgentHeader, _ua);
        }
        final resp = await req.close().timeout(const Duration(seconds: 120));
        final builder = BytesBuilder(copy: false);
        await for (final chunk in resp) {
          builder.add(chunk);
        }
        final bytes = builder.takeBytes();
        final isPdf = bytes.length > 4 &&
            bytes[0] == 0x25 && // %
            bytes[1] == 0x50 && // P
            bytes[2] == 0x44 && // D
            bytes[3] == 0x46; // F
        if (resp.statusCode < 200 || resp.statusCode >= 300 || !isPdf) {
          throw StateError('PDF नहीं मिला (HTTP ${resp.statusCode})');
        }
        final disp = resp.headers.value('content-disposition') ?? '';
        final sm = RegExp(r'filename="?([^";]+)').firstMatch(disp);
        final serverName = sm?.group(1)?.trim();
        final rawName = (serverName != null && serverName.toLowerCase().endsWith('.pdf'))
            ? serverName
            : 'RateList_${doc.sroCode}_${doc.fromDate}.pdf';
        final safeName = rawName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
        return MapEntry(bytes, safeName);
      } catch (e) {
        lastError = e;
        if (attempt < 3) {
          await Future<void>.delayed(Duration(milliseconds: 700 * (attempt + 1)));
        }
      } finally {
        client.close(force: true);
      }
    }
    throw lastError ?? StateError('PDF डाउनलोड विफल हुआ');
  }
}
