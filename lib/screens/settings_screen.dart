/// Settings screen — 8 Liquid Glass theme presets + Live Sync + Task Scheduler + Cache controls.
import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/api/igrs_api.dart';
import 'package:up_bhulekh_windows/api/mandi_api.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/app_store.dart';
import 'package:up_bhulekh_windows/utils/desktop_lifecycle.dart';
import 'package:up_bhulekh_windows/utils/live_sync_engine.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';
import 'package:up_bhulekh_windows/utils/offline_dbs.dart';
import 'package:up_bhulekh_windows/utils/windows_scheduler.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String? _status;
  bool _checkingUpdate = false;
  bool _syncingDb = false;
  bool _resetJwtToo = false;
  bool _schedulerEnabled = false;
  bool _schedulerBusy = false;
  bool _closeToTray = false;
  bool _launchAtStartup = false;
  String? _lastDbSync;
  int _cacheItems = 0;
  int _cacheBytes = 0;
  UpdateInfo? _update;

  @override
  void initState() {
    super.initState();
    LiveSyncEngine.instance.addListener(_onSyncChanged);
    _loadMeta();
  }

  @override
  void dispose() {
    LiveSyncEngine.instance.removeListener(_onSyncChanged);
    super.dispose();
  }

  void _onSyncChanged() {
    if (mounted) {
      setState(() {});
      _refreshCacheStats();
    }
  }

  Future<void> _loadMeta() async {
    await LiveSyncEngine.instance.loadPrefs();
    final dbTs = await OfflineDbSync.lastUpdatedLabel();
    final schedOn = await WindowsScheduler.isEnabled();
    final startupOn = await DesktopLifecycle.instance.isLaunchAtStartupEnabled();
    await _refreshCacheStats();
    if (!mounted) return;
    setState(() {
      _lastDbSync = dbTs;
      _schedulerEnabled = schedOn;
      _closeToTray = DesktopLifecycle.instance.closeToTray;
      _launchAtStartup = startupOn;
    });
  }

  Future<void> _refreshCacheStats() async {
    final oc = await OfflineCache.instance.stats();
    final bh = await BhulekhApi.instance.cacheStats();
    if (!mounted) return;
    setState(() {
      _cacheItems = oc.itemCount + bh.itemCount;
      _cacheBytes = oc.totalBytes + bh.totalBytes;
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = ThemeScope.of(context);
    final p = controller.palette;
    final sync = LiveSyncEngine.instance;

    return Scaffold(
      appBar: const GlassAppBar(title: 'सेटिंग / थीम'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GlassCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          'assets/brand_logo.png',
                          width: 72,
                          height: 72,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'UP Info Hub (Windows)',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                            Text(
                              'Offline-First + Live Sync • वर्ज़न 1.1.$kCurrentAppBuild',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: p.accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              _lastDbSync != null
                                  ? 'ऑफ़लाइन DB अंतिम सिंक: $_lastDbSync'
                                  : 'ऑफ़लाइन DB: बंडल्ड पैक (ऑटो-सिंक चालू)',
                              style: TextStyle(fontSize: 11.8, color: p.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'बैकग्राउंड लाइव सिंक',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: p.accent,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'ऑटो लाइव सिंक (ऐप खुलने व चलते समय)',
                          style: TextStyle(color: p.textPrimary, fontSize: 14),
                        ),
                        subtitle: Text(
                          sync.lastSyncMs > 0
                              ? 'अंतिम सिंक: ${OfflineCache.formatTimeAgoHi(sync.lastSyncMs)} • ${sync.lastSummary}'
                              : 'अभी तक सिंक नहीं हुआ',
                          style: TextStyle(color: p.textSecondary, fontSize: 12),
                        ),
                        value: sync.autoEnabled,
                        onChanged: (val) => sync.setAutoEnabled(val),
                      ),
                      Row(
                        children: [
                          Text(
                            'सिंक अंतराल:',
                            style: TextStyle(color: p.textPrimary, fontSize: 13.5),
                          ),
                          const SizedBox(width: 12),
                          DropdownButton<int>(
                            value: sync.intervalMinutes,
                            dropdownColor: p.dialogTop,
                            items: LiveSyncEngine.intervalChoices
                                .map(
                                  (m) => DropdownMenuItem(
                                    value: m,
                                    child: Text(
                                      LiveSyncEngine.intervalLabelHi(m),
                                      style: TextStyle(color: p.textPrimary, fontSize: 13),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) async {
                              if (val == null) return;
                              await sync.setIntervalMinutes(val);
                              if (_schedulerEnabled && val > 0) {
                                await WindowsScheduler.enable(intervalMinutes: val);
                              }
                            },
                          ),
                          const Spacer(),
                          FilledButton.icon(
                            onPressed: sync.isSyncing
                                ? null
                                : () async {
                                    setState(() => _status = 'लाइव सिंक चल रहा है...');
                                    final res = await sync.syncAll(reason: 'settings');
                                    final dbTs = await OfflineDbSync.lastUpdatedLabel();
                                    await _refreshCacheStats();
                                    if (!mounted) return;
                                    setState(() {
                                      _lastDbSync = dbTs;
                                      _status = res.summary;
                                    });
                                  },
                            icon: sync.isSyncing
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.sync_rounded, size: 17),
                            label: const Text('अभी लाइव सिंक करें'),
                          ),
                        ],
                      ),
                      const Divider(height: 18),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'ऐप बंद होने पर भी बैकग्राउंड सिंक (Task Scheduler)',
                          style: TextStyle(color: p.textPrimary, fontSize: 13.8),
                        ),
                        subtitle: Text(
                          'डिफ़ॉल्ट रूप से बंद (OFF)। चालू करने पर बिना एडमिन अधिकार के Windows Task Scheduler "UPInfoHubBackgroundSync" हर अंतराल में "--sync-only" चलाता है।'
                          '${sync.lastBgSyncMs > 0 ? "\nआखिरी बैकग्राउंड सिंक: ${OfflineCache.formatTimeAgoHi(sync.lastBgSyncMs)} • ${sync.lastBgSummary}" : ""}',
                          style: TextStyle(color: p.textSecondary, fontSize: 11.8),
                        ),
                        value: _schedulerEnabled,
                        onChanged: _schedulerBusy
                            ? null
                            : (val) async {
                                setState(() => _schedulerBusy = true);
                                final res = val
                                    ? await WindowsScheduler.enable(
                                        intervalMinutes: sync.intervalMinutes <= 0
                                            ? 30
                                            : sync.intervalMinutes,
                                      )
                                    : await WindowsScheduler.disable();
                                final active = await WindowsScheduler.isEnabled();
                                if (!mounted) return;
                                setState(() {
                                  _schedulerBusy = false;
                                  _schedulerEnabled = active;
                                  _status = res.message;
                                });
                              },
                      ),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Close बटन दबाने पर System Tray में छुपाएं',
                          style: TextStyle(color: p.textPrimary, fontSize: 13.8),
                        ),
                        subtitle: Text(
                          'चालू रखने पर X दबाने से ऐप पूरी तरह बंद नहीं होगा; System Tray आइकन से खोलें, सिंक करें या बंद करें।',
                          style: TextStyle(color: p.textSecondary, fontSize: 11.8),
                        ),
                        value: _closeToTray,
                        onChanged: (val) async {
                          await DesktopLifecycle.instance.setCloseToTray(val);
                          if (!mounted) return;
                          setState(() => _closeToTray = val);
                        },
                      ),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Windows के साथ शुरू करें',
                          style: TextStyle(color: p.textPrimary, fontSize: 13.8),
                        ),
                        subtitle: Text(
                          'डिफ़ॉल्ट रूप से बंद (OFF)। चालू करने पर लॉग-इन के साथ UP Info Hub स्वतः खुल जाएगा।',
                          style: TextStyle(color: p.textSecondary, fontSize: 11.8),
                        ),
                        value: _launchAtStartup,
                        onChanged: (val) async {
                          final actual = await DesktopLifecycle.instance.setLaunchAtStartup(val);
                          if (!mounted) return;
                          setState(() => _launchAtStartup = actual);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Liquid Glass थीम चुनें (8 प्रीसेट)',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: p.accent,
                  ),
                ),
                const SizedBox(height: 12),
                ...AppThemePreset.values.map((preset) {
                  final active = controller.preset == preset;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GlassCard(
                      onTap: () => controller.setPreset(preset),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [preset.previewStart, preset.previewEnd],
                              ),
                              border: Border.all(color: Colors.white54),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  preset.titleHi,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: p.textPrimary,
                                  ),
                                ),
                                Text(
                                  preset.subtitleHi,
                                  style: TextStyle(fontSize: 12, color: p.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          if (active)
                            Icon(Icons.check_circle_rounded, color: p.accent, size: 22),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 16),
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ऑफ़लाइन कैश व ऐप जानकारी',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.storage_rounded, color: p.accent),
                        title: Text(
                          'ऑफ़लाइन कैश आकार',
                          style: TextStyle(color: p.textPrimary),
                        ),
                        subtitle: Text(
                          '$_cacheItems आइटम • ${OfflineCache.formatSizeHi(_cacheBytes)} (सीमा: 50 MB LRU)',
                          style: TextStyle(color: p.textSecondary, fontSize: 12),
                        ),
                      ),
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.cloud_done_rounded, color: p.accent),
                        title: Text(
                          'डेटा स्रोत (लाइव पोर्टल्स)',
                          style: TextStyle(color: p.textPrimary),
                        ),
                        subtitle: Text(
                          'upbhulekh.gov.in (PublicBhuApi), igrsup.gov.in, vaad.up.gov.in, upbhunaksha.gov.in, services.ecourts.gov.in, ncert.nic.in',
                          style: TextStyle(color: p.textSecondary, fontSize: 12),
                        ),
                      ),
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.info_outline_rounded, color: p.accent),
                        title: Text('वर्ज़न', style: TextStyle(color: p.textPrimary)),
                        subtitle: Text(
                          'UP Info Hub 1.1.$kCurrentAppBuild (Android Vrbx84/up-info-hub से पोर्ट किया गया)',
                          style: TextStyle(color: p.textSecondary, fontSize: 12),
                        ),
                      ),
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.warning_amber_rounded, color: p.accent),
                        title: Text('डिस्क्लेमर', style: TextStyle(color: p.textPrimary)),
                        subtitle: Text(
                          'अनऑफिशियल ऐप। कोर्ट/बैंक/सरकारी काम के लिए तहसील/CSC से प्रमाणित प्रति लें।',
                          style: TextStyle(color: p.textSecondary, fontSize: 12),
                        ),
                      ),
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: _resetJwtToo,
                        onChanged: (v) => setState(() => _resetJwtToo = v ?? false),
                        title: Text(
                          'कैश साफ़ करते समय JWT सेशन भी रीसेट करें (वैकल्पिक)',
                          style: TextStyle(color: p.textSecondary, fontSize: 12.5),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _syncingDb
                                ? null
                                : () async {
                                    setState(() {
                                      _syncingDb = true;
                                      _status = 'ऑफ़लाइन PIN/IFSC डेटाबेस ऑनलाइन सिंक हो रहा है...';
                                    });
                                    final msg = await OfflineDbSync.syncNow(force: true);
                                    final ts = await OfflineDbSync.lastUpdatedLabel();
                                    if (!mounted) return;
                                    setState(() {
                                      _syncingDb = false;
                                      _lastDbSync = ts;
                                      _status = msg;
                                    });
                                  },
                            icon: _syncingDb
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.sync_rounded, size: 18),
                            label: const Text('ऑफ़लाइन DB अपडेट करें'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () async {
                              await OfflineCache.instance.clearAll();
                              IgrsApi.clearMemCaches();
                              await MandiApi.clearCache();
                              if (_resetJwtToo) {
                                await BhulekhApi.instance.clearCache();
                              } else {
                                await BhulekhApi.instance.clearApiCacheOnly();
                              }
                              await _refreshCacheStats();
                              if (!mounted) return;
                              setState(() {
                                _status = _resetJwtToo
                                    ? 'सभी ऑफ़लाइन कैश व JWT सेशन साफ़ हो गए।'
                                    : 'सभी ऑफ़लाइन कैश साफ़ हो गए (JWT सेशन सुरक्षित)।';
                              });
                            },
                            icon: const Icon(Icons.delete_sweep_rounded),
                            label: const Text('कैश साफ़ करें'),
                          ),
                          FilledButton.icon(
                            onPressed: _checkingUpdate
                                ? null
                                : () async {
                                    setState(() {
                                      _checkingUpdate = true;
                                      _status = 'GitHub से नया वर्ज़न चेक हो रहा है...';
                                    });
                                    final info = await AppStore.checkForAppUpdate();
                                    if (!mounted) return;
                                    setState(() {
                                      _checkingUpdate = false;
                                      _update = info;
                                      if (info == null) {
                                        _status = 'अपडेट चेक नहीं हो सका (इंटरनेट जांचें)।';
                                      } else if (info.isNewer) {
                                        _status = 'नया अपडेट उपलब्ध है: ${info.tagName}!';
                                      } else {
                                        _status = 'आप पहले से नवीनतम वर्ज़न (v$kCurrentAppBuild) पर हैं।';
                                      }
                                    });
                                  },
                            icon: _checkingUpdate
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.system_update_rounded, size: 18),
                            label: const Text('अपडेट चेक करें'),
                          ),
                        ],
                      ),
                      if (_update != null && _update!.isNewer) ...[
                        const SizedBox(height: 10),
                        TextButton.icon(
                          onPressed: () {
                            final url = _update!.setupDownloadUrl ?? _update!.releaseUrl;
                            launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
                          },
                          icon: const Icon(Icons.download_rounded),
                          label: Text('${_update!.tagName} Setup (.exe) डाउनलोड करें'),
                        ),
                      ],
                      if (_status != null) ...[
                        const SizedBox(height: 8),
                        Text(_status!, style: TextStyle(color: p.accent, fontSize: 13)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
