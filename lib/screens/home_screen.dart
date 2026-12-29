/// Categorized Liquid Glass Home Dashboard for UP Info Hub (Windows).
/// Full parity with Android Vrbx84/up-bhulekh v1.12.32 (v32):
///  - Rebranded UP Info Hub + scalable Category Folder Tabs
///  - Preserved scroll position & active tab (reset only on explicit tab change)
///  - Theme-aware Native / Hybrid / Web / Offline badges on every card
///  - Plain "नाम खोजें" bar (no example names) + Ctrl+K global bilingual popup
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:up_bhulekh_windows/api/vaad_api.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/screens/circle_rate_screen.dart';
import 'package:up_bhulekh_windows/screens/ecourts_screen.dart';
import 'package:up_bhulekh_windows/screens/global_search_popup.dart';
import 'package:up_bhulekh_windows/screens/guides_screen.dart';
import 'package:up_bhulekh_windows/screens/ifsc_screen.dart';
import 'package:up_bhulekh_windows/screens/jansunwai_screen.dart';
import 'package:up_bhulekh_windows/screens/khatauni_screen.dart';
import 'package:up_bhulekh_windows/screens/land_glossary_screen.dart';
import 'package:up_bhulekh_windows/screens/mandi_rate_screen.dart';
import 'package:up_bhulekh_windows/screens/monitor_screen.dart';
import 'package:up_bhulekh_windows/screens/naksha_screen.dart';
import 'package:up_bhulekh_windows/screens/ncert_screen.dart';
import 'package:up_bhulekh_windows/screens/portal_browser_screen.dart';
import 'package:up_bhulekh_windows/screens/postal_pin_screen.dart';
import 'package:up_bhulekh_windows/screens/registry_screen.dart';
import 'package:up_bhulekh_windows/screens/saved_pdfs_screen.dart';
import 'package:up_bhulekh_windows/screens/services_screen.dart';
import 'package:up_bhulekh_windows/screens/settings_screen.dart';
import 'package:up_bhulekh_windows/screens/tools_screen.dart';
import 'package:up_bhulekh_windows/screens/up_police_screen.dart';
import 'package:up_bhulekh_windows/screens/vaad_screen.dart';
import 'package:up_bhulekh_windows/screens/varasat_screen.dart';
import 'package:up_bhulekh_windows/screens/vault_screen.dart';
import 'package:up_bhulekh_windows/screens/weather_screen.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/app_store.dart';
import 'package:up_bhulekh_windows/utils/live_sync_engine.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';
import 'package:up_bhulekh_windows/utils/pinned_services.dart';
import 'package:up_bhulekh_windows/utils/records_vault.dart';
import 'package:url_launcher/url_launcher.dart';

enum _PortalMode {
  native('Native'),
  hybrid('Hybrid'),
  web('Web'),
  local('Offline');

  final String label;
  const _PortalMode(this.label);
}

class _MenuEntry {
  final String title;
  final String subtitle;
  final IconData icon;
  final _PortalMode mode;
  final VoidCallback onTap;

  const _MenuEntry(this.title, this.subtitle, this.icon, this.mode, this.onTap);

  /// Stable identifier for pinning services across sessions.
  String get pinId => title.replaceAll(RegExp(r'\s*\(\d+\)$'), '');
}

class _HomeCategoryTab {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<MapEntry<String, List<_MenuEntry>>> sections;

  const _HomeCategoryTab({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.sections,
  });

  int get itemCount => sections.fold<int>(0, (sum, s) => sum + s.value.length);
}

class _PortalModeBadge extends StatelessWidget {
  final _PortalMode mode;
  const _PortalModeBadge(this.mode);

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final darkCard = p.textPrimary.computeLuminance() > 0.5;
    late final Color bg;
    late final Color border;
    late final Color fg;

    switch (mode) {
      case _PortalMode.native:
        if (darkCard) {
          bg = const Color(0x2E22C55E);
          border = const Color(0x7322C55E);
          fg = const Color(0xFF4ADE80);
        } else {
          bg = const Color(0x1F15803D);
          border = const Color(0x5515803D);
          fg = const Color(0xFF15803D);
        }
        break;
      case _PortalMode.hybrid:
        if (darkCard) {
          bg = const Color(0x2EF59E0B);
          border = const Color(0x73F59E0B);
          fg = const Color(0xFFFBBF24);
        } else {
          bg = const Color(0x1FB45309);
          border = const Color(0x55B45309);
          fg = const Color(0xFFB45309);
        }
        break;
      case _PortalMode.web:
        if (darkCard) {
          bg = const Color(0x2E38BDF8);
          border = const Color(0x7338BDF8);
          fg = const Color(0xFF7DD3FC);
        } else {
          bg = const Color(0x1F0369A1);
          border = const Color(0x550369A1);
          fg = const Color(0xFF0369A1);
        }
        break;
      case _PortalMode.local:
        if (darkCard) {
          bg = const Color(0x24FFFFFF);
          border = const Color(0x4DFFFFFF);
          fg = const Color(0xFFE2E8F0);
        } else {
          bg = const Color(0x180F172A);
          border = const Color(0x3D0F172A);
          fg = const Color(0xFF334155);
        }
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: border, width: 0.9),
      ),
      child: Text(
        mode.label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
        maxLines: 1,
        softWrap: false,
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _globalSearchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  String _selectedTabId = 'land';
  List<FavoriteVillage> _favVillages = [];
  List<FavoriteOwner> _favOwners = [];
  List<String> _pinnedServiceIds = [];
  UpdateInfo? _availableUpdate;
  int _alertCount = 0;
  int _vaultCount = 0;

  @override
  void initState() {
    super.initState();
    LiveSyncEngine.instance.addListener(_onSyncUpdate);
    _loadDashboardData();
    _checkUpdatesQuietly();
    LiveSyncEngine.instance.startScheduler();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || LiveSyncEngine.disableAutoSyncForTest) return;
      LiveSyncEngine.instance.syncAll(reason: 'launch');
    });
  }

  void _onSyncUpdate() {
    if (!mounted) return;
    final eng = LiveSyncEngine.instance;
    if (eng.latestUpdate != null && eng.latestUpdate!.isNewer) {
      _availableUpdate = eng.latestUpdate;
    }
    if (eng.alertCount != _alertCount && !eng.isSyncing) {
      _loadDashboardData();
    } else {
      setState(() {});
    }
  }

  Future<void> _loadDashboardData() async {
    final fv = await AppStore.loadFavoriteVillages();
    final fo = await AppStore.loadFavoriteOwners();
    final mk = await AppStore.loadMonitored();
    final vt = await RecordsVault.loadAll();
    final pins = await PinnedServices.load();
    if (!mounted) return;
    setState(() {
      _favVillages = fv;
      _favOwners = fo;
      _alertCount = mk.where((m) => m.lastChanges.isNotEmpty).length;
      _vaultCount = vt.length;
      _pinnedServiceIds = pins;
    });
  }

  Future<void> _togglePinService(String pinId) async {
    final wasPinned = _pinnedServiceIds.contains(pinId);
    final next = await PinnedServices.toggle(pinId);
    if (!mounted) return;
    setState(() => _pinnedServiceIds = next);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(
          wasPinned
              ? '"$pinId" पिन से हटाया गया।'
              : next.contains(pinId)
                  ? '"$pinId" शीर्ष पर पिन हुआ।'
                  : 'अधिकतम ${PinnedServices.maxPins} सेवाएँ पिन हो सकती हैं।',
        ),
      ),
    );
  }

  Future<void> _triggerLiveSync() async {
    await LiveSyncEngine.instance.syncAll(reason: 'manual');
    await _loadDashboardData();
  }

  void _showSyncStatusDialog() {
    final p = ThemeScope.paletteOf(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AnimatedBuilder(
        animation: LiveSyncEngine.instance,
        builder: (_, __) {
          final eng = LiveSyncEngine.instance;
          final lastBg = eng.lastBgSyncMs > 0
              ? '${OfflineCache.formatTimeAgoHi(eng.lastBgSyncMs)} • ${eng.lastBgSummary}'
              : 'अभी तक नहीं चला (सेटिंग से चालू करें)';
          return AlertDialog(
            backgroundColor: p.dialogTop,
            title: Row(
              children: [
                Icon(Icons.sync_rounded, color: p.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'लाइव सिंक स्थिति',
                    style: TextStyle(color: p.textPrimary, fontSize: 17),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eng.lastSummary.isNotEmpty ? eng.lastSummary : 'सिंक के लिए तैयार',
                      style: TextStyle(
                        color: p.accent,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'आखिरी बैकग्राउंड सिंक: $lastBg',
                      style: TextStyle(color: p.textSecondary, fontSize: 12),
                    ),
                    const Divider(height: 18),
                    ...eng.tasks.map((t) {
                      IconData icon;
                      Color color;
                      switch (t.status) {
                        case SyncTaskStatus.ok:
                          icon = Icons.check_circle_rounded;
                          color = const Color(0xFF4ADE80);
                          break;
                        case SyncTaskStatus.running:
                          icon = Icons.sync_rounded;
                          color = p.accent;
                          break;
                        case SyncTaskStatus.offline:
                          icon = Icons.cloud_off_rounded;
                          color = const Color(0xFFFBBF24);
                          break;
                        case SyncTaskStatus.error:
                          icon = Icons.error_rounded;
                          color = Colors.redAccent;
                          break;
                        default:
                          icon = Icons.schedule_rounded;
                          color = p.textSecondary;
                          break;
                      }
                      final ts = t.lastRunMs > 0
                          ? OfflineCache.formatTimeAgoHi(t.lastRunMs)
                          : '-';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(icon, size: 17, color: color),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${t.labelHi}  ($ts)',
                                    style: TextStyle(
                                      color: p.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (t.message.isNotEmpty)
                                    Text(
                                      t.message,
                                      style: TextStyle(
                                        color: p.textSecondary,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('बंद करें'),
              ),
              FilledButton.icon(
                onPressed: eng.isSyncing ? null : _triggerLiveSync,
                icon: const Icon(Icons.sync_rounded, size: 17),
                label: Text(eng.isSyncing ? 'चल रहा है...' : 'अभी सिंक करें'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSyncStatusPill(GlassPalette p) {
    final eng = LiveSyncEngine.instance;
    Color dotColor;
    switch (eng.state) {
      case SyncState.syncing:
        dotColor = const Color(0xFF38BDF8);
        break;
      case SyncState.offline:
        dotColor = const Color(0xFFFBBF24);
        break;
      case SyncState.partial:
        dotColor = const Color(0xFFFB923C);
        break;
      case SyncState.error:
        dotColor = const Color(0xFFEF5350);
        break;
      case SyncState.idle:
        dotColor = const Color(0xFF4ADE80);
        break;
    }
    return InkWell(
      borderRadius: BorderRadius.circular(50),
      onTap: _showSyncStatusDialog,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(50),
          color: p.cardTop.withValues(alpha: 0.55),
          border: Border.all(color: p.bannerBorder, width: 0.9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dotColor,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              eng.pillLabel(),
              style: TextStyle(
                fontSize: 11.2,
                fontWeight: FontWeight.w700,
                color: p.bannerContent,
              ),
              maxLines: 1,
              softWrap: false,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _checkUpdatesQuietly() async {
    final info = await AppStore.checkForAppUpdate();
    if (mounted && info != null && info.isNewer) {
      setState(() => _availableUpdate = info);
    }
  }

  @override
  void dispose() {
    LiveSyncEngine.instance.removeListener(_onSyncUpdate);
    LiveSyncEngine.instance.stopScheduler();
    _globalSearchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _open(BuildContext context, Widget page) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => page))
        .then((_) => _loadDashboardData());
  }

  void _openWeb(BuildContext context, String title, String url) {
    _open(context, PortalBrowserScreen(title: title, url: url));
  }

  void _openGlobalSearch({
    String? query,
    District? district,
    Tehsil? tehsil,
    Village? village,
  }) {
    final q = (query ?? _globalSearchCtrl.text).trim();
    showGlobalSearchPopup(
      context,
      initialQuery: q,
      initialDistrict: district,
      initialTehsil: tehsil,
      initialVillage: village,
    ).then((_) => _loadDashboardData());
  }

  void _selectTab(String tabId) {
    if (_selectedTabId == tabId) return;
    setState(() => _selectedTabId = tabId);
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.jumpTo(0);
    }
  }

  List<_HomeCategoryTab> _buildTabs(BuildContext context) {
    return [
      _HomeCategoryTab(
        id: 'land',
        title: 'भूमि रिकॉर्ड',
        subtitle: 'खतौनी, खसरा, नक्शा, वाद, वरासत, रजिस्ट्री',
        icon: Icons.landscape_rounded,
        sections: [
          MapEntry('खतौनी व मॉनिटर', [
            _MenuEntry(
              'खतौनी',
              'जमीन का खतौनी विवरण देखें',
              Icons.receipt_long_rounded,
              _PortalMode.native,
              () => _open(context, const KhatauniScreen()),
            ),
            _MenuEntry(
              'खसरा देखें',
              'गाटा संख्या से खाता व खातेदार',
              Icons.pin_drop_rounded,
              _PortalMode.native,
              () => _open(context, const KhatauniScreen()),
            ),
            _MenuEntry(
              'पिछली देखी गई खतौनी',
              'आखिरी खोला गया जिला/ग्राम तुरंत खोलें',
              Icons.history_rounded,
              _PortalMode.native,
              () => _open(context, const KhatauniScreen(openRecent: true)),
            ),
            _MenuEntry(
              _alertCount > 0 ? 'खतौनी मॉनिटर ($_alertCount)' : 'खतौनी मॉनिटर',
              'पिन ग्राम/खातेदार व बदलाव जांच',
              Icons.notifications_active_rounded,
              _PortalMode.native,
              () => _open(context, const MonitorScreen()),
            ),
          ]),
          MapEntry('नक्शा, वाद व वरासत', [
            _MenuEntry(
              'भू-नक्शा',
              'ग्राम/गाटा चुनकर नक्शा देखें',
              Icons.map_rounded,
              _PortalMode.native,
              () => _open(context, const NakshaScreen()),
            ),
            _MenuEntry(
              'वाद स्थिति',
              'कंप्यूटरीकृत वाद संख्या से',
              Icons.gavel_rounded,
              _PortalMode.native,
              () => _open(context, const VaadScreen(initialMode: VaadApi.modeCase)),
            ),
            _MenuEntry(
              'गाटा द्वारा वाद',
              'जिला/तहसील/ग्राम/गाटा से',
              Icons.grid_view_rounded,
              _PortalMode.native,
              () => _open(context, const VaadScreen(initialMode: VaadApi.modeGata)),
            ),
            _MenuEntry(
              'वादी/प्रतिवादी वाद',
              'नाम से वाद खोजें',
              Icons.person_search_rounded,
              _PortalMode.native,
              () => _open(context, const VaadScreen(initialMode: VaadApi.modeParty)),
            ),
            _MenuEntry(
              'वरासत स्थिति',
              'आवेदन संख्या से स्थिति देखें',
              Icons.family_restroom_rounded,
              _PortalMode.native,
              () => _open(context, const VarasatScreen()),
            ),
          ]),
          MapEntry('रजिस्ट्री व रिकॉर्ड', [
            _MenuEntry(
              'जमीन की रजिस्ट्री',
              'जिला/SRO/ग्राम चुनकर सूची देखें',
              Icons.description_rounded,
              _PortalMode.hybrid,
              () => _open(context, const RegistryScreen()),
            ),
            _MenuEntry(
              'सर्कल रेट',
              'जिला/SRO चुनकर दर सूची देखें',
              Icons.picture_as_pdf_rounded,
              _PortalMode.native,
              () => _open(context, const CircleRateScreen()),
            ),
            _MenuEntry(
              'सेव PDF',
              'डाउनलोड की गई खतौनी PDF',
              Icons.folder_special_rounded,
              _PortalMode.local,
              () => _open(context, const SavedPdfsScreen()),
            ),
            _MenuEntry(
              'क्षेत्रफल कैलकुलेटर',
              'हेक्टेयर / एकड़ / बीघा',
              Icons.calculate_rounded,
              _PortalMode.local,
              () => _open(context, const ToolsScreen()),
            ),
          ]),
        ],
      ),
      _HomeCategoryTab(
        id: 'mandi',
        title: 'मंडी व मौसम',
        subtitle: 'दैनिक मंडी रेट व 7-दिन मौसम',
        icon: Icons.storefront_rounded,
        sections: [
          MapEntry('मंडी व किसान मौसम', [
            _MenuEntry(
              'मंडी भाव (दैनिक)',
              'ताज़ा कृषि मंडी रेट देखें',
              Icons.agriculture_rounded,
              _PortalMode.native,
              () => _open(context, const MandiRateScreen()),
            ),
            _MenuEntry(
              'किसान मौसम (7-दिन)',
              'UP के 75 जिलों का लाइव मौसम व बारिश',
              Icons.wb_sunny_rounded,
              _PortalMode.native,
              () => _open(context, const WeatherScreen()),
            ),
          ]),
        ],
      ),
      _HomeCategoryTab(
        id: 'portals',
        title: 'सरकारी पोर्टल',
        subtitle: 'जनसुनवाई, PM-Kisan, राशन, बिजली, वोटर',
        icon: Icons.public_rounded,
        sections: [
          MapEntry('शिकायत व प्रमाण-पत्र', [
            _MenuEntry(
              'जनसुनवाई / IGRS',
              'शिकायत संख्या व मोबाइल से स्थिति',
              Icons.record_voice_over_rounded,
              _PortalMode.native,
              () => _open(context, const JansunwaiScreen()),
            ),
            _MenuEntry(
              'आय/जाति/निवास (Status)',
              'आवेदन संख्या, SLA गाइड व ऑफ़लाइन SRN',
              Icons.verified_user_rounded,
              _PortalMode.hybrid,
              () => _open(context, const EdistrictStatusScreen()),
            ),
            _MenuEntry(
              'राजस्व अधिकारी संपर्क',
              'जिला चुनकर संपर्क सूची (ऑफ़लाइन कैश सहित)',
              Icons.contact_phone_rounded,
              _PortalMode.hybrid,
              () => _open(context, const OfficerContactsScreen()),
            ),
            _MenuEntry(
              'eDistrict / eSathi UP',
              'आय, जाति, निवास सेवाएं (वेब)',
              Icons.assignment_ind_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'eDistrict / eSathi UP', 'https://edistrict.up.gov.in/'),
            ),
          ]),
          MapEntry('किसान, राशन व पंचायत', [
            _MenuEntry(
              'PM-Kisan सम्मान निधि',
              'किसान किस्त व Beneficiary स्टेटस',
              Icons.agriculture_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'PM-Kisan सम्मान निधि', 'https://pmkisan.gov.in/'),
            ),
            _MenuEntry(
              'UP राशन कार्ड (FCS)',
              'राशन कार्ड सूची व पात्रता देखें',
              Icons.rice_bowl_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'UP राशन कार्ड (FCS)', 'https://fcs.up.gov.in/'),
            ),
            _MenuEntry(
              'eGramSwaraj / पंचायत',
              'ग्राम पंचायत कार्य व भुगतान रिपोर्ट',
              Icons.account_balance_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'eGramSwaraj / पंचायत', 'https://egramswaraj.gov.in/'),
            ),
            _MenuEntry(
              'परिवार आईडी (Family ID)',
              'एक परिवार एक पहचान पंजीकरण',
              Icons.family_restroom_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'परिवार आईडी (Family ID)', 'https://familyid.up.gov.in/'),
            ),
          ]),
          MapEntry('शिक्षा, पेंशन व रोजगार', [
            _MenuEntry(
              'UP छात्रवृत्ति (Scholarship)',
              'छात्रवृत्ति आवेदन व भुगतान स्टेटस',
              Icons.school_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'UP छात्रवृत्ति', 'https://scholarship.up.gov.in/'),
            ),
            _MenuEntry(
              'UP पेंशन पोर्टल (SSPY)',
              'वृद्धावस्था, विधवा व दिव्यांग पेंशन',
              Icons.volunteer_activism_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'UP पेंशन पोर्टल (SSPY)', 'https://sspy-up.gov.in/'),
            ),
            _MenuEntry(
              'UP रोजगार संगम (Sewayojan)',
              'सरकारी/प्राइवेट नौकरी पंजीकरण',
              Icons.work_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'UP रोजगार संगम', 'https://sewayojan.up.nic.in/'),
            ),
          ]),
          MapEntry('न्यायालय व पुलिस', [
            _MenuEntry(
              'eCourts ज़िला न्यायालय',
              'CNR / केस स्थिति (Hybrid + ऑफ़लाइन कैश)',
              Icons.balance_rounded,
              _PortalMode.hybrid,
              () => _open(context, const EcourtsScreen()),
            ),
            _MenuEntry(
              'UP पुलिस जनहित सेवाएं',
              '112/1090 हेल्पलाइन, e-FIR व सत्यापन',
              Icons.local_police_rounded,
              _PortalMode.hybrid,
              () => _open(context, const UpPoliceScreen()),
            ),
          ]),
          MapEntry('अन्य उपयोगी पोर्टल', [
            _MenuEntry(
              'UP बिजली बिल (UPPCL)',
              'बिजली बिल देखें और भुगतान करें',
              Icons.bolt_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'UP बिजली बिल (UPPCL)', 'https://uppcl.org/'),
            ),
            _MenuEntry(
              'वोटर पोर्टल (ECI)',
              'मतदाता सूची, EPIC व फॉर्म स्थिति',
              Icons.how_to_vote_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'वोटर पोर्टल (ECI)', 'https://voters.eci.gov.in/'),
            ),
            _MenuEntry(
              'जनसुनवाई (वेब पोर्टल)',
              'ऑनलाइन शिकायत व निस्तारण',
              Icons.language_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'जनसुनवाई / IGRS', 'https://jansunwai.up.nic.in/'),
            ),
            _MenuEntry(
              'UP भूलेख (ऑफिशियल वेब)',
              'सीधा आधिकारिक पोर्टल खोलें',
              Icons.public_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'UP भूलेख (ऑफिशियल वेब)', 'https://upbhulekh.gov.in/'),
            ),
          ]),
        ],
      ),
      _HomeCategoryTab(
        id: 'education',
        title: 'शिक्षा व नौकरी',
        subtitle: 'UP बोर्ड, भर्ती, छात्रवृत्ति (ऑफिशियल)',
        icon: Icons.school_rounded,
        sections: [
          MapEntry('UP भर्ती व परीक्षा बोर्ड', [
            _MenuEntry(
              'UP पुलिस भर्ती (UPPRPB)',
              'सिपाही, SI व पुलिस भर्ती बोर्ड',
              Icons.local_police_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'UPPRPB भर्ती', 'https://uppbpb.gov.in/'),
            ),
            _MenuEntry(
              'UPSSSC पोर्टल',
              'PET, लेखपाल व समूह-ग भर्ती',
              Icons.work_outline_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'UPSSSC', 'https://upsssc.gov.in/'),
            ),
            _MenuEntry(
              'UPPSC पोर्टल',
              'PCS, RO/ARO व राज्य सेवा परीक्षा',
              Icons.account_balance_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'UPPSC', 'https://uppsc.up.nic.in/'),
            ),
            _MenuEntry(
              'UP पॉलिटेक्निक (JEECUP)',
              'डिप्लोमा प्रवेश परीक्षा व काउंसलिंग',
              Icons.engineering_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'JEECUP', 'https://jeecup.admissions.nic.in/'),
            ),
            _MenuEntry(
              'UP बोर्ड (UPMSP)',
              'कक्षा 10वीं / 12वीं बोर्ड रिज़ल्ट',
              Icons.menu_book_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'UPMSP Board', 'https://upmsp.edu.in/'),
            ),
            _MenuEntry(
              'UP रोजगार संगम (Sewayojan)',
              'सरकारी/प्राइवेट नौकरी पंजीकरण',
              Icons.work_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'UP रोजगार संगम', 'https://sewayojan.up.nic.in/'),
            ),
          ]),
          MapEntry('केंद्रीय भर्ती व परीक्षा', [
            _MenuEntry(
              'SSC पोर्टल',
              'CGL, CHSL, GD व MTS परीक्षा',
              Icons.assignment_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'SSC', 'https://ssc.gov.in/'),
            ),
            _MenuEntry(
              'UPSC पोर्टल',
              'IAS, NDA, CDS व सिविल सेवा',
              Icons.workspace_premium_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'UPSC', 'https://www.upsc.gov.in/'),
            ),
            _MenuEntry(
              'रेलवे भर्ती (RRB Apply)',
              'Group D, NTPC, ALP व JE आवेदन',
              Icons.train_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'RRB Apply', 'https://www.rrbapply.gov.in/'),
            ),
            _MenuEntry(
              'NTA परीक्षा',
              'NEET, JEE Main व CUET पोर्टल',
              Icons.quiz_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'NTA', 'https://nta.ac.in/'),
            ),
            _MenuEntry(
              'बैंक भर्ती (IBPS)',
              'PO, Clerk व RRB बैंक परीक्षा',
              Icons.savings_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'IBPS', 'https://www.ibps.in/'),
            ),
            _MenuEntry(
              'National Career Service (NCS)',
              'भारत सरकार रोजगार पोर्टल',
              Icons.badge_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'NCS Portal', 'https://ncs.gov.in/'),
            ),
          ]),
          MapEntry('स्कूल, छात्रवृत्ति व पढ़ाई', [
            _MenuEntry(
              'CBSE बोर्ड / रिज़ल्ट',
              'CBSE नोटिस, 10वीं/12वीं परिणाम',
              Icons.school_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'CBSE', 'https://www.cbse.gov.in/'),
            ),
            _MenuEntry(
              'UP छात्रवृत्ति (Scholarship)',
              'छात्रवृत्ति आवेदन व भुगतान स्टेटस',
              Icons.volunteer_activism_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'UP छात्रवृत्ति', 'https://scholarship.up.gov.in/'),
            ),
            _MenuEntry(
              'राष्ट्रीय छात्रवृत्ति (NSP)',
              'केंद्रीय छात्रवृत्ति आवेदन पोर्टल',
              Icons.card_membership_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'National Scholarship', 'https://scholarships.gov.in/'),
            ),
            _MenuEntry(
              'NCERT किताबें',
              'कक्षा 1 से 12 तक PDF (Hybrid कैटलॉग)',
              Icons.auto_stories_rounded,
              _PortalMode.hybrid,
              () => _open(context, const NcertScreen()),
            ),
            _MenuEntry(
              'DIKSHA ई-लर्निंग',
              'सरकारी डिजिटल पढ़ाई व कोर्स',
              Icons.laptop_chromebook_rounded,
              _PortalMode.web,
              () => _openWeb(context, 'DIKSHA', 'https://diksha.gov.in/'),
            ),
          ]),
        ],
      ),
      _HomeCategoryTab(
        id: 'results',
        title: 'रिज़ल्ट व यूनिवर्सिटी',
        subtitle: 'सभी बोर्ड, यूनिवर्सिटी व कॉलेज (ऑफिशियल)',
        icon: Icons.emoji_events_rounded,
        sections: [
          MapEntry('प्रमुख रिज़ल्ट व मार्कशीट', [
            _MenuEntry('UP बोर्ड रिज़ल्ट (10वीं/12वीं)', 'UPMSP हाईस्कूल व इंटरमीडिएट परिणाम', Icons.school_rounded, _PortalMode.web,
                () => _openWeb(context, 'UP Board Results', 'https://upresults.nic.in/')),
            _MenuEntry('DigiLocker मार्कशीट', 'डिजिटल प्रमाण-पत्र व मार्कशीट', Icons.verified_rounded, _PortalMode.web,
                () => _openWeb(context, 'DigiLocker Results', 'https://results.digilocker.gov.in/')),
            _MenuEntry('भारत सरकार बोर्ड रिज़ल्ट', 'केंद्रीय व राज्य बोर्ड पोर्टल', Icons.public_rounded, _PortalMode.web,
                () => _openWeb(context, 'Govt Board Results', 'https://boardresults.education.gov.in/')),
            _MenuEntry('CBSE रिज़ल्ट', 'आधिकारिक CBSE वेबसाइट व परिणाम', Icons.assignment_turned_in_rounded, _PortalMode.web,
                () => _openWeb(context, 'CBSE Results', 'https://www.cbse.gov.in/')),
            _MenuEntry('रोज़गार समाचार (Official)', 'भारत सरकार की साप्ताहिक भर्ती सूचना', Icons.newspaper_rounded, _PortalMode.web,
                () => _openWeb(context, 'Employment News', 'https://employmentnews.gov.in/')),
          ]),
          MapEntry('UP सरकारी यूनिवर्सिटी', [
            _MenuEntry('PRSU (रज्जू भैया, प्रयागराज)', 'प्रतापगढ़/प्रयागराज क्षेत्र कॉलेज रिज़ल्ट', Icons.account_balance_rounded, _PortalMode.web,
                () => _openWeb(context, 'PRSU Prayagraj', 'https://prsuniv.ac.in/')),
            _MenuEntry('AKTU लखनऊ', 'B.Tech, MBA, Pharmacy परिणाम', Icons.engineering_rounded, _PortalMode.web,
                () => _openWeb(context, 'AKTU Lucknow', 'https://aktu.ac.in/')),
            _MenuEntry('लखनऊ यूनिवर्सिटी', 'UG / PG / सेमेस्टर रिज़ल्ट', Icons.school_rounded, _PortalMode.web,
                () => _openWeb(context, 'Lucknow University', 'https://www.lkouniv.ac.in/')),
            _MenuEntry('CSJMU कानपुर', 'कानपुर यूनिवर्सिटी परीक्षा व रिज़ल्ट', Icons.menu_book_rounded, _PortalMode.web,
                () => _openWeb(context, 'CSJMU Kanpur', 'https://kanpuruniversity.org/')),
            _MenuEntry('VBSPU जौनपुर', 'पूर्वांचल यूनिवर्सिटी परिणाम', Icons.auto_stories_rounded, _PortalMode.web,
                () => _openWeb(context, 'VBSPU Jaunpur', 'https://www.vbspu.ac.in/')),
            _MenuEntry('MGKVP वाराणसी', 'महात्मा गांधी काशी विद्यापीठ रिज़ल्ट', Icons.library_books_rounded, _PortalMode.web,
                () => _openWeb(context, 'MGKVP Varanasi', 'https://www.mgkvp.ac.in/')),
            _MenuEntry('DDUGU गोरखपुर', 'दीनदयाल उपाध्याय गोरखपुर Univ', Icons.domain_rounded, _PortalMode.web,
                () => _openWeb(context, 'DDUGU Gorakhpur', 'https://ddugu.ac.in/')),
          ]),
          MapEntry('केंद्रीय यूनिवर्सिटी', [
            _MenuEntry('इलाहाबाद यूनिवर्सिटी (रिज़ल्ट)', 'AU आधिकारिक पोर्टल व परीक्षा परिणाम', Icons.account_balance_rounded, _PortalMode.web,
                () => _openWeb(context, 'Allahabad Univ', 'https://www.allduniv.ac.in/')),
            _MenuEntry('BHU (काशी हिंदू विश्वविद्यालय)', 'BHU परीक्षा व छात्र पोर्टल', Icons.school_rounded, _PortalMode.web,
                () => _openWeb(context, 'BHU Exam Portal', 'https://bhu.ucanapply.com/')),
            _MenuEntry('AMU (अलीगढ़ मुस्लिम Univ)', 'AMU परीक्षा नियंत्रक रिज़ल्ट', Icons.menu_book_rounded, _PortalMode.web,
                () => _openWeb(context, 'AMU Results', 'https://www.amucontrollerexams.com/')),
            _MenuEntry('DU (दिल्ली यूनिवर्सिटी)', 'DU सेमेस्टर व परीक्षा रिज़ल्ट', Icons.auto_stories_rounded, _PortalMode.web,
                () => _openWeb(context, 'DU Exam Portal', 'https://exam.du.ac.in/')),
            _MenuEntry('JNU (नई दिल्ली)', 'JNU आधिकारिक पोर्टल', Icons.library_books_rounded, _PortalMode.web,
                () => _openWeb(context, 'JNU', 'https://www.jnu.ac.in/')),
            _MenuEntry('IGNOU (ओपन यूनिवर्सिटी)', 'ग्रेड कार्ड व टर्म-एंड रिज़ल्ट', Icons.laptop_chromebook_rounded, _PortalMode.web,
                () => _openWeb(context, 'IGNOU', 'https://www.ignou.ac.in/')),
          ]),
          MapEntry('ऑल-इंडिया राज्य बोर्ड रिज़ल्ट', [
            _MenuEntry('CISCE (ICSE / ISC)', '10वीं व 12वीं बोर्ड पोर्टल', Icons.school_rounded, _PortalMode.web,
                () => _openWeb(context, 'CISCE', 'https://www.cisce.org/')),
            _MenuEntry('बिहार बोर्ड (BSEB)', 'मैट्रिक व इंटर परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'Bihar Board', 'https://biharboardonline.bihar.gov.in/')),
            _MenuEntry('उत्तराखंड बोर्ड (UBSE)', 'UBSE परीक्षा परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'UK Board', 'https://ubse.uk.gov.in/')),
            _MenuEntry('मध्य प्रदेश (MPBSE)', 'MP बोर्ड 10वीं/12वीं परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'MP Board', 'https://mpbse.nic.in/')),
            _MenuEntry('राजस्थान (RBSE)', 'अजमेर बोर्ड परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'Rajasthan Board', 'https://rajeduboard.rajasthan.gov.in/')),
            _MenuEntry('छत्तीसगढ़ (CGBSE)', 'CG बोर्ड परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'CG Board', 'https://cgbse.nic.in/')),
            _MenuEntry('हरियाणा (BSEH)', 'HBSE बोर्ड परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'Haryana Board', 'https://bseh.org.in/')),
            _MenuEntry('झारखंड (JAC)', 'JAC बोर्ड परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'Jharkhand Board', 'https://jac.jharkhand.gov.in/')),
            _MenuEntry('पंजाब (PSEB)', 'PSEB बोर्ड परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'Punjab Board', 'https://www.pseb.ac.in/')),
            _MenuEntry('हिमाचल प्रदेश (HPBOSE)', 'HP बोर्ड परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'HP Board', 'https://hpbose.org/')),
            _MenuEntry('जम्मू-कश्मीर (JKBOSE)', 'JK बोर्ड परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'JK Board', 'https://jkbose.nic.in/')),
            _MenuEntry('महाराष्ट्र (MSBSHSE)', 'SSC / HSC बोर्ड परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'Maharashtra Board', 'https://mahahsscboard.in/')),
            _MenuEntry('गुजरात (GSEB)', 'GSEB बोर्ड परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'Gujarat Board', 'https://www.gseb.org/')),
            _MenuEntry('गोवा (GBSHSE)', 'गोवा बोर्ड परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'Goa Board', 'https://www.gbshse.in/')),
            _MenuEntry('पश्चिम बंगाल 10वीं (WBBSE)', 'Madhyamik बोर्ड परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'WBBSE', 'https://wbbse.wb.gov.in/')),
            _MenuEntry('पश्चिम बंगाल 12वीं (WBCHSE)', 'HS बोर्ड परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'WBCHSE', 'https://wbchse.wb.gov.in/')),
            _MenuEntry('ओडिशा 10वीं (BSE)', 'BSE ओडिशा परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'BSE Odisha', 'https://bseodisha.ac.in/')),
            _MenuEntry('ओडिशा 12वीं (CHSE)', 'CHSE ओडिशा परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'CHSE Odisha', 'https://chseodisha.nic.in/')),
            _MenuEntry('असम 12वीं (AHSEC)', 'AHSEC बोर्ड परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'AHSEC Assam', 'https://ahsec.assam.gov.in/')),
            _MenuEntry('आंध्र प्रदेश (BSEAP)', 'AP बोर्ड परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'AP Board', 'https://www.bse.ap.gov.in/')),
            _MenuEntry('तेलंगाना (TGBIE)', 'TG इंटर परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'TGBIE Telangana', 'https://tgbie.cgg.gov.in/')),
            _MenuEntry('कर्नाटक (KSEAB)', 'SSLC / PUC परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'Karnataka Board', 'https://kseab.karnataka.gov.in/')),
            _MenuEntry('केरल (Pareeksha Bhavan)', 'SSLC परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'Kerala Board', 'https://keralapareekshabhavan.in/')),
            _MenuEntry('तमिलनाडु (DGE)', 'TN बोर्ड परिणाम', Icons.assignment_rounded, _PortalMode.web,
                () => _openWeb(context, 'TN Board', 'https://dge.tn.gov.in/')),
          ]),
        ],
      ),
      _HomeCategoryTab(
        id: 'tools',
        title: 'टूल्स व सेटिंग',
        subtitle: 'PIN, IFSC, कैलकुलेटर व थीम',
        icon: Icons.tune_rounded,
        sections: [
          MapEntry('नागरिक टूल्स व सेटिंग', [
            _MenuEntry(
              'डाकघर / PIN कोड',
              '1.54 लाख+ डाकघर (ऑफ़लाइन + लाइव)',
              Icons.local_post_office_rounded,
              _PortalMode.hybrid,
              () => _open(context, const PostalPinScreen()),
            ),
            _MenuEntry(
              'बैंक IFSC खोज',
              '1.83 लाख+ शाखाएँ (IFSC व नाम से ऑफ़लाइन)',
              Icons.account_balance_rounded,
              _PortalMode.hybrid,
              () => _open(context, const IfscScreen()),
            ),
            _MenuEntry(
              'सरकारी गाइड व ड्राफ़्ट',
              'खतौनी सुधार, वरासत, दाख़िल-ख़ारिज, RTI ड्राफ़्ट',
              Icons.menu_book_rounded,
              _PortalMode.local,
              () => _open(context, const GuidesScreen()),
            ),
            _MenuEntry(
              'भूमि शब्दकोश (ऑफ़लाइन)',
              'खतौनी, मिन्जुमला, वरासत, अंश, बंधक व धाराएँ',
              Icons.library_books_rounded,
              _PortalMode.local,
              () => _open(context, const LandGlossaryScreen()),
            ),
            _MenuEntry(
              'क्षेत्रफल व स्टाम्प कैलकुलेटर',
              '75 जिले बीघा/बिस्वा + स्टाम्प ड्यूटी',
              Icons.calculate_rounded,
              _PortalMode.local,
              () => _open(context, const ToolsScreen()),
            ),
            _MenuEntry(
              _vaultCount > 0 ? 'सेव्ड रिकॉर्ड्स वॉल्ट ($_vaultCount)' : 'सेव्ड रिकॉर्ड्स वॉल्ट',
              'ऑफ़लाइन संग्रह, खोज व JSON/CSV बैकअप',
              Icons.inventory_2_rounded,
              _PortalMode.local,
              () => _open(context, const VaultScreen()),
            ),
            _MenuEntry(
              'सेटिंग / थीम',
              'लिक्विड ग्लास थीम व अपडेट',
              Icons.palette_rounded,
              _PortalMode.local,
              () => _open(context, const SettingsScreen()),
            ),
          ]),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final categoryTabs = _buildTabs(context);
    final activeTab = categoryTabs.firstWhere(
      (t) => t.id == _selectedTabId,
      orElse: () => categoryTabs.first,
    );

    final allEntries = <_MenuEntry>[
      for (final tab in categoryTabs)
        for (final sec in tab.sections) ...sec.value,
    ];
    final pinnedEntries = <_MenuEntry>[];
    for (final pid in _pinnedServiceIds) {
      for (final e in allEntries) {
        if (e.pinId == pid) {
          pinnedEntries.add(e);
          break;
        }
      }
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.digit1, control: true): () => _selectTab('land'),
        const SingleActivator(LogicalKeyboardKey.digit2, control: true): () => _selectTab('mandi'),
        const SingleActivator(LogicalKeyboardKey.digit3, control: true): () => _selectTab('portals'),
        const SingleActivator(LogicalKeyboardKey.digit4, control: true): () => _selectTab('education'),
        const SingleActivator(LogicalKeyboardKey.digit5, control: true): () => _selectTab('results'),
        const SingleActivator(LogicalKeyboardKey.digit6, control: true): () => _selectTab('tools'),
        const SingleActivator(LogicalKeyboardKey.keyR, control: true): () => _triggerLiveSync(),
        const SingleActivator(LogicalKeyboardKey.keyS, control: true, shift: true): () =>
            _triggerLiveSync(),
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_globalSearchCtrl.text.isNotEmpty) {
            setState(() => _globalSearchCtrl.clear());
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: GlassAppBar(
            title: 'UP Info Hub',
            showBack: false,
            actions: [
              Center(child: _buildSyncStatusPill(p)),
              const SizedBox(width: 4),
              IconButton(
                icon: Icon(Icons.inventory_2_rounded, color: p.bannerContent, size: 20),
                tooltip: 'सेव्ड रिकॉर्ड्स वॉल्ट',
                onPressed: () => _open(context, const VaultScreen()),
              ),
              IconButton(
                icon: Icon(Icons.search_rounded, color: p.bannerContent, size: 21),
                tooltip: 'ग्लोबल खोज (Ctrl+K)',
                onPressed: () => _openGlobalSearch(),
              ),
              IconButton(
                icon: Icon(Icons.settings_rounded, color: p.bannerContent, size: 20),
                tooltip: 'सेटिंग / थीम',
                onPressed: () => _open(context, const SettingsScreen()),
              ),
            ],
          ),
          body: LayoutBuilder(
            builder: (context, viewport) {
              final wideDesktop = viewport.maxWidth >= 1020;
              final mainContent = Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1020),
                  child: SingleChildScrollView(
                    key: const PageStorageKey<String>('home_scroll'),
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                if (_availableUpdate != null) ...[
                  GlassCard(
                    radius: 14,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        Icon(Icons.system_update_rounded, color: p.accent, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'नया अपडेट उपलब्ध है: ${_availableUpdate!.tagName} (वर्तमान: v$kCurrentAppBuild)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: () {
                            final url =
                                _availableUpdate!.setupDownloadUrl ?? _availableUpdate!.releaseUrl;
                            launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
                          },
                          icon: const Icon(Icons.download_rounded, size: 16),
                          label: const Text('डाउनलोड'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                // Top Global Search Bar (plain "नाम खोजें", no example names)
                GlassCard(
                  radius: 18,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _globalSearchCtrl,
                              onSubmitted: (v) => _openGlobalSearch(query: v),
                              decoration: InputDecoration(
                                isDense: true,
                                labelText: 'नाम खोजें',
                                prefixIcon: Icon(Icons.person_search_rounded, color: p.accent),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            height: 46,
                            child: Tooltip(
                              message: 'Ctrl+K',
                              child: FilledButton.icon(
                                onPressed: () => _openGlobalSearch(),
                                icon: const Icon(Icons.search_rounded, size: 19),
                                label: const Text(
                                  'खोजें',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_favVillages.isNotEmpty || _favOwners.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            ..._favVillages.take(5).map(
                                  (fv) => ActionChip(
                                    avatar: Icon(Icons.star_rounded, size: 15, color: p.accent),
                                    label: Text(fv.village.hindi, style: const TextStyle(fontSize: 12)),
                                    onPressed: () => _openGlobalSearch(
                                      query: '',
                                      district: fv.district,
                                      tehsil: fv.tehsil,
                                      village: fv.village,
                                    ),
                                  ),
                                ),
                            ..._favOwners.take(5).map(
                                  (fo) => ActionChip(
                                    avatar: Icon(Icons.person_pin_rounded, size: 15, color: p.accent),
                                    label: Text(
                                      '${fo.name} (${fo.village.hindi})',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    onPressed: () => _openGlobalSearch(
                                      query: fo.name,
                                      district: fo.district,
                                      tehsil: fo.tehsil,
                                      village: fo.village,
                                    ),
                                  ),
                                ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (pinnedEntries.isNotEmpty) ...[
                  _section(context, 'पिन की गई सेवाएँ', pinnedEntries),
                  const SizedBox(height: 14),
                ],
                if (!wideDesktop) ...[
                  _categoryTabGrid(context, categoryTabs, activeTab.id),
                  const SizedBox(height: 18),
                ],
                for (final sec in activeTab.sections) ...[
                  _section(context, sec.key, sec.value),
                  const SizedBox(height: 18),
                ],
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    'अनऑफिशियल ऐप • स्रोत: upbhulekh.gov.in, igrsup.gov.in, vaad.up.gov.in, upbhunaksha.gov.in, jansunwai.up.nic.in, data.gov.in',
                    style: TextStyle(fontSize: 12, color: p.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (!wideDesktop) return mainContent;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 244,
            margin: const EdgeInsets.fromLTRB(16, 14, 0, 16),
            child: GlassCard(
              radius: 20,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset(
                          'assets/brand_logo.png',
                          width: 38,
                          height: 38,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'UP Info Hub',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'Offline Pro • v$kCurrentAppBuild',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: p.accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Text(
                      'श्रेणियाँ (Ctrl+1..6)',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: p.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  for (var idx = 0; idx < categoryTabs.length; idx++) ...[
                    Builder(
                      builder: (_) {
                        final t = categoryTabs[idx];
                        final sel = t.id == activeTab.id;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => _selectTab(t.id),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                color: sel ? p.accent.withValues(alpha: 0.18) : Colors.transparent,
                                border: Border.all(
                                  color: sel ? p.accent.withValues(alpha: 0.6) : Colors.transparent,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    t.icon,
                                    size: 19,
                                    color: sel ? p.accent : p.textSecondary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      '${t.title} (${t.itemCount})',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                                        color: sel ? p.accent : p.textPrimary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  const Divider(height: 18),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    child: Text(
                      'त्वरित टूल्स',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: p.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    leading: Icon(Icons.search_rounded, size: 19, color: p.accent),
                    title: Text('ग्लोबल खोज', style: TextStyle(fontSize: 13, color: p.textPrimary)),
                    trailing: Text('Ctrl+K', style: TextStyle(fontSize: 10.5, color: p.textSecondary)),
                    onTap: () => _openGlobalSearch(),
                  ),
                  ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    leading: Icon(Icons.inventory_2_rounded, size: 19, color: p.accent),
                    title: Text(
                      _vaultCount > 0 ? 'वॉल्ट ($_vaultCount)' : 'सेव्ड वॉल्ट',
                      style: TextStyle(fontSize: 13, color: p.textPrimary),
                    ),
                    onTap: () => _open(context, const VaultScreen()),
                  ),
                  ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    leading: Icon(Icons.notifications_active_rounded, size: 19, color: p.accent),
                    title: Text(
                      _alertCount > 0 ? 'मॉनिटर ($_alertCount)' : 'मॉनिटर',
                      style: TextStyle(fontSize: 13, color: p.textPrimary),
                    ),
                    onTap: () => _open(context, const MonitorScreen()),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Text(
                      'Ctrl+R: रिफ्रेश • Esc: साफ़',
                      style: TextStyle(fontSize: 10.5, color: p.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(child: mainContent),
        ],
      );
            },
          ),
        ),
      ),
    );
  }

  Widget _categoryTabGrid(
    BuildContext context,
    List<_HomeCategoryTab> tabs,
    String activeId,
  ) {
    final p = ThemeScope.paletteOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 780
            ? 4
            : constraints.maxWidth >= 460
                ? 2
                : 1;
        const spacing = 10.0;
        final rows = <List<_HomeCategoryTab>>[];
        for (var i = 0; i < tabs.length; i += cols) {
          rows.add(tabs.sublist(i, (i + cols).clamp(0, tabs.length)));
        }
        return Column(
          children: rows.asMap().entries.map((entry) {
            final row = entry.value;
            return Padding(
              padding: EdgeInsets.only(bottom: entry.key < rows.length - 1 ? spacing : 0),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < cols; i++) ...[
                      if (i > 0) const SizedBox(width: spacing),
                      if (i < row.length)
                        Expanded(
                          child: Builder(
                            builder: (_) {
                              final tab = row[i];
                              final selected = tab.id == activeId;
                              return Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  border: selected
                                      ? Border.all(color: p.accent, width: 1.7)
                                      : Border.all(color: Colors.transparent, width: 1.7),
                                ),
                                child: GlassCard(
                                  radius: 16,
                                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                                  onTap: () => _selectTab(tab.id),
                                  child: Row(
                                    children: [
                                      Icon(
                                        tab.icon,
                                        color: selected ? p.accent : p.textSecondary,
                                        size: 21,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              '${tab.title} (${tab.itemCount})',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                color: selected ? p.accent : p.textPrimary,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 1),
                                            Text(
                                              tab.subtitle,
                                              style: TextStyle(
                                                fontSize: 11.2,
                                                color: p.textSecondary,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        )
                      else
                        const Expanded(child: SizedBox.shrink()),
                    ],
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _section(BuildContext context, String heading, List<_MenuEntry> items) {
    final p = ThemeScope.paletteOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            heading,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: p.accent,
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 780
                ? 3
                : constraints.maxWidth >= 480
                    ? 2
                    : 1;
            const spacing = 12.0;
            final rows = <List<_MenuEntry>>[];
            for (var i = 0; i < items.length; i += cols) {
              rows.add(items.sublist(i, (i + cols).clamp(0, items.length)));
            }
            return Column(
              children: rows.asMap().entries.map((entry) {
                final row = entry.value;
                return Padding(
                  padding: EdgeInsets.only(bottom: entry.key < rows.length - 1 ? spacing : 0),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < cols; i++) ...[
                          if (i > 0) const SizedBox(width: spacing),
                          if (i < row.length)
                            Expanded(
                              child: GestureDetector(
                                onSecondaryTap: () => _togglePinService(row[i].pinId),
                                child: GlassCard(
                                  onTap: row[i].onTap,
                                  padding: const EdgeInsets.all(15),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: 40,
                                            height: 40,
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(11),
                                              color: p.accent.withValues(alpha: 0.14),
                                            ),
                                            child: Icon(row[i].icon, color: p.accent, size: 21),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  row[i].title,
                                                  style: TextStyle(
                                                    fontSize: 14.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: p.textPrimary,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  row[i].subtitle,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: p.textSecondary,
                                                  ),
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          _PortalModeBadge(row[i].mode),
                                          const Spacer(),
                                          InkWell(
                                            borderRadius: BorderRadius.circular(16),
                                            onTap: () => _togglePinService(row[i].pinId),
                                            child: Padding(
                                              padding: const EdgeInsets.all(2),
                                              child: Tooltip(
                                                message: _pinnedServiceIds.contains(row[i].pinId)
                                                    ? 'पिन हटाएं'
                                                    : 'शीर्ष पर पिन करें',
                                                child: Icon(
                                                  _pinnedServiceIds.contains(row[i].pinId)
                                                      ? Icons.star_rounded
                                                      : Icons.star_border_rounded,
                                                  size: 18,
                                                  color: _pinnedServiceIds.contains(row[i].pinId)
                                                      ? p.accent
                                                      : p.textSecondary.withValues(alpha: 0.75),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          else
                            const Expanded(child: SizedBox.shrink()),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}
