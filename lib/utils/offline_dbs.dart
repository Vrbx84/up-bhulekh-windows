/// Zero-dependency Offline Databases with Auto-Sync & HindiMatcher Bilingual Search:
///  - OfflinePostalDb: All-India Post Office & PIN Code directory (`pincode_in.tsv.gz`)
///  - OfflineIfscDb: All-India Bank IFSC/MICR/Branch directory (`ifsc_in.tsv.gz`)
///  - OfflineDbSync: Background silent auto-updater (prefers synced local copy, falls back to bundled asset)
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:up_bhulekh_windows/api/citizen_apis.dart';
import 'package:up_bhulekh_windows/utils/hindi_matcher.dart';

class OfflineDbSync {
  OfflineDbSync._();

  static const String repoRawBase =
      'https://raw.githubusercontent.com/Vrbx84/up-info-hub-windows/main/assets/data';
  static const _lastCheckKey = 'offline_db_last_sync_check_ms';
  static const _lastUpdatedKey = 'offline_db_last_updated_iso';
  static const _intervalMs = 24 * 60 * 60 * 1000; // 24 hours

  static Future<Directory> _syncDir() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory(p.join(base.path, 'offline_dbs'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static Future<File> _localFile(String filename) async {
    final dir = await _syncDir();
    return File(p.join(dir.path, filename));
  }

  /// Loads synced local copy if present & valid, otherwise bundled Flutter asset.
  static Future<Uint8List> loadBytes(String filename) async {
    try {
      final f = await _localFile(filename);
      if (await f.exists() && await f.length() > 10000) {
        return await f.readAsBytes();
      }
    } catch (_) {}
    final data = await rootBundle.load('assets/data/$filename');
    return data.buffer.asUint8List();
  }

  static Future<String?> lastUpdatedLabel() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final iso = prefs.getString(_lastUpdatedKey);
      if (iso == null || iso.isEmpty) return null;
      final dt = DateTime.tryParse(iso);
      if (dt == null) return null;
      return '${dt.day}/${dt.month}/${dt.year} '
          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return null;
    }
  }

  /// Quietly checks once per 24h when internet is available and refreshes offline DBs.
  static Future<void> autoSyncIfNeeded() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final last = prefs.getInt(_lastCheckKey) ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - last < _intervalMs) return;
      await syncNow();
    } catch (_) {}
  }

  /// Downloads fresh gzipped datasets from GitHub if remote size/ETag differs.
  /// Returns status message in Hindi.
  static Future<String> syncNow({bool force = false}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastCheckKey, DateTime.now().millisecondsSinceEpoch);
    var updatedFiles = 0;

    for (final filename in const ['pincode_in.tsv.gz', 'ifsc_in.tsv.gz']) {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
      try {
        final uri = Uri.parse('$repoRawBase/$filename');
        final etagKey = 'offline_etag_$filename';
        final savedEtag = prefs.getString(etagKey);

        final req = await client.getUrl(uri);
        if (!force && savedEtag != null && savedEtag.isNotEmpty) {
          req.headers.set(HttpHeaders.ifNoneMatchHeader, savedEtag);
        }
        final resp = await req.close().timeout(const Duration(seconds: 25));
        if (resp.statusCode == 304) {
          continue;
        }
        if (resp.statusCode != 200) {
          continue;
        }
        final bytes = await resp.fold<List<int>>([], (a, b) => a..addAll(b));
        if (bytes.length < 10000) continue;
        // Validate gzip integrity off the UI thread before replacing existing file
        final valid = await Isolate.run(() {
          final decoded = gzip.decode(bytes);
          return decoded.isNotEmpty;
        });
        if (!valid) continue;
        final outFile = await _localFile(filename);
        final tmpFile = File('${outFile.path}.tmp');
        await tmpFile.writeAsBytes(bytes, flush: true);
        await tmpFile.rename(outFile.path);
        final newEtag = resp.headers.value(HttpHeaders.etagHeader);
        if (newEtag != null && newEtag.isNotEmpty) {
          await prefs.setString(etagKey, newEtag);
        }
        updatedFiles++;
      } catch (_) {
        // Offline or transient network issue — keep existing bundled/cached DB cleanly
      } finally {
        client.close(force: true);
      }
    }

    if (updatedFiles > 0) {
      OfflinePostalDb.invalidateCache();
      OfflineIfscDb.invalidateCache();
      await prefs.setString(_lastUpdatedKey, DateTime.now().toIso8601String());
      return '$updatedFiles ऑफ़लाइन डेटाबेस ऑनलाइन अपडेट हो गए!';
    }
    return 'ऑफ़लाइन डेटाबेस पहले से नवीनतम हैं।';
  }
}

class OfflinePostalDb {
  OfflinePostalDb._();

  static List<String>? _lines;

  static void invalidateCache() => _lines = null;

  static Future<List<String>> _ensureLoaded() async {
    if (_lines != null) return _lines!;
    final raw = await OfflineDbSync.loadBytes('pincode_in.tsv.gz');
    _lines = await Isolate.run(() => _decodeGzipLines(raw));
    return _lines!;
  }

  static bool _hasDevanagari(String s) =>
      s.runes.any((r) => r >= 0x0900 && r <= 0x097F);

  /// Columns: pincode\tname\ttaluk\tdistrict\tstate\tdivision\tdelivery
  static Future<List<PostOfficeItem>> search(String query, {int limit = 80}) async {
    final q = query.trim();
    if (q.isEmpty) return [];
    final qLow = q.toLowerCase();
    final isPin = q.length == 6 && RegExp(r'^\d{6}$').hasMatch(q);
    final useHindiFuzzy = _hasDevanagari(q);
    final lines = await _ensureLoaded();
    final out = <PostOfficeItem>[];

    for (final line in lines) {
      bool matched;
      if (isPin) {
        matched = line.startsWith('$q\t');
      } else if (useHindiFuzzy) {
        matched = HindiMatcher.matches(q, line);
      } else {
        matched = line.toLowerCase().contains(qLow);
      }
      if (!matched) continue;
      final parts = line.split('\t');
      if (parts.length < 5) continue;
      out.add(PostOfficeItem(
        pincode: parts[0],
        name: parts[1],
        block: parts.length > 2 ? parts[2] : '',
        district: parts.length > 3 ? parts[3] : '',
        state: parts.length > 4 ? parts[4] : '',
        division: parts.length > 5 ? parts[5] : '',
        deliveryStatus: parts.length > 6 ? parts[6] : 'Offline',
        branchType: 'Post Office (Offline DB)',
      ));
      if (out.length >= limit) break;
    }
    return out;
  }

  static Future<int> count() async => (await _ensureLoaded()).length;
}

List<String> _decodeGzipLines(Uint8List raw) {
  final bytes = gzip.decode(raw);
  final text = utf8.decode(bytes, allowMalformed: true);
  return text.split('\n').where((l) => l.isNotEmpty).toList(growable: false);
}

class OfflineIfscDb {
  OfflineIfscDb._();

  static List<String>? _lines;

  static void invalidateCache() => _lines = null;

  static Future<List<String>> _ensureLoaded() async {
    if (_lines != null) return _lines!;
    final raw = await OfflineDbSync.loadBytes('ifsc_in.tsv.gz');
    _lines = await Isolate.run(() => _decodeGzipLines(raw));
    return _lines!;
  }

  static bool _hasDevanagari(String s) =>
      s.runes.any((r) => r >= 0x0900 && r <= 0x097F);

  /// Columns: ifsc\tbank\tbranch\taddress\tcity\tdistrict\tstate\tmicr\tcontact\tflags
  static IfscInfo? _parseLine(String line) {
    final parts = line.split('\t');
    if (parts.length < 7) return null;
    final flags = parts.length > 9 ? parts[9] : '0000';
    return IfscInfo(
      ifsc: parts[0],
      bank: parts[1],
      branch: parts[2],
      address: parts[3],
      city: parts[4],
      district: parts[5],
      state: parts[6],
      micr: parts.length > 7 ? parts[7] : '',
      contact: parts.length > 8 ? parts[8] : '',
      upi: flags.isNotEmpty && flags[0] == '1',
      imps: flags.length > 1 && flags[1] == '1',
      neft: flags.length > 2 && flags[2] == '1',
      rtgs: flags.length > 3 && flags[3] == '1',
    );
  }

  static Future<IfscInfo?> lookup(String ifscCode) async {
    final clean = ifscCode.trim().toUpperCase();
    if (clean.length != 11) return null;
    final lines = await _ensureLoaded();
    for (final line in lines) {
      if (line.startsWith('$clean\t')) {
        return _parseLine(line);
      }
    }
    return null;
  }

  static Future<List<IfscInfo>> search(String query, {int limit = 60}) async {
    final q = query.trim();
    if (q.length < 2) return [];
    final tokens = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    final hasHindi = _hasDevanagari(q);
    final lines = await _ensureLoaded();
    final out = <IfscInfo>[];
    for (final line in lines) {
      final low = line.toLowerCase();
      var ok = true;
      for (final tok in tokens) {
        if (hasHindi && _hasDevanagari(tok)) {
          if (!HindiMatcher.matches(tok, line)) {
            ok = false;
            break;
          }
        } else if (!low.contains(tok.toLowerCase())) {
          ok = false;
          break;
        }
      }
      if (!ok) continue;
      final info = _parseLine(line);
      if (info != null) {
        out.add(info);
        if (out.length >= limit) break;
      }
    }
    return out;
  }

  static Future<int> count() async => (await _ensureLoaded()).length;
}

List<String> _decodeGzipLines(Uint8List raw) {
  final bytes = gzip.decode(raw);
  final text = utf8.decode(bytes, allowMalformed: true);
  return text.split('\n').where((l) => l.isNotEmpty).toList(growable: false);
}
