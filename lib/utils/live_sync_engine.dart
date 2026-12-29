/// Background Live Sync Engine for UP Info Hub (Windows).
///
/// Features:
///  - Singleton ChangeNotifier tracking global sync state & per-task status
///  - Fast non-blocking connectivity probe (<2s timeout when offline)
///  - Automatic triggers: launch, periodic Timer, reconnect, manual, --sync-only
///  - Concurrency guard so overlapping runs never stack
///  - Rolling log file (`sync.log`, max 200 KB) inside Application Support Dir
///  - Injectable probe & task runners for deterministic unit testing
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/api/citizen_apis.dart';
import 'package:up_bhulekh_windows/api/mandi_api.dart';
import 'package:up_bhulekh_windows/utils/app_store.dart';
import 'package:up_bhulekh_windows/utils/offline_dbs.dart';
import 'package:up_bhulekh_windows/utils/windows_toast.dart';

enum SyncState { idle, syncing, offline, partial, error }

enum SyncTaskStatus { pending, running, ok, skipped, offline, error }

class SyncTaskInfo {
  final String id;
  final String labelHi;
  SyncTaskStatus status;
  int lastRunMs;
  String message;

  SyncTaskInfo({
    required this.id,
    required this.labelHi,
    this.status = SyncTaskStatus.pending,
    this.lastRunMs = 0,
    this.message = '',
  });
}

class SyncRunResult {
  final SyncState state;
  final String summary;
  final int finishedAtMs;
  final int alertCount;
  final bool wasDuplicate;

  const SyncRunResult({
    required this.state,
    required this.summary,
    required this.finishedAtMs,
    this.alertCount = 0,
    this.wasDuplicate = false,
  });
}

class LiveSyncEngine extends ChangeNotifier {
  static final LiveSyncEngine instance = LiveSyncEngine();
  static bool disableAutoSyncForTest = false;

  static const String prefAutoEnabled = 'sync_auto_enabled';
  static const String prefIntervalMinutes = 'sync_interval_minutes';
  static const String prefLastSyncMs = 'sync_last_ms';
  static const String prefLastSummary = 'sync_last_summary';
  static const String prefLastBgMs = 'sync_last_bg_ms';
  static const String prefLastBgSummary = 'sync_last_bg_summary';
  static const String prefAlertCount = 'sync_alert_count';

  /// Supported periodic intervals in minutes (`0` = Off).
  static const List<int> intervalChoices = [15, 30, 60, 360, 0];
  static const int defaultIntervalMinutes = 30;
  static const int _maxLogBytes = 200 * 1024; // 200 KB rolling log

  final Future<bool> Function()? _probeOverride;
  final Map<String, Future<String> Function()>? _taskOverrides;
  final Future<File> Function()? _logFileOverride;

  SyncState _state = SyncState.idle;
  bool _isSyncing = false;
  bool _isOnline = true;
  bool _autoEnabled = true;
  int _intervalMinutes = defaultIntervalMinutes;
  int _lastSyncMs = 0;
  String _lastSummary = '';
  int _lastBgSyncMs = 0;
  String _lastBgSummary = '';
  int _alertCount = 0;
  UpdateInfo? _latestUpdate;
  Timer? _periodicTimer;
  Future<SyncRunResult>? _activeRun;
  bool _loadedPrefs = false;

  final List<SyncTaskInfo> _tasks = [
    SyncTaskInfo(id: 'offlineDbs', labelHi: 'ऑफ़लाइन PIN/IFSC डेटाबेस'),
    SyncTaskInfo(id: 'monitor', labelHi: 'खतौनी बदलाव मॉनिटर'),
    SyncTaskInfo(id: 'weather', labelHi: 'किसान मौसम पूर्वानुमान'),
    SyncTaskInfo(id: 'mandi', labelHi: 'मंडी भाव'),
    SyncTaskInfo(id: 'favorites', labelHi: 'पिन किए गए ग्राम'),
    SyncTaskInfo(id: 'appUpdate', labelHi: 'ऐप अपडेट जांच'),
  ];

  LiveSyncEngine({
    Future<bool> Function()? probeOverride,
    Map<String, Future<String> Function()>? taskOverrides,
    Future<File> Function()? logFileOverride,
  })  : _probeOverride = probeOverride,
        _taskOverrides = taskOverrides,
        _logFileOverride = logFileOverride;

  SyncState get state => _state;
  bool get isSyncing => _isSyncing;
  bool get isOnline => _isOnline;
  bool get autoEnabled => _autoEnabled;
  int get intervalMinutes => _intervalMinutes;
  int get lastSyncMs => _lastSyncMs;
  String get lastSummary => _lastSummary;
  int get lastBgSyncMs => _lastBgSyncMs;
  String get lastBgSummary => _lastBgSummary;
  int get alertCount => _alertCount;
  UpdateInfo? get latestUpdate => _latestUpdate;
  List<SyncTaskInfo> get tasks => List.unmodifiable(_tasks);

  static String intervalLabelHi(int minutes) {
    if (minutes <= 0) return 'बंद (Off)';
    if (minutes < 60) return 'हर $minutes मिनट';
    final hrs = minutes ~/ 60;
    return 'हर $hrs घंटे';
  }

  /// Verifies a file's SHA-256 against a `SHA256SUMS.txt` file's contents.
  static bool verifySha256FromSums(
    String sumsText,
    String targetFileName,
    List<int> fileBytes,
  ) {
    final targetLow = targetFileName.trim().toLowerCase();
    final actualHex = sha256.convert(fileBytes).toString().toLowerCase();
    for (final rawLine in sumsText.split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      final parts = line.split(RegExp(r'\s+'));
      if (parts.length < 2) continue;
      final hash = parts.first.toLowerCase();
      final name = parts.last.replaceFirst('*', '').trim().toLowerCase();
      if (name == targetLow) {
        return hash == actualHex;
      }
    }
    return false;
  }

  Future<void> loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _autoEnabled = prefs.getBool(prefAutoEnabled) ?? true;
      final savedInterval = prefs.getInt(prefIntervalMinutes) ?? defaultIntervalMinutes;
      _intervalMinutes =
          intervalChoices.contains(savedInterval) ? savedInterval : defaultIntervalMinutes;
      _lastSyncMs = prefs.getInt(prefLastSyncMs) ?? 0;
      _lastSummary = prefs.getString(prefLastSummary) ?? '';
      _lastBgSyncMs = prefs.getInt(prefLastBgMs) ?? 0;
      _lastBgSummary = prefs.getString(prefLastBgSummary) ?? '';
      _alertCount = prefs.getInt(prefAlertCount) ?? 0;
      _loadedPrefs = true;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> setAutoEnabled(bool enabled) async {
    _autoEnabled = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefAutoEnabled, enabled);
    } catch (_) {}
    _rescheduleTimer();
    notifyListeners();
  }

  Future<void> setIntervalMinutes(int minutes) async {
    final valid = intervalChoices.contains(minutes) ? minutes : defaultIntervalMinutes;
    _intervalMinutes = valid;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(prefIntervalMinutes, valid);
    } catch (_) {}
    _rescheduleTimer();
    notifyListeners();
  }

  /// Starts periodic background sync timer inside the running desktop app.
  void startScheduler() {
    if (disableAutoSyncForTest) return;
    if (!_loadedPrefs) {
      unawaited(loadPrefs().then((_) => _rescheduleTimer()));
    } else {
      _rescheduleTimer();
    }
  }

  void stopScheduler() {
    _periodicTimer?.cancel();
    _periodicTimer = null;
  }

  void _rescheduleTimer() {
    _periodicTimer?.cancel();
    _periodicTimer = null;
    if (!_autoEnabled || _intervalMinutes <= 0) return;
    _periodicTimer = Timer.periodic(
      Duration(minutes: _intervalMinutes),
      (_) => unawaited(syncAll(reason: 'periodic')),
    );
  }

  @override
  void dispose() {
    stopScheduler();
    super.dispose();
  }

  Future<bool> _probeConnectivity() async {
    final override = _probeOverride;
    if (override != null) return override();
    // Fast DNS lookup (<1.8s) with secondary TCP check fallback.
    try {
      final addrs = await InternetAddress.lookup('upbhulekh.gov.in')
          .timeout(const Duration(milliseconds: 1800));
      if (addrs.isNotEmpty && addrs.any((a) => a.rawAddress.isNotEmpty)) {
        return true;
      }
    } catch (_) {}
    try {
      final sock = await Socket.connect(
        'api.open-meteo.com',
        443,
        timeout: const Duration(milliseconds: 1500),
      );
      sock.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<File> _resolveLogFile() async {
    final override = _logFileOverride;
    if (override != null) return override();
    final support = await getApplicationSupportDirectory();
    if (!await support.exists()) await support.create(recursive: true);
    return File(p.join(support.path, 'sync.log'));
  }

  Future<void> _appendLog(String message) async {
    try {
      final file = await _resolveLogFile();
      final ts = DateTime.now().toIso8601String();
      final line = '[$ts] $message\n';
      var existing = '';
      if (await file.exists()) {
        existing = await file.readAsString(encoding: utf8);
      }
      var next = '$existing$line';
      final bytes = utf8.encode(next);
      if (bytes.length > _maxLogBytes) {
        // Trim oldest lines keeping newest ~150 KB
        final lines = next.split('\n');
        while (utf8.encode(lines.join('\n')).length > (_maxLogBytes * 3 ~/ 4) &&
            lines.length > 10) {
          lines.removeAt(0);
        }
        next = lines.join('\n');
      }
      await file.writeAsString(next, encoding: utf8, flush: true);
    } catch (_) {}
  }

  Future<String> readRecentLogs({int maxLines = 40}) async {
    try {
      final file = await _resolveLogFile();
      if (!await file.exists()) return '';
      final text = await file.readAsString(encoding: utf8);
      final lines = text.split('\n').where((l) => l.trim().isNotEmpty).toList();
      final tail = lines.length > maxLines ? lines.sublist(lines.length - maxLines) : lines;
      return tail.join('\n');
    } catch (_) {
      return '';
    }
  }

  String pillLabel() {
    if (_isSyncing) return 'सिंक हो रहा है...';
    if (_state == SyncState.offline || !_isOnline) {
      return 'ऑफ़लाइन मोड • कैश डेटा';
    }
    if (_lastSyncMs <= 0) return 'लाइव सिंक तैयार';
    final dt = DateTime.fromMillisecondsSinceEpoch(_lastSyncMs);
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    if (_state == SyncState.partial) return 'आंशिक सिंक: $hh:$mm';
    if (_state == SyncState.error) return 'सिंक त्रुटि: $hh:$mm';
    return 'लाइव सिंक: $hh:$mm';
  }

  /// Runs all sync tasks sequentially with a concurrency guard.
  Future<SyncRunResult> syncAll({
    String reason = 'manual',
    bool headless = false,
  }) async {
    if (_isSyncing) {
      final active = _activeRun;
      if (active != null) {
        return SyncRunResult(
          state: _state,
          summary: 'सिंक पहले से चल रहा है।',
          finishedAtMs: _lastSyncMs,
          alertCount: _alertCount,
          wasDuplicate: true,
        );
      }
    }

    final future = _runSyncImpl(reason: reason, headless: headless);
    _activeRun = future;
    try {
      return await future;
    } finally {
      _activeRun = null;
    }
  }

  Future<SyncRunResult> _runSyncImpl({
    required String reason,
    required bool headless,
  }) async {
    _isSyncing = true;
    _state = SyncState.syncing;
    for (final t in _tasks) {
      t.status = SyncTaskStatus.pending;
      t.message = '';
    }
    notifyListeners();

    final nowStart = DateTime.now().millisecondsSinceEpoch;
    final online = await _probeConnectivity();
    _isOnline = online;

    if (!online) {
      _isSyncing = false;
      _state = SyncState.offline;
      for (final t in _tasks) {
        t.status = SyncTaskStatus.offline;
        t.message = 'ऑफ़लाइन — कैश डेटा सुरक्षित';
        t.lastRunMs = nowStart;
      }
      final summary = 'ऑफ़लाइन मोड • कैश डेटा उपयोग हो रहा है ($reason)';
      _lastSummary = summary;
      if (headless) {
        _lastBgSyncMs = nowStart;
        _lastBgSummary = summary;
      }
      await _persistMeta(headless: headless, ms: nowStart, summary: summary);
      await _appendLog('OFFLINE [$reason] $summary');
      notifyListeners();
      return SyncRunResult(
        state: SyncState.offline,
        summary: summary,
        finishedAtMs: nowStart,
        alertCount: _alertCount,
      );
    }

    var okCount = 0;
    var failCount = 0;

    Future<void> runTask(
      String id,
      Future<String> Function() fn,
    ) async {
      final info = _tasks.firstWhere((t) => t.id == id);
      info.status = SyncTaskStatus.running;
      notifyListeners();
      try {
        final override = _taskOverrides?[id];
        final msg = override != null ? await override() : await fn();
        info.status = SyncTaskStatus.ok;
        info.message = msg;
        info.lastRunMs = DateTime.now().millisecondsSinceEpoch;
        okCount++;
      } catch (e) {
        info.status = SyncTaskStatus.error;
        info.message = e.toString();
        info.lastRunMs = DateTime.now().millisecondsSinceEpoch;
        failCount++;
      }
      notifyListeners();
    }

    // 1. Offline PIN/IFSC DBs (ETag conditional check)
    await runTask('offlineDbs', () async {
      return await OfflineDbSync.syncNow();
    });

    // 2. Monitored Khatas live diff check
    await runTask('monitor', () async {
      final list = await AppStore.loadMonitored();
      if (list.isEmpty) {
        _alertCount = 0;
        return 'कोई मॉनिटर खाता नहीं';
      }
      await BhulekhApi.instance.init();
      var changed = 0;
      final updated = <MonitoredKhata>[];
      for (final m in list) {
        try {
          final live = await BhulekhApi.instance.rorDetail(
            districtCode: m.district.code,
            tehsilCode: m.tehsil.code,
            villageCode: m.village.code,
            khata: m.khata,
            uniqueCode: m.uniqueCode,
            forceRefresh: true,
          );
          final diffs = AppStore.diffMonitored(m, live);
          if (diffs.isNotEmpty) changed++;
          updated.add(
            m.copyWith(
              totalArea: live.totalAreaHectare,
              ownerCount: live.owners.length,
              khasraCount: live.khasraDetails.length,
              chargeCount: live.chargeTexts.length,
              pendingCaseCount: live.pendingCaseTexts.length,
              remarkCount: live.remarks.length,
              snapshotSignature: AppStore.signatureOf(live),
              checkedAtMs: DateTime.now().millisecondsSinceEpoch,
              lastChanges: diffs,
            ),
          );
        } catch (_) {
          updated.add(m);
        }
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      await AppStore.saveMonitored(updated);
      _alertCount = updated.where((m) => m.lastChanges.isNotEmpty).length;
      if (changed > 0 && reason != 'manual' && reason != 'settings') {
        unawaited(
          WindowsToast.show(
            title: 'UP Info Hub — खतौनी बदलाव अलर्ट',
            message: '$changed खाते में नया बदलाव मिला है। ऐप खोलकर जांचें।',
          ),
        );
      }
      return changed > 0
          ? '$changed खाते में बदलाव मिला!'
          : '${list.length} खाते जांचे — कोई नया बदलाव नहीं';
    });

    // 3. Last selected WeatherDistrict refresh
    await runTask('weather', () async {
      final dist = await WeatherApi.loadSavedDistrict();
      final res = await WeatherApi.fetchForecastWithCache(dist, forceRefresh: true);
      return '${dist.hindi}: ${res.temp}°C';
    });

    // 4. Last selected MandiState + district filter refresh
    await runTask('mandi', () async {
      final state = await MandiApi.loadSavedState();
      final dist = await MandiApi.loadSavedDistrict();
      final res = await MandiApi.fetchRates(state: state.english, district: dist);
      return '${state.hindi}${dist.isNotEmpty ? " ($dist)" : ""}: ${res.records.length} भाव';
    });

    // 5. Prefetch tehsils, villages, fasli & owners for favorite villages
    await runTask('favorites', () async {
      final favs = await AppStore.loadFavoriteVillages();
      if (favs.isEmpty) return 'कोई पिन ग्राम नहीं';
      await BhulekhApi.instance.init();
      for (final fv in favs.take(5)) {
        try {
          await BhulekhApi.instance.tehsils(fv.district.code);
          await BhulekhApi.instance.villages(fv.district.code, fv.tehsil.code);
          await BhulekhApi.instance.currentFasli(fv.village.code, fv.district.code);
          await BhulekhApi.instance.allOwners(fv.district.code, fv.village.code);
        } catch (_) {}
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      return '${favs.length} पिन ग्राम प्री-फ़ेच हुए';
    });

    // 6. Quiet GitHub Release Update check
    await runTask('appUpdate', () async {
      final info = await AppStore.checkForAppUpdate();
      if (info != null && info.isNewer) {
        _latestUpdate = info;
        return 'नया अपडेट: ${info.tagName}';
      }
      return 'ऐप नवीनतम है (v$kCurrentAppBuild)';
    });

    final finishedMs = DateTime.now().millisecondsSinceEpoch;
    _isSyncing = false;
    _lastSyncMs = finishedMs;
    if (failCount == 0) {
      _state = SyncState.idle;
    } else if (okCount > 0) {
      _state = SyncState.partial;
    } else {
      _state = SyncState.error;
    }

    final summary = _state == SyncState.idle
        ? '$okCount मॉड्यूल सिंक हुए${_alertCount > 0 ? " • $_alertCount अलर्ट" : ""}'
        : _state == SyncState.partial
            ? '$okCount सफल, $failCount विफल ($reason)'
            : 'सिंक विफल ($failCount त्रुटियाँ)';

    _lastSummary = summary;
    if (headless) {
      _lastBgSyncMs = finishedMs;
      _lastBgSummary = summary;
    }
    await _persistMeta(headless: headless, ms: finishedMs, summary: summary);
    await _appendLog('${_state.name.toUpperCase()} [$reason] $summary');
    notifyListeners();

    return SyncRunResult(
      state: _state,
      summary: summary,
      finishedAtMs: finishedMs,
      alertCount: _alertCount,
    );
  }

  Future<void> _persistMeta({
    required bool headless,
    required int ms,
    required String summary,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(prefLastSyncMs, ms);
      await prefs.setString(prefLastSummary, summary);
      await prefs.setInt(prefAlertCount, _alertCount);
      if (headless) {
        await prefs.setInt(prefLastBgMs, ms);
        await prefs.setString(prefLastBgSummary, summary);
      }
    } catch (_) {}
  }
}
