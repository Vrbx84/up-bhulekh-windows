/// Unified disk-backed Offline-First Cache with SHA-256 filenames,
/// atomic `.tmp` writes, 50 MB LRU hard cap, per-category stats,
/// and Stale-While-Revalidate + Offline-Fallback helpers.
///
/// Pure Dart + existing repo deps (`crypto`, `path`, `path_provider`).
/// Safe for both Flutter UI and headless `--sync-only` execution.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class CachedEntry {
  final String key;
  final String category;
  final int savedAtMs;
  final int lastAccessMs;
  final String label;
  final String payload;
  final int sizeBytes;

  const CachedEntry({
    required this.key,
    required this.category,
    required this.savedAtMs,
    required this.lastAccessMs,
    required this.label,
    required this.payload,
    required this.sizeBytes,
  });

  Map<String, dynamic> toJson() => {
        'key': key,
        'category': category,
        'savedAtMs': savedAtMs,
        'lastAccessMs': lastAccessMs,
        'label': label,
        'payload': payload,
      };

  factory CachedEntry.fromJson(Map<String, dynamic> map, {int sizeBytes = 0}) {
    final saved = (map['savedAtMs'] as num?)?.toInt() ?? 0;
    final access = (map['lastAccessMs'] as num?)?.toInt() ?? saved;
    return CachedEntry(
      key: map['key']?.toString() ?? '',
      category: map['category']?.toString() ?? 'general',
      savedAtMs: saved,
      lastAccessMs: access,
      label: map['label']?.toString() ?? '',
      payload: map['payload']?.toString() ?? '',
      sizeBytes: sizeBytes,
    );
  }
}

class CacheCategoryStats {
  final String category;
  final int itemCount;
  final int totalBytes;

  const CacheCategoryStats({
    required this.category,
    required this.itemCount,
    required this.totalBytes,
  });
}

class CacheStats {
  final int itemCount;
  final int totalBytes;
  final Map<String, CacheCategoryStats> byCategory;

  const CacheStats({
    required this.itemCount,
    required this.totalBytes,
    required this.byCategory,
  });

  static const empty = CacheStats(itemCount: 0, totalBytes: 0, byCategory: {});
}

class CacheFetchResult<T> {
  final T data;
  final bool fromCache;
  final int savedAtMs;
  final bool isStale;

  const CacheFetchResult({
    required this.data,
    required this.fromCache,
    required this.savedAtMs,
    this.isStale = false,
  });
}

class _CacheMeta {
  final String key;
  final String category;
  final int savedAtMs;
  int lastAccessMs;
  final String label;
  final int sizeBytes;
  final String fileName;

  _CacheMeta({
    required this.key,
    required this.category,
    required this.savedAtMs,
    required this.lastAccessMs,
    required this.label,
    required this.sizeBytes,
    required this.fileName,
  });
}

class OfflineCache {
  static const int defaultMaxBytes = 50 * 1024 * 1024; // 50 MB hard cap

  static final OfflineCache instance = OfflineCache();

  final Directory? _dirOverride;
  final int maxBytes;
  final int Function() _nowMs;

  Directory? _dir;
  bool _initialized = false;
  Future<void>? _initFuture;
  Future<void> _writeChain = Future<void>.value();
  final Map<String, _CacheMeta> _index = {};

  OfflineCache({
    Directory? directoryOverride,
    this.maxBytes = defaultMaxBytes,
    int Function()? clockMs,
  })  : _dirOverride = directoryOverride,
        _nowMs = clockMs ?? (() => DateTime.now().millisecondsSinceEpoch);

  static String _hashKey(String key) =>
      sha256.convert(utf8.encode(key)).toString();

  static bool _shouldSkip(String key, String category, String payload) {
    if (key.trim().isEmpty || payload.trim().isEmpty) return true;
    final kLow = key.toLowerCase();
    final cLow = category.toLowerCase();
    if (kLow.contains('captcha') || cLow.contains('captcha')) return true;
    return false;
  }

  /// Ensures cache directory and in-memory metadata index are ready.
  Future<void> init() {
    if (_initialized) return Future<void>.value();
    final pending = _initFuture;
    if (pending != null) return pending;
    final f = _initImpl();
    _initFuture = f;
    return f.whenComplete(() => _initFuture = null);
  }

  Future<void> _initImpl() async {
    try {
      final dir = _dirOverride ??
          Directory(
            p.join((await getApplicationSupportDirectory()).path, 'offline_cache'),
          );
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _dir = dir;
      await _rebuildIndex();
    } catch (_) {
      // Non-fatal in restricted environments
    }
    _initialized = true;
  }

  Future<void> _rebuildIndex() async {
    _index.clear();
    final dir = _dir;
    if (dir == null || !await dir.exists()) return;
    await for (final ent in dir.list()) {
      if (ent is! File) continue;
      final name = p.basename(ent.path);
      if (name.endsWith('.tmp')) {
        try {
          await ent.delete();
        } catch (_) {}
        continue;
      }
      if (!name.endsWith('.json')) continue;
      try {
        final stat = await ent.stat();
        if (stat.size <= 0) {
          await ent.delete();
          continue;
        }
        final raw = await ent.readAsString(encoding: utf8);
        final decoded = jsonDecode(raw);
        if (decoded is! Map) continue;
        final map = Map<String, dynamic>.from(decoded);
        final key = map['key']?.toString() ?? '';
        if (key.isEmpty) continue;
        final savedAt = (map['savedAtMs'] as num?)?.toInt() ??
            stat.modified.millisecondsSinceEpoch;
        final lastAccess = (map['lastAccessMs'] as num?)?.toInt() ?? savedAt;
        _index[key] = _CacheMeta(
          key: key,
          category: map['category']?.toString() ?? 'general',
          savedAtMs: savedAt,
          lastAccessMs: lastAccess,
          label: map['label']?.toString() ?? '',
          sizeBytes: stat.size,
          fileName: name,
        );
      } catch (_) {
        // Skip corrupt entry
      }
    }
  }

  File? _fileForKey(String key) {
    final dir = _dir;
    if (dir == null) return null;
    final meta = _index[key];
    final fname = meta?.fileName ?? '${_hashKey(key)}.json';
    return File(p.join(dir.path, fname));
  }

  Future<void> _atomicWrite(File target, String content) {
    final op = _writeChain.then((_) async {
      final tmp = File('${target.path}.tmp');
      await tmp.writeAsString(content, encoding: utf8, flush: true);
      try {
        await tmp.rename(target.path);
      } catch (_) {
        // Windows fallback if destination is briefly held open
        await target.writeAsString(content, encoding: utf8, flush: true);
        if (await tmp.exists()) {
          try {
            await tmp.delete();
          } catch (_) {}
        }
      }
    });
    _writeChain = op.catchError((_) {});
    return op;
  }

  /// Stores a string payload under [key] and [category]. Skips blank/captcha data.
  Future<bool> put(
    String category,
    String key,
    String payload, {
    String label = '',
  }) async {
    if (_shouldSkip(key, category, payload)) return false;
    await init();
    final file = _fileForKey(key);
    if (file == null) return false;
    final now = _nowMs();
    final obj = {
      'key': key,
      'category': category,
      'savedAtMs': now,
      'lastAccessMs': now,
      'label': label,
      'payload': payload,
    };
    final encoded = jsonEncode(obj);
    final byteLen = utf8.encode(encoded).length;
    try {
      await _atomicWrite(file, encoded);
      _index[key] = _CacheMeta(
        key: key,
        category: category,
        savedAtMs: now,
        lastAccessMs: now,
        label: label,
        sizeBytes: byteLen,
        fileName: p.basename(file.path),
      );
      await _enforceCap();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Convenience wrapper for storing binary blobs (e.g., Bhu-Naksha PNG maps).
  Future<bool> putBytes(
    String category,
    String key,
    Uint8List bytes, {
    String label = '',
  }) {
    if (bytes.isEmpty) return Future<bool>.value(false);
    return put(category, key, base64Encode(bytes), label: label);
  }

  /// Reads a cached entry and touches its LRU access timestamp.
  Future<CachedEntry?> get(String key, {bool touch = true}) async {
    await init();
    final meta = _index[key];
    if (meta == null) return null;
    final file = _fileForKey(key);
    if (file == null) return null;
    try {
      if (!await file.exists()) {
        _index.remove(key);
        return null;
      }
      final raw = await file.readAsString(encoding: utf8);
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final map = Map<String, dynamic>.from(decoded);
      final now = _nowMs();
      if (touch) {
        meta.lastAccessMs = now;
        map['lastAccessMs'] = now;
        // Serialize and await LRU timestamp write to prevent Windows file-lock races.
        try {
          await _atomicWrite(file, jsonEncode(map));
        } catch (_) {}
      }
      return CachedEntry.fromJson(map, sizeBytes: meta.sizeBytes);
    } catch (_) {
      return null;
    }
  }

  /// Reads a cached binary blob stored via [putBytes].
  Future<({Uint8List bytes, int savedAtMs, String label})?> getBytes(String key) async {
    final entry = await get(key);
    if (entry == null || entry.payload.isEmpty) return null;
    try {
      return (
        bytes: base64Decode(entry.payload),
        savedAtMs: entry.savedAtMs,
        label: entry.label,
      );
    } catch (_) {
      return null;
    }
  }

  /// Returns recently cached entries for [category], newest first.
  Future<List<CachedEntry>> recentByCategory(
    String category, {
    int limit = 10,
  }) async {
    await init();
    final metas = _index.values
        .where((m) => m.category == category)
        .toList()
      ..sort((a, b) => b.savedAtMs.compareTo(a.savedAtMs));
    final out = <CachedEntry>[];
    for (final m in metas.take(limit)) {
      final e = await get(m.key, touch: false);
      if (e != null) out.add(e);
    }
    return out;
  }

  /// Returns metadata-only recent items (does not load large payloads like PNGs).
  Future<List<({String key, String label, int savedAtMs, int sizeBytes})>>
      recentHeaders(String category, {int limit = 10}) async {
    await init();
    final metas = _index.values
        .where((m) => m.category == category)
        .toList()
      ..sort((a, b) => b.savedAtMs.compareTo(a.savedAtMs));
    return metas
        .take(limit)
        .map((m) => (
              key: m.key,
              label: m.label,
              savedAtMs: m.savedAtMs,
              sizeBytes: m.sizeBytes,
            ))
        .toList();
  }

  Future<void> _enforceCap() async {
    if (maxBytes <= 0) return;
    var total = 0;
    for (final m in _index.values) {
      total += m.sizeBytes;
    }
    if (total <= maxBytes) return;
    final sorted = _index.values.toList()
      ..sort((a, b) => a.lastAccessMs.compareTo(b.lastAccessMs));
    final dir = _dir;
    for (final meta in sorted) {
      if (total <= maxBytes) break;
      _index.remove(meta.key);
      total -= meta.sizeBytes;
      if (dir != null) {
        try {
          final f = File(p.join(dir.path, meta.fileName));
          if (await f.exists()) await f.delete();
        } catch (_) {}
      }
    }
  }

  /// Removes a single entry by [key].
  Future<void> remove(String key) async {
    await init();
    await _writeChain;
    final meta = _index.remove(key);
    final dir = _dir;
    if (meta != null && dir != null) {
      try {
        final f = File(p.join(dir.path, meta.fileName));
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
  }

  /// Clears only entries belonging to [category]. Returns removed item count.
  Future<int> clearCategory(String category) async {
    await init();
    final keys = _index.values
        .where((m) => m.category == category)
        .map((m) => m.key)
        .toList();
    for (final k in keys) {
      await remove(k);
    }
    return keys.length;
  }

  /// Clears the entire offline cache directory.
  Future<void> clearAll() async {
    await init();
    await _writeChain;
    _index.clear();
    final dir = _dir;
    if (dir != null && await dir.exists()) {
      try {
        await dir.delete(recursive: true);
        await dir.create(recursive: true);
      } catch (_) {}
    }
  }

  /// Computes total and per-category byte/item statistics.
  Future<CacheStats> stats() async {
    await init();
    var totalCount = 0;
    var totalBytes = 0;
    final counts = <String, int>{};
    final bytes = <String, int>{};
    for (final m in _index.values) {
      totalCount++;
      totalBytes += m.sizeBytes;
      counts[m.category] = (counts[m.category] ?? 0) + 1;
      bytes[m.category] = (bytes[m.category] ?? 0) + m.sizeBytes;
    }
    final byCat = <String, CacheCategoryStats>{};
    for (final cat in counts.keys) {
      byCat[cat] = CacheCategoryStats(
        category: cat,
        itemCount: counts[cat] ?? 0,
        totalBytes: bytes[cat] ?? 0,
      );
    }
    return CacheStats(
      itemCount: totalCount,
      totalBytes: totalBytes,
      byCategory: byCat,
    );
  }

  /// Stale-While-Revalidate + Offline-Fallback helper.
  ///
  /// - If cached entry is fresh (`age < freshMs`) and [forceRefresh] is false,
  ///   returns cached data immediately.
  /// - Otherwise calls [fetchRaw]. On success, saves to cache and returns live data.
  /// - On network error/timeout/5xx, if ANY cached entry exists (even after
  ///   [staleMs] expiry), returns that cached entry with `fromCache: true`
  ///   instead of throwing.
  Future<CacheFetchResult<T>> staleWhileRevalidate<T>({
    required String category,
    required String key,
    required String label,
    required int freshMs,
    required int staleMs,
    required Future<String> Function() fetchRaw,
    required T Function(String raw) parse,
    bool forceRefresh = false,
    void Function(CacheFetchResult<T> refreshed)? onRevalidated,
  }) async {
    await init();
    final cached = await get(key);
    final now = _nowMs();

    if (!forceRefresh && cached != null) {
      final age = now - cached.savedAtMs;
      if (age < freshMs) {
        return CacheFetchResult<T>(
          data: parse(cached.payload),
          fromCache: true,
          savedAtMs: cached.savedAtMs,
          isStale: false,
        );
      }
      if (age < staleMs) {
        // Return cached instantly and revalidate silently in background.
        unawaited(() async {
          try {
            final liveRaw = await fetchRaw();
            if (!_shouldSkip(key, category, liveRaw)) {
              await put(category, key, liveRaw, label: label);
              onRevalidated?.call(CacheFetchResult<T>(
                data: parse(liveRaw),
                fromCache: false,
                savedAtMs: _nowMs(),
                isStale: false,
              ));
            }
          } catch (_) {
            // Stay quietly on stale cache
          }
        }());
        return CacheFetchResult<T>(
          data: parse(cached.payload),
          fromCache: true,
          savedAtMs: cached.savedAtMs,
          isStale: true,
        );
      }
    }

    try {
      final liveRaw = await fetchRaw();
      final savedMs = _nowMs();
      await put(category, key, liveRaw, label: label);
      return CacheFetchResult<T>(
        data: parse(liveRaw),
        fromCache: false,
        savedAtMs: savedMs,
        isStale: false,
      );
    } catch (_) {
      if (cached != null) {
        return CacheFetchResult<T>(
          data: parse(cached.payload),
          fromCache: true,
          savedAtMs: cached.savedAtMs,
          isStale: true,
        );
      }
      rethrow;
    }
  }

  // ---- Hindi UI formatting helpers ----

  static String formatSizeHi(int bytes) {
    if (bytes < 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  static String formatTimeAgoHi(int savedAtMs, {int? nowMs}) {
    if (savedAtMs <= 0) return 'अज्ञात समय';
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final diffSec = ((now - savedAtMs) / 1000).floor();
    if (diffSec < 60) return 'अभी';
    final diffMin = diffSec ~/ 60;
    if (diffMin < 60) return '$diffMin मिनट पहले';
    final diffHr = diffMin ~/ 60;
    if (diffHr < 24) return '$diffHr घंटे पहले';
    final diffDay = diffHr ~/ 24;
    if (diffDay < 30) return '$diffDay दिन पहले';
    final diffMonth = diffDay ~/ 30;
    if (diffMonth < 12) return '$diffMonth माह पहले';
    final diffYear = diffDay ~/ 365;
    return '$diffYear वर्ष पहले';
  }

  static String offlinePillLabel(int savedAtMs, {int? nowMs}) =>
      'ऑफ़लाइन सेव डेटा • ${formatTimeAgoHi(savedAtMs, nowMs: nowMs)}';
}
