/// Categorized Liquid Glass Home Dashboard matching Vrbx84/up-bhulekh Android.
import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/vaad_api.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/screens/circle_rate_screen.dart';
import 'package:up_bhulekh_windows/screens/global_search_popup.dart';
import 'package:up_bhulekh_windows/screens/jansunwai_screen.dart';
import 'package:up_bhulekh_windows/screens/khatauni_screen.dart';
import 'package:up_bhulekh_windows/screens/monitor_screen.dart';
import 'package:up_bhulekh_windows/screens/naksha_screen.dart';
import 'package:up_bhulekh_windows/screens/portal_browser_screen.dart';
import 'package:up_bhulekh_windows/screens/registry_screen.dart';
import 'package:up_bhulekh_windows/screens/saved_pdfs_screen.dart';
import 'package:up_bhulekh_windows/screens/services_screen.dart';
import 'package:up_bhulekh_windows/screens/settings_screen.dart';
import 'package:up_bhulekh_windows/screens/tools_screen.dart';
import 'package:up_bhulekh_windows/screens/vaad_screen.dart';
import 'package:up_bhulekh_windows/screens/varasat_screen.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/app_store.dart';
import 'package:url_launcher/url_launcher.dart';

class _MenuEntry {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _MenuEntry(this.title, this.subtitle, this.icon, this.onTap);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _globalSearchCtrl = TextEditingController();
  List<FavoriteVillage> _favVillages = [];
  List<FavoriteOwner> _favOwners = [];
  UpdateInfo? _availableUpdate;
  int _alertCount = 0;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
    _checkUpdatesQuietly();
  }

  Future<void> _loadDashboardData() async {
    final fv = await AppStore.loadFavoriteVillages();
    final fo = await AppStore.loadFavoriteOwners();
    final mk = await AppStore.loadMonitored();
    if (!mounted) return;
    setState(() {
      _favVillages = fv;
      _favOwners = fo;
      _alertCount = mk.where((m) => m.lastChanges.isNotEmpty).length;
    });
  }

  Future<void> _checkUpdatesQuietly() async {
    final info = await AppStore.checkForAppUpdate();
    if (mounted && info != null && info.isNewer) {
      setState(() => _availableUpdate = info);
    }
  }

  @override
  void dispose() {
    _globalSearchCtrl.dispose();
    super.dispose();
  }

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page)).then((_) => _loadDashboardData());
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

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return Scaffold(
      appBar: GlassAppBar(
        title: 'UP भूलेख (Windows) • Unofficial',
        showBack: false,
        actions: [
          IconButton(
            icon: Icon(Icons.search_rounded, color: p.bannerContent, size: 21),
            tooltip: 'ग्लोबल खोज (जिला → तहसील → ग्राम → नाम)',
            onPressed: () => _openGlobalSearch(),
          ),
          IconButton(
            icon: Icon(Icons.settings_rounded, color: p.bannerContent, size: 20),
            tooltip: 'सेटिंग / थीम',
            onPressed: () => _open(context, const SettingsScreen()),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1020),
          child: SingleChildScrollView(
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
                            'नया Windows अपडेट उपलब्ध है: ${_availableUpdate!.tagName} (वर्तमान: v$kCurrentAppBuild)',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textPrimary),
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: () {
                            final url = _availableUpdate!.setupDownloadUrl ?? _availableUpdate!.releaseUrl;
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
                // Top Global Name Search Bar (opens Pop-up with District->Tehsil->Village->Name + PDF)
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
                                prefixIcon: Icon(Icons.person_search_rounded, color: p.accent),
                                hintText:
                                    'नाम खोजें (Hindi / English, जैसे Asgar Ali / असगर अली) या गाटा / खाता...  [Ctrl+K]',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            height: 46,
                            child: FilledButton.icon(
                              onPressed: () => _openGlobalSearch(),
                              icon: const Icon(Icons.search_rounded, size: 19),
                              label: const Text(
                                'पॉप-अप में खोजें',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'जिला → तहसील → ग्राम • पूरा ROR विवरण • नक्शा • वाद • रजिस्ट्री • मॉनिटर • Excel/CSV • PDF सीधे पॉप-अप में (शॉर्टकट: Ctrl+K)',
                        style: TextStyle(fontSize: 11.8, color: p.textSecondary),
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
                                    label: Text('${fo.name} (${fo.village.hindi})',
                                        style: const TextStyle(fontSize: 12)),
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
                GlassCard(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: p.accent.withOpacity(0.14),
                          border: Border.all(color: p.accent.withOpacity(0.35)),
                        ),
                        child: Icon(Icons.landscape_rounded, color: p.accent, size: 28),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'उत्तर प्रदेश जमीन रिकॉर्ड (लाइव सरकारी पोर्टल)',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'खतौनी • भू-नक्शा • वाद (RCCMS) • रजिस्ट्री • सर्कल रेट • क्षेत्रफल कैलकुलेटर',
                              style: TextStyle(fontSize: 13, color: p.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _section(context, 'भूलेख (Khatauni)', [
                  _MenuEntry(
                    'खतौनी देखें',
                    'गाटा / खाता / नाम या पूरा ग्राम',
                    Icons.receipt_long_rounded,
                    () => _open(context, const KhatauniScreen()),
                  ),
                  _MenuEntry(
                    'पिछली देखी गई खतौनी',
                    'आखिरी खोला गया जिला/ग्राम तुरंत खोलें',
                    Icons.history_rounded,
                    () => _open(context, const KhatauniScreen(openRecent: true)),
                  ),
                  _MenuEntry(
                    'भू-नक्शा (गाटा नक्शा)',
                    'लाइव प्लॉट नक्शा इमेज व विवरण',
                    Icons.map_rounded,
                    () => _open(context, const NakshaScreen()),
                  ),
                  _MenuEntry(
                    _alertCount > 0
                        ? 'पिन व खतौनी मॉनिटर ($_alertCount अलर्ट!)'
                        : 'पिन व खतौनी मॉनिटर (Alerts)',
                    'पिन ग्राम/खातेदार व बदलाव जांच',
                    Icons.notifications_active_rounded,
                    () => _open(context, const MonitorScreen()),
                  ),
                ]),
                const SizedBox(height: 18),
                _section(context, 'वाद देखें (RCCMS Revenue Court)', [
                  _MenuEntry(
                    'वाद संख्या द्वारा',
                    'कंप्यूटरीकृत वाद संख्या से खोजें',
                    Icons.gavel_rounded,
                    () => _open(context, const VaadScreen(initialMode: VaadApi.modeCase)),
                  ),
                  _MenuEntry(
                    'गाटा द्वारा वाद',
                    'जिला → तहसील → परगना → ग्राम → गाटा',
                    Icons.grid_view_rounded,
                    () => _open(context, const VaadScreen(initialMode: VaadApi.modeGata)),
                  ),
                  _MenuEntry(
                    'नाम द्वारा (वादी/प्रतिवादी)',
                    'मण्डल/जनपद/तहसील न्यायालय में खोजें',
                    Icons.person_search_rounded,
                    () => _open(context, const VaadScreen(initialMode: VaadApi.modeParty)),
                  ),
                  _MenuEntry(
                    'वरासत स्थिति (Native)',
                    'RCCMS उत्तराधिकार आवेदन व वारिस/गाटा विवरण',
                    Icons.family_restroom_rounded,
                    () => _open(context, const VarasatScreen()),
                  ),
                ]),
                const SizedBox(height: 18),
                _section(context, 'रजिस्ट्री, सर्कल रेट व अन्य सेवाएं', [
                  _MenuEntry(
                    'वरासत स्थिति',
                    'आवेदन संख्या से स्थिति व वारिस विवरण (बिना कैप्चा)',
                    Icons.family_restroom_rounded,
                    () => _open(context, const VarasatScreen()),
                  ),
                  _MenuEntry(
                    'जमीन की रजिस्ट्री',
                    'IGRSUP इंडेक्स खोज (कैप्चा सहित)',
                    Icons.description_rounded,
                    () => _open(context, const RegistryScreen()),
                  ),
                  _MenuEntry(
                    'मूल्यांकन सूची (सर्कल रेट)',
                    'IGRSUP सर्कल रेट PDF डाउनलोड करें',
                    Icons.picture_as_pdf_rounded,
                    () => _open(context, const CircleRateScreen()),
                  ),
                  _MenuEntry(
                    'सेव्ड PDF व नक्शे',
                    'Downloads से खतौनी/सर्कल रेट PDF खोलें',
                    Icons.folder_special_rounded,
                    () => _open(context, const SavedPdfsScreen()),
                  ),
                  _MenuEntry(
                    'जनसुनवाई स्थिति (Native)',
                    'IGRS शिकायत संख्या + मोबाइल + कैप्चा से ट्रैक करें',
                    Icons.record_voice_over_rounded,
                    () => _open(context, const JansunwaiScreen()),
                  ),
                  _MenuEntry(
                    'सरकारी पोर्टल हब (In-App)',
                    'PM-Kisan, राशन, बिजली, जनसुनवाई, वोटर आदि',
                    Icons.public_rounded,
                    () => _open(context, const PortalHubScreen()),
                  ),
                  _MenuEntry(
                    'आय/जाति/निवास Status',
                    'eDistrict आवेदन स्थिति (SRN से)',
                    Icons.verified_user_rounded,
                    () => _open(context, const EdistrictStatusScreen()),
                  ),
                  _MenuEntry(
                    'राजस्व अधिकारी संपर्क',
                    'जिले की NIC डायरेक्टरी व हेल्पलाइन',
                    Icons.contact_phone_rounded,
                    () => _open(context, const OfficerContactsScreen()),
                  ),
                  _MenuEntry(
                    'क्षेत्रफल कैलकुलेटर',
                    'हेक्टेयर ↔ वर्ग मी. / एकड़ / बीघा / बिस्वा',
                    Icons.calculate_rounded,
                    () => _open(context, const ToolsScreen()),
                  ),
                  _MenuEntry(
                    'सेटिंग / 8 थीम्स',
                    'Liquid Glass थीम व कैश मैनेजमेंट',
                    Icons.palette_rounded,
                    () => _open(context, const SettingsScreen()),
                  ),
                ]),
                const SizedBox(height: 22),
                Center(
                  child: Text(
                    'अनऑफिशियल ऐप • स्रोत: upbhulekh.gov.in, igrsup.gov.in, vaad.up.gov.in, upbhunaksha.gov.in',
                    style: TextStyle(fontSize: 12, color: p.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
              fontSize: 15,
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
            final cardWidth = (constraints.maxWidth - spacing * (cols - 1)) / cols;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: items.map((e) {
                return SizedBox(
                  width: cardWidth,
                  child: GlassCard(
                    onTap: e.onTap,
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: p.accent.withOpacity(0.14),
                          ),
                          child: Icon(e.icon, color: p.accent, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.title,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: p.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                e.subtitle,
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
