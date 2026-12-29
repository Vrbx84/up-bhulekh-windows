/// UP Bhulekh portal (upbhulekh.gov.in) public API client.
/// Direct 1:1 Dart port of Vrbx84/up-bhulekh Android BhulekhApi.kt.
///
/// Protocol:
///  1. POST /PublicBhuApi/api/edata with AES-256-CBC encrypted guest login -> JWT (1 hour)
///  2. Subsequent POST calls send "Authorization: Bearer <jwt>" and {"edata": encryptText1(json)}
///     where each inner field value is separately AES-128-CBC encrypted using
///     a zero-padded 16-byte key/IV derived from SHA-256(jwt).substring(2, 9).
///  3. Responses are {"edata": "..."} decrypted with AES-256-CBC.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pointycastle/export.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';

class _NonRetryable implements Exception {
  final String message;
  _NonRetryable(this.message);
  @override
  String toString() => message;
}

class _CacheEntry {
  final int savedAtMs;
  final String text;
  _CacheEntry(this.savedAtMs, this.text);
}

class _HttpResp {
  final int code;
  final String body;
  _HttpResp(this.code, this.body);
}

class BhulekhApi {
  BhulekhApi._();
  static final BhulekhApi instance = BhulekhApi._();

  static const String _base = 'https://upbhulekh.gov.in/PublicBhuApi/api';
  static const int _hour = 60 * 60 * 1000;
  static const int _day = 24 * _hour;

  static final Uint8List _key1 =
      Uint8List.fromList(ascii.encode('12345678901234567890123456789012'));
  static final Uint8List _iv1 =
      Uint8List.fromList(ascii.encode('1234567890123456'));

  final Random _random = Random();
  final Map<String, _CacheEntry> _memCache = {};
  final Map<String, Future<String>> _inFlight = {};

  String? _jwt;
  int _jwtExpMs = 0;
  String _hashed = '';
  Future<void>? _loginFuture;
  Directory? _cacheDir;
  bool _initialized = false;

  /// Hardcoded 75 UP districts matching the portal Angular bundle.
  static const List<District> districts = [
    District('137', 'अमरोहा', 'Amroha'),
    District('203', 'अमेठी', 'Amethi'),
    District('178', 'अम्बेडकरनगर', 'Ambedkar Nagar'),
    District('177', 'अयोध्या', 'Ayodhya'),
    District('143', 'अलीगढ़', 'Aligarh'),
    District('146', 'आगरा', 'Agra'),
    District('191', 'आजमगढ', 'Azamgarh'),
    District('161', 'इटावा', 'Etawah'),
    District('156', 'उन्नाव', 'Unnao'),
    District('201', 'एटा', 'Etah'),
    District('162', 'औरैया', 'Auraiya'),
    District('160', 'कन्नौज', 'Kannauj'),
    District('163', 'कानपुर देहात', 'Kanpur Dehat'),
    District('164', 'कानपुर नगर', 'Kanpur Nagar'),
    District('202', 'कासगंज', 'Kasganj'),
    District('189', 'कुशीनगर', 'Kushinagar'),
    District('174', 'कौशाम्बी', 'Kaushambi'),
    District('153', 'खीरी', 'Kheri'),
    District('140', 'गाजियाबाद', 'Ghaziabad'),
    District('195', 'गाजीपुर', 'Ghazipur'),
    District('183', 'गोंडा', 'Gonda'),
    District('188', 'गोरखपुर', 'Gorakhpur'),
    District('141', 'गौतम बुद्ध नगर', 'Gautam Buddha Nagar'),
    District('196', 'चन्दौली', 'Chandauli'),
    District('171', 'चित्रकूट', 'Chitrakoot'),
    District('165', 'जालौन', 'Jalaun'),
    District('194', 'जौनपुर', 'Jaunpur'),
    District('166', 'झांसी', 'Jhansi'),
    District('190', 'देवरिया', 'Deoria'),
    District('151', 'पीलीभीत', 'Pilibhit'),
    District('173', 'प्रतापगढ', 'Pratapgarh'),
    District('175', 'प्रयागराज', 'Prayagraj'),
    District('172', 'फतेहपुर', 'Fatehpur'),
    District('159', 'फर्रूखाबाद', 'Farrukhabad'),
    District('147', 'फिरोजाबाद', 'Firozabad'),
    District('149', 'बदायूँ', 'Budaun'),
    District('150', 'बरेली', 'Bareilly'),
    District('182', 'बलरामपुर', 'Balrampur'),
    District('193', 'बलिया', 'Ballia'),
    District('185', 'बस्ती', 'Basti'),
    District('180', 'बहराइच', 'Bahraich'),
    District('139', 'बागपत', 'Baghpat'),
    District('170', 'बाँदा', 'Banda'),
    District('176', 'बाराबंकी', 'Bara Banki'),
    District('134', 'बिजनौर', 'Bijnor'),
    District('142', 'बुलन्द शहर', 'Bulandshahr'),
    District('198', 'भदोही', 'Bhadohi'),
    District('192', 'मऊ', 'Mau'),
    District('145', 'मथुरा', 'Mathura'),
    District('187', 'महाराजगंज', 'Mahrajganj'),
    District('169', 'महोबा', 'Mahoba'),
    District('199', 'मिर्जापुर', 'Mirzapur'),
    District('133', 'मुजफफर नगर', 'Muzaffarnagar'),
    District('135', 'मुरादाबाद', 'Moradabad'),
    District('138', 'मेरठ', 'Meerut'),
    District('148', 'मैनपुरी', 'Mainpuri'),
    District('136', 'रामपुर', 'Rampur'),
    District('158', 'रायबरेली', 'Rae Bareli'),
    District('157', 'लखनऊ', 'Lucknow'),
    District('167', 'ललितपुर', 'Lalitpur'),
    District('197', 'वाराणसी', 'Varanasi'),
    District('206', 'शामली', 'Shamli'),
    District('152', 'शाहजहांपुर', 'Shahjahanpur'),
    District('181', 'श्रावस्ती', 'Shrawasti'),
    District('186', 'सन्तकबीर नगर', 'Sant Kabir Nagar'),
    District('205', 'सम्भल', 'Sambhal'),
    District('132', 'सहारनपुर', 'Saharanpur'),
    District('184', 'सिद्धार्थनगर', 'Siddharthnagar'),
    District('154', 'सीतापुर', 'Sitapur'),
    District('179', 'सुल्तानपुर', 'Sultanpur'),
    District('200', 'सोनभद्र', 'Sonbhadra'),
    District('168', 'हमीरपुर', 'Hamirpur'),
    District('155', 'हरदोई', 'Hardoi'),
    District('144', 'हाथरस', 'Hathras'),
    District('204', 'हापुड़', 'Hapur'),
  ];

  /// Restore cached JWT and initialize disk cache directory.
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedJwt = prefs.getString('bhulekh_api_jwt');
      final savedExp = prefs.getInt('bhulekh_api_jwt_exp') ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;
      if (savedJwt != null && savedJwt.isNotEmpty && savedExp > now + 5 * 60 * 1000) {
        _jwt = savedJwt;
        _jwtExpMs = savedExp;
        _hashed = _hashOf(savedJwt);
      }
    } catch (_) {}

    try {
      final supportDir = await getApplicationSupportDirectory();
      final dir = Directory(p.join(supportDir.path, 'apicache'));
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _cacheDir = dir;
    } catch (_) {}
  }

  /// Warm up guest JWT in background so the first request skips login latency.
  void warmUp() {
    unawaited(_ensureLogin().catchError((_) {}));
  }

  /// Clear cached API responses only, preserving the active JWT session.
  Future<void> clearApiCacheOnly() async {
    _memCache.clear();
    try {
      if (_cacheDir != null && await _cacheDir!.exists()) {
        await _cacheDir!.delete(recursive: true);
        await _cacheDir!.create(recursive: true);
      }
    } catch (_) {}
  }

  /// Clear cached API responses and JWT.
  Future<void> clearCache() async {
    await clearApiCacheOnly();
    _jwt = null;
    _jwtExpMs = 0;
    _hashed = '';
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('bhulekh_api_jwt');
      await prefs.remove('bhulekh_api_jwt_exp');
    } catch (_) {}
  }

  /// Returns item count and byte size of `apicache/` disk responses.
  Future<({int itemCount, int totalBytes})> cacheStats() async {
    await init();
    final dir = _cacheDir;
    if (dir == null || !await dir.exists()) {
      return (itemCount: 0, totalBytes: 0);
    }
    var count = 0;
    var bytes = 0;
    try {
      await for (final ent in dir.list()) {
        if (ent is File && ent.path.endsWith('.txt')) {
          final st = await ent.stat();
          count++;
          bytes += st.size;
        }
      }
    } catch (_) {}
    return (itemCount: count, totalBytes: bytes);
  }

  // ---- Crypto (matches portal JS & BhulekhApi.kt) ----

  Uint8List _aesCbc(bool encrypt, Uint8List key, Uint8List iv, Uint8List input) {
    final cipher = PaddedBlockCipherImpl(
      PKCS7Padding(),
      CBCBlockCipher(AESEngine()),
    );
    final params =
        PaddedBlockCipherParameters<CipherParameters?, CipherParameters?>(
      ParametersWithIV<KeyParameter>(KeyParameter(key), iv),
      null,
    );
    cipher.init(encrypt, params);
    return cipher.process(input);
  }

  String _encryptText1(String plain) {
    final encrypted = _aesCbc(true, _key1, _iv1, Uint8List.fromList(utf8.encode(plain)));
    return base64Encode(encrypted);
  }

  String _decryptText1(String encoded) {
    final cleaned = encoded.replaceAll(RegExp(r'\s+'), '');
    final raw = base64Decode(cleaned);
    final decrypted = _aesCbc(false, _key1, _iv1, Uint8List.fromList(raw));
    return utf8.decode(decrypted);
  }

  String _hashOf(String token) {
    final hex = sha256.convert(utf8.encode(token)).toString();
    return hex.substring(2, 9);
  }

  String _encryptField(String value, String hashedSnapshot) {
    final key = Uint8List(16);
    final hashedBytes = ascii.encode(hashedSnapshot);
    final count = min(hashedBytes.length, 16);
    for (int i = 0; i < count; i++) {
      key[i] = hashedBytes[i];
    }
    final encrypted = _aesCbc(true, key, key, Uint8List.fromList(utf8.encode(value)));
    return base64Encode(encrypted)
        .replaceAll('+', '-')
        .replaceAll('/', '_')
        .replaceAll(RegExp(r'=+$'), '');
  }

  String _genCustomString(String secret) {
    final now = DateTime.now();
    final dd = now.day.toString().padLeft(2, '0');
    final mm = now.month.toString().padLeft(2, '0');
    final yy = (now.year % 100).toString().padLeft(2, '0');
    return '${_random.nextInt(1000000)}:$secret:$dd/$mm/$yy';
  }

  int _jwtExpiryMs(String token) {
    try {
      final parts = token.split('.');
      final payload = parts[1];
      final decoded = utf8.decode(base64Url.decode(base64Url.normalize(payload)));
      final map = jsonDecode(decoded) as Map<String, dynamic>;
      final exp = (map['exp'] as num?)?.toInt();
      if (exp != null && exp > 0) return exp * 1000;
    } catch (_) {}
    return DateTime.now().millisecondsSinceEpoch + 50 * 60 * 1000;
  }

  // ---- HTTP Transport ----

  Future<_HttpResp> _rawPost(String path, String bodyJson, String? token) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final req = await client.postUrl(Uri.parse('$_base$path'));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8');
      req.headers.set('Origin', 'https://upbhulekh.gov.in');
      req.headers.set('Referer', 'https://upbhulekh.gov.in/');
      req.headers.set(
        HttpHeaders.userAgentHeader,
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120 Safari/537.36',
      );
      if (token != null) {
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      final bytes = utf8.encode(bodyJson);
      req.contentLength = bytes.length;
      req.add(bytes);
      final resp = await req.close().timeout(const Duration(seconds: 30));
      final text = await utf8.decoder.bind(resp).join();
      return _HttpResp(resp.statusCode, text);
    } finally {
      client.close(force: true);
    }
  }

  bool _jwtValid() =>
      _jwt != null &&
      _jwtExpMs > DateTime.now().millisecondsSinceEpoch + 60 * 1000;

  Future<void> _ensureLogin({bool force = false}) async {
    if (!force && _jwtValid()) return;
    if (_loginFuture != null) {
      await _loginFuture;
      if (!force && _jwtValid()) return;
    }
    final completer = Completer<void>();
    _loginFuture = completer.future;
    try {
      if (force) {
        _jwt = null;
        _jwtExpMs = 0;
      }
      await _loginLocked();
      completer.complete();
    } catch (e, st) {
      completer.completeError(e, st);
      rethrow;
    } finally {
      _loginFuture = null;
    }
  }

  Future<void> _loginLocked() async {
    Object? lastError;
    for (int attempt = 0; attempt < 6; attempt++) {
      try {
        final payload = jsonEncode({
          'userName': _genCustomString('fgfgsdfiutrgkdfgdhgkdfkgkjgdh'),
          'passWord': _genCustomString('fghkjfghuyrtigvxcvbjgfghdgsdgdfg'),
          'userTypeId': '',
        });
        final body = jsonEncode({'edata': _encryptText1(payload)});
        final resp = await _rawPost('/edata', body, null);
        if (resp.code == 200) {
          final outer = jsonDecode(resp.body) as Map<String, dynamic>;
          final innerText = _decryptText1(outer['edata']?.toString() ?? '');
          final inner = jsonDecode(innerText) as Map<String, dynamic>;
          final token = inner['jwt']?.toString() ?? '';
          if (token.isEmpty) {
            throw StateError('Empty JWT in login response');
          }
          _jwt = token;
          _jwtExpMs = _jwtExpiryMs(token);
          _hashed = _hashOf(token);
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('bhulekh_api_jwt', token);
            await prefs.setInt('bhulekh_api_jwt_exp', _jwtExpMs);
          } catch (_) {}
          return;
        }
        lastError = StateError('Login failed (HTTP ${resp.code})');
        if (resp.code >= 400 && resp.code <= 499) throw _NonRetryable(lastError.toString());
      } on _NonRetryable {
        rethrow;
      } catch (e) {
        lastError = e;
      }
      if (attempt < 5) {
        await Future<void>.delayed(Duration(milliseconds: 200 + _random.nextInt(200)));
      }
    }
    throw lastError ?? StateError('Login failed');
  }

  String _requestKey(String path, Map<String, String> fields) {
    final keys = fields.keys.toList()..sort();
    final joined = keys.map((k) => '$k=${fields[k]}').join('&');
    return '$path|$joined';
  }

  Future<String> _deduped(String key, Future<String> Function() fn) {
    final existing = _inFlight[key];
    if (existing != null) return existing;
    final future = fn();
    _inFlight[key] = future;
    return future.whenComplete(() => _inFlight.remove(key));
  }

  Future<String> _call(String path, Map<String, String> fields) {
    final key = _requestKey(path, fields);
    return _deduped(key, () async {
      Object? lastError;
      int relogins = 0;
      for (int attempt = 0; attempt < 12; attempt++) {
        try {
          await _ensureLogin();
          final token = _jwt;
          final hashedSnapshot = _hashed;
          final inner = <String, String>{};
          fields.forEach((k, v) {
            inner[k] = _encryptField(v, hashedSnapshot);
          });
          final body = jsonEncode({'edata': _encryptText1(jsonEncode(inner))});
          final resp = await _rawPost(path, body, token);
          if (resp.code == 200) {
            final outer = jsonDecode(resp.body) as Map<String, dynamic>;
            return _decryptText1(outer['edata']?.toString() ?? '');
          } else if (resp.code == 401 || resp.code == 403) {
            if (relogins >= 2) throw _NonRetryable('Server error HTTP ${resp.code}');
            relogins++;
            await _ensureLogin(force: true);
          } else if (resp.code >= 500 && resp.code <= 599) {
            lastError = StateError('Server error HTTP ${resp.code}');
          } else {
            throw _NonRetryable('Server error HTTP ${resp.code}');
          }
        } on _NonRetryable {
          rethrow;
        } catch (e) {
          lastError = e;
        }
        if (attempt < 11) {
          await Future<void>.delayed(Duration(milliseconds: 200 + _random.nextInt(200)));
        }
      }
      throw lastError ?? StateError('Request failed');
    });
  }

  // ---- Response Cache (memory + disk) ----

  File? _cacheFile(String key) {
    final dir = _cacheDir;
    if (dir == null) return null;
    final name = sha256.convert(utf8.encode(key)).toString();
    return File(p.join(dir.path, '$name.txt'));
  }

  Future<_CacheEntry?> _readCache(String key, bool disk) async {
    final mem = _memCache[key];
    if (mem != null) return mem;
    if (!disk) return null;
    try {
      final file = _cacheFile(key);
      if (file == null || !await file.exists()) return null;
      final text = await file.readAsString(encoding: utf8);
      final nl = text.indexOf('\n');
      if (nl <= 0) return null;
      final ts = int.tryParse(text.substring(0, nl));
      if (ts == null) return null;
      final entry = _CacheEntry(ts, text.substring(nl + 1));
      _memCache[key] = entry;
      return entry;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCache(String key, String text, bool disk) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    _memCache[key] = _CacheEntry(now, text);
    if (!disk) return;
    try {
      final file = _cacheFile(key);
      if (file == null) return;
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString('$now\n$text', encoding: utf8);
      try {
        await tmp.rename(file.path);
      } catch (_) {
        await file.writeAsString('$now\n$text', encoding: utf8);
        if (await tmp.exists()) await tmp.delete();
      }
    } catch (_) {}
  }

  Future<String> _cachedCall(
    String path,
    Map<String, String> fields, {
    required int freshMs,
    required int staleMs,
    bool disk = true,
  }) async {
    await init();
    final key = _requestKey(path, fields);
    final cached = await _readCache(key, disk);
    if (cached != null) {
      final age = DateTime.now().millisecondsSinceEpoch - cached.savedAtMs;
      if (age < freshMs) return cached.text;
      if (age < staleMs) {
        unawaited(_call(path, fields).then((t) => _writeCache(key, t, disk)).catchError((_) {}));
        return cached.text;
      }
    }
    try {
      final text = await _call(path, fields);
      await _writeCache(key, text, disk);
      return text;
    } catch (_) {
      // Offline-Fallback: return expired cached entry rather than failing.
      if (cached != null) return cached.text;
      rethrow;
    }
  }

  // ---- Prefetch helpers ----

  void prefetchTehsils(String districtCode) {
    unawaited(tehsils(districtCode).catchError((_) => <Tehsil>[]));
  }

  void prefetchVillages(String districtCode, String tehsilCode) {
    unawaited(villages(districtCode, tehsilCode).catchError((_) => <Village>[]));
  }

  void prefetchOwners(String districtCode, String villageCode) {
    unawaited(allOwners(districtCode, villageCode).catchError((_) => <Owner>[]));
  }

  void prefetchFasli(String villageCode, String districtCode) {
    unawaited(currentFasli(villageCode, districtCode).catchError((_) => ''));
  }

  // ---- Public API ----

  Future<List<Tehsil>> tehsils(String districtCode) async {
    final text = await _cachedCall(
      '/tehsils',
      {'districtCode': districtCode},
      freshMs: 30 * _day,
      staleMs: 90 * _day,
    );
    final arr = jsonDecode(text) as List<dynamic>;
    final list = arr.map((item) {
      final o = item as Map<String, dynamic>;
      return Tehsil(
        o['tehsil_code_census']?.toString() ?? '',
        o['tname']?.toString() ?? '',
        o['tname_eng']?.toString() ?? '',
      );
    }).toList();
    list.sort((a, b) => a.hindi.compareTo(b.hindi));
    return list;
  }

  Future<List<Village>> villages(String districtCode, String tehsilCode) async {
    final text = await _cachedCall(
      '/villagesRtk',
      {'districtCode': districtCode, 'tehsilCode': tehsilCode},
      freshMs: 30 * _day,
      staleMs: 90 * _day,
    );
    final arr = jsonDecode(text) as List<dynamic>;
    final list = arr.map((item) {
      final o = item as Map<String, dynamic>;
      return Village(
        o['village_code_census']?.toString() ?? '',
        o['vname']?.toString() ?? '',
        o['vname_eng']?.toString() ?? '',
        o['pname']?.toString() ?? '',
      );
    }).toList();
    list.sort((a, b) => a.hindi.compareTo(b.hindi));
    return list;
  }

  Future<String> currentFasli(String villageCode, String districtCode) async {
    try {
      final text = await _cachedCall(
        '/fasli',
        {'villageCode': villageCode, 'districtCode': districtCode},
        freshMs: 12 * _hour,
        staleMs: 7 * _day,
      );
      final obj = jsonDecode(text) as Map<String, dynamic>;
      final fasal = obj['fasal'] as List<dynamic>?;
      if (fasal != null && fasal.isNotEmpty) {
        final first = fasal.first as Map<String, dynamic>;
        return '${first['new_part1'] ?? ''}-${first['new_part2'] ?? ''}';
      }
      return '';
    } catch (_) {
      return '';
    }
  }

  List<RecordRow> _parseRecords(String text) {
    final arr = jsonDecode(text) as List<dynamic>;
    return arr.map((item) {
      final o = item as Map<String, dynamic>;
      final nameStr = o['name']?.toString() ?? '';
      final fatherStr = o['father']?.toString() ?? '';
      return RecordRow(
        name: nameStr.trim().isEmpty ? null : nameStr,
        father: fatherStr.trim().isEmpty ? null : fatherStr,
        khata: o['khata_number']?.toString() ?? '',
        khasra: o['khasra_no']?.toString() ?? '',
        area: o['area']?.toString() ?? '',
        uniqueCode: o['unique_code']?.toString() ?? '',
      );
    }).toList();
  }

  Future<List<RecordRow>> searchByGata(
    String districtCode,
    String villageCode,
    String gata,
  ) async {
    final text = await _cachedCall(
      '/uniqueCode',
      {
        'villageCodeCensus': villageCode,
        'khataNumber': gata.trim(),
        'eDCC': districtCode,
      },
      freshMs: 2 * _hour,
      staleMs: 30 * _day,
      disk: true,
    );
    return _parseRecords(text);
  }

  Future<List<RecordRow>> searchByKhata(
    String districtCode,
    String villageCode,
    String khata,
  ) async {
    final text = await _cachedCall(
      '/uniqueCodek',
      {
        'villageCode': villageCode,
        'khataNumber': khata.trim().padLeft(5, '0'),
        'districtCode': districtCode,
      },
      freshMs: 2 * _hour,
      staleMs: 30 * _day,
      disk: true,
    );
    return _parseRecords(text);
  }

  Future<List<RecordRow>> searchByName(
    String districtCode,
    String villageCode,
    String name,
  ) async {
    final text = await _cachedCall(
      '/uniqueCoden',
      {
        'villageCode': villageCode,
        'name': name.trim(),
        'districtCode': districtCode,
      },
      freshMs: 2 * _hour,
      staleMs: 30 * _day,
      disk: true,
    );
    return _parseRecords(text);
  }

  Future<List<Owner>> allOwners(String districtCode, String villageCode) async {
    final text = await _cachedCall(
      '/ownerMasterDetails',
      {'villageCode': villageCode, 'districtCode': districtCode},
      freshMs: 6 * _hour,
      staleMs: 7 * _day,
    );
    final arr = jsonDecode(text) as List<dynamic>;
    return arr.map((item) {
      final o = item as Map<String, dynamic>;
      return Owner(o['name']?.toString() ?? '', o['father']?.toString() ?? '');
    }).toList();
  }

  Future<List<RecordRow>> ownerRecords(
    String districtCode,
    String villageCode,
    String ownerName,
  ) async {
    final text = await _cachedCall(
      '/getOwnerDetails',
      {
        'ownerName': ownerName,
        'villageCode': villageCode,
        'districtCode': districtCode,
      },
      freshMs: 2 * _hour,
      staleMs: 30 * _day,
      disk: true,
    );
    return _parseRecords(text);
  }

  Future<RorDetail> rorDetail({
    required String districtCode,
    required String tehsilCode,
    required String villageCode,
    required String khata,
    required String uniqueCode,
    bool forceRefresh = false,
  }) async {
    String text;
    if (forceRefresh) {
      await init();
      final fields = {
        'tehsilCode': tehsilCode,
        'villageCode': villageCode,
        'khataNumber': khata,
        'uniqueCode': uniqueCode,
        'districtCode': districtCode,
      };
      text = await _call('/ror', fields);
      await _writeCache(_requestKey('/ror', fields), text, true);
    } else {
      text = await _cachedCall(
        '/ror',
        {
          'tehsilCode': tehsilCode,
          'villageCode': villageCode,
          'khataNumber': khata,
          'uniqueCode': uniqueCode,
          'districtCode': districtCode,
        },
        freshMs: 2 * _hour,
        staleMs: 30 * _day,
        disk: true,
      );
    }
    final obj = jsonDecode(text) as Map<String, dynamic>;

    final khasras = <MapEntry<String, String>>[];
    final khasraDetails = <RorKhasra>[];
    final khasraList = obj['khasra'];
    if (khasraList is List) {
      for (final item in khasraList) {
        if (item is! Map) continue;
        final o = Map<String, dynamic>.from(item);
        khasras.add(MapEntry(o['khasra_no']?.toString() ?? '', o['area']?.toString() ?? ''));
        khasraDetails.add(RorKhasra(
          khasra: o['khasra_no']?.toString() ?? '',
          area: o['area']?.toString() ?? '',
          year: o['yr_co_ten']?.toString() ?? '',
        ));
      }
    }

    final owners = <RorOwner>[];
    final resp1 = obj['response1'];
    if (resp1 is Map && resp1['data'] is List) {
      for (final item in resp1['data'] as List) {
        if (item is! Map) continue;
        final o = Map<String, dynamic>.from(item);
        owners.add(RorOwner(
          name: o['name']?.toString() ?? '',
          father: o['father']?.toString() ?? '',
          address: o['address']?.toString() ?? '',
          share: o['share']?.toString() ?? '',
          hissa: o['hissa']?.toString() ?? '',
          caste: o['caste']?.toString() ?? '',
          aadhar: o['aadhar_no']?.toString() ?? '',
          pan: o['pan_no']?.toString() ?? '',
          dob: o['dob']?.toString() ?? '',
        ));
      }
    }

    final commencement = <RorCommencement>[];
    final cnameResp = obj['cnameResponse1'];
    if (cnameResp is Map && cnameResp['data'] is List) {
      for (final item in cnameResp['data'] as List) {
        if (item is! Map) continue;
        final o = Map<String, dynamic>.from(item);
        commencement.add(RorCommencement(
          designation: o['designation']?.toString() ?? '',
          orderNo: o['order_no']?.toString() ?? '',
          orderDate: o['order_date']?.toString() ?? '',
          transferDesc: o['transfer_type_desc']?.toString() ?? '',
        ));
      }
    }

    List<RorMutationSide> mutationSides(String key, String prefix) {
      final result = <RorMutationSide>[];
      final list = obj[key];
      if (list is List) {
        for (final item in list) {
          if (item is! Map || item['data'] is! Map) continue;
          final o = Map<String, dynamic>.from(item['data'] as Map);
          result.add(RorMutationSide(
            name: o['${prefix}name']?.toString() ?? '',
            father: o['${prefix}father']?.toString() ?? '',
            address: o['${prefix}_address']?.toString() ?? '',
            hissa: o['${prefix}_hissa']?.toString() ?? '',
            orderNo: o['order_no']?.toString() ?? '',
          ));
        }
      }
      return result;
    }

    final mutationRemoved = mutationSides('rname', 'r');
    final mutationAdded = mutationSides('aname', 'a');

    List<String> genericTexts(dynamic container) {
      List<dynamic>? arr;
      if (container is List) {
        arr = container;
      } else if (container is Map && container['data'] is List) {
        arr = container['data'] as List;
      }
      if (arr == null) return const [];
      const skip = ['serial', 'aadhar', 'pan', 'device', 'id', 'flag', 'seq'];
      final result = <String>[];
      for (final item in arr) {
        if (item is! Map) continue;
        final parts = <String>[];
        item.forEach((k, v) {
          final kl = k.toString().toLowerCase();
          if (skip.any((s) => kl.contains(s))) return;
          if (kl.contains('code') && !kl.contains('bank')) return;
          final vs = v?.toString().trim() ?? '';
          if (vs.isNotEmpty && vs != 'null' && vs != '0') parts.add(vs);
        });
        if (parts.isNotEmpty) result.add(parts.join(' / '));
      }
      return result;
    }

    final chargeTexts = genericTexts(obj['charge']);
    final dechargeTexts = genericTexts(obj['decharge']);
    final pendingCaseTexts = [
      ...genericTexts(obj['getR6Deatils']),
      ...genericTexts(obj['specialOrder']),
    ];

    final landTypes = <String>[];
    final landDesc = obj['landDesc'];
    if (landDesc is List) {
      for (final item in landDesc) {
        if (item is! Map) continue;
        final s = '${item['land_type'] ?? ''} ${item['land_type_desc'] ?? ''}'.trim();
        if (s.isNotEmpty) landTypes.add(s);
      }
    }

    final remarks = <String>[];
    const remarkKeys = [
      'remark',
      'remark1',
      'remarkCompliance',
      'remarksNotRelated',
      'oldOrder',
      'oldOrder1',
      'oldOrder2',
      'allOldOrder',
    ];
    for (final key in remarkKeys) {
      final box = obj[key];
      if (box is Map && box['data'] is List) {
        for (final item in box['data'] as List) {
          if (item is! Map) continue;
          final t = item['remark_desc']?.toString().trim() ?? '';
          if (t.isNotEmpty) remarks.add(t);
        }
      }
    }

    List<String> descTexts(List<String> keys, String field) {
      final result = <String>[];
      for (final key in keys) {
        final box = obj[key];
        if (box is Map && box['data'] is List) {
          for (final item in box['data'] as List) {
            if (item is! Map) continue;
            final t = item[field]?.toString().trim() ?? '';
            if (t.isNotEmpty && !result.contains(t)) result.add(t);
          }
        }
      }
      return result;
    }

    final abhyukti = descTexts(
      ['remark', 'remark1', 'remarkCompliance', 'remarksNotRelated'],
      'remark_desc',
    );
    final oldOrders = descTexts(
      ['allOldOrder', 'oldOrder', 'oldOrder1', 'oldOrder2'],
      'order_desc',
    );

    String revenue = '';
    final lr = obj['lr_payblexDTOs'];
    if (lr is List && lr.isNotEmpty && lr.first is Map) {
      revenue = (lr.first as Map)['land_revenue_payable']?.toString() ?? '';
    }

    return RorDetail(
      khata: khata,
      uniqueCode: uniqueCode,
      khasras: khasras,
      owners: owners,
      landTypes: landTypes,
      remarks: remarks,
      revenuePayable: revenue,
      khasraDetails: khasraDetails,
      commencement: commencement,
      mutationRemoved: mutationRemoved,
      mutationAdded: mutationAdded,
      chargeTexts: chargeTexts,
      dechargeTexts: dechargeTexts,
      abhyukti: abhyukti,
      oldOrders: oldOrders,
      pendingCaseTexts: pendingCaseTexts,
    );
  }
}
