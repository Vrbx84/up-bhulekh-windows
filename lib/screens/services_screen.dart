/// eDistrict status guide & Native/Hybrid Revenue Officer contact screens (port of Services.kt).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/api/officer_directory_api.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/screens/portal_browser_screen.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/edistrict_status_helper.dart';
import 'package:up_bhulekh_windows/utils/hindi_matcher.dart';
import 'package:url_launcher/url_launcher.dart';

class EdistrictStatusScreen extends StatefulWidget {
  const EdistrictStatusScreen({super.key});

  @override
  State<EdistrictStatusScreen> createState() => _EdistrictStatusScreenState();
}

class _EdistrictStatusScreenState extends State<EdistrictStatusScreen> {
  final _srnCtrl = TextEditingController();
  final _statusHintCtrl = TextEditingController();
  List<String> _recentSrns = const [];
  String _mappedHint = '';

  @override
  void initState() {
    super.initState();
    _loadRecent();
  }

  Future<void> _loadRecent() async {
    final list = await EdistrictStatusHelper.recentSrns();
    if (mounted) setState(() => _recentSrns = list);
  }

  @override
  void dispose() {
    _srnCtrl.dispose();
    _statusHintCtrl.dispose();
    super.dispose();
  }

  void _openUrl(String title, String url) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PortalBrowserScreen(title: title, url: url),
      ),
    );
  }

  Future<void> _checkStatus() async {
    final srn = EdistrictStatusHelper.normalizeSrn(_srnCtrl.text);
    if (srn.isEmpty) return;
    await EdistrictStatusHelper.recordViewedSrn(srn);
    await _loadRecent();
    final encoded = Uri.encodeQueryComponent(srn);
    if (!mounted) return;
    _openUrl(
      'आवेदन स्थिति (eDistrict)',
      '${EdistrictStatusHelper.statusPageUrl}?application_no=$encoded',
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return Scaffold(
      appBar: const GlassAppBar(title: 'आय/जाति/निवास (Status)'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GlassCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'अपना आवेदन संख्या / SRN डालें। ब्राउज़र में आधिकारिक पोर्टल पर केवल कैप्चा भरना बाकी रहेगा।',
                        style: TextStyle(fontSize: 15, color: p.textPrimary),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _srnCtrl,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _checkStatus(),
                        decoration: const InputDecoration(
                          labelText: 'आवेदन संख्या / SRN',
                          hintText: 'जैसे 241730010012345',
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: FilledButton.icon(
                          onPressed: _srnCtrl.text.trim().isEmpty ? null : _checkStatus,
                          icon: const Icon(Icons.open_in_new_rounded),
                          label: const Text('स्थिति देखें (ऐप के अंदर)'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 42,
                        child: OutlinedButton(
                          onPressed: () => _openUrl(
                            'ई-डिस्ट्रिक्ट पोर्टल',
                            EdistrictStatusHelper.portalUrl,
                          ),
                          child: const Text('ई-डिस्ट्रिक्ट पोर्टल खोलें'),
                        ),
                      ),
                      if (_recentSrns.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(
                          'हाल ही में देखे गए SRN (ऑफ़लाइन)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: p.accent,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: _recentSrns
                              .map(
                                (s) => ActionChip(
                                  avatar: const Icon(Icons.history_rounded, size: 15),
                                  label: Text(s),
                                  onPressed: () => setState(() => _srnCtrl.text = s),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'समय-सीमा (SLA) व हेल्पलाइन',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: p.accent,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        EdistrictStatusHelper.slaNoteHi,
                        style: TextStyle(fontSize: 13.5, color: p.textPrimary),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () {
                              Clipboard.setData(
                                const ClipboardData(
                                  text: EdistrictStatusHelper.helplineDisplay,
                                ),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('हेल्पलाइन नंबर कॉपी हुआ।'),
                                ),
                              );
                            },
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            label: const Text(
                              'हेल्पलाइन: ${EdistrictStatusHelper.helplineDisplay}',
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final ok = await launchUrl(
                                Uri.parse('tel:${EdistrictStatusHelper.helplineNumber}'),
                              );
                              if (!ok && context.mounted) {
                                await Clipboard.setData(
                                  const ClipboardData(
                                    text: EdistrictStatusHelper.helplineDisplay,
                                  ),
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'इस PC पर कॉल ऐप नहीं मिला — हेल्पलाइन नंबर कॉपी कर दिया गया है।',
                                    ),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.call_rounded, size: 16),
                            label: const Text('कॉल करें'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'स्टेटस शब्द का हिंदी अर्थ (Status Guide)',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: p.accent,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _statusHintCtrl,
                        onChanged: (v) => setState(
                          () => _mappedHint = EdistrictStatusHelper.mapStatusToHindi(v),
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'पोर्टल स्टेटस पेस्ट करें (जैसे: Forwarded to Tehsildar)',
                        ),
                      ),
                      if (_statusHintCtrl.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'अर्थ: $_mappedHint',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: p.accent,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      ...EdistrictStatusHelper.standardStages.map(
                        (st) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.check_circle_outline_rounded,
                                  size: 16, color: p.accent),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${st.hindiLabel} (${st.englishKey}) — ${st.descriptionHi}',
                                  style: TextStyle(
                                    fontSize: 12.8,
                                    color: p.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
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

class OfficerContactsScreen extends StatefulWidget {
  const OfficerContactsScreen({super.key});

  @override
  State<OfficerContactsScreen> createState() => _OfficerContactsScreenState();
}

class _OfficerContactsScreenState extends State<OfficerContactsScreen> {
  final _filterCtrl = TextEditingController();
  final _filterFocus = FocusNode();

  District? _district;
  OfficerDirectoryResult? _directory;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _filterCtrl.dispose();
    _filterFocus.dispose();
    super.dispose();
  }

  void _openUrl(String title, String url) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PortalBrowserScreen(title: title, url: url),
      ),
    );
  }

  Future<void> _loadDistrict(District d, {bool forceRefresh = false}) async {
    setState(() {
      _district = d;
      _loading = true;
      _error = null;
    });
    final slug = OfficerDirectoryApi.districtSlug(d);
    if (!forceRefresh) {
      final cached = await OfficerDirectoryApi.loadCache(slug);
      if (cached != null && mounted) {
        setState(() => _directory = cached);
      }
    }
    try {
      final res = await OfficerDirectoryApi.fetchDirectory(
        d,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _directory = res;
        if (res.officers.isEmpty) {
          _error = 'इस जिले की संपर्क तालिका ऑटो-पार्स नहीं हो सकी। नीचे "वेबसाइट खोलें" दबाएं।';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'संपर्क सूची लोड नहीं हुई: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final q = _filterCtrl.text.trim();
    final officers = (_directory?.officers ?? const <OfficerContact>[]).where((o) {
      if (q.isEmpty) return true;
      return HindiMatcher.matches(q, o.name, secondary: o.designation) ||
          o.address.toLowerCase().contains(q.toLowerCase()) ||
          o.email.toLowerCase().contains(q.toLowerCase()) ||
          o.phones.any((ph) => ph.contains(q));
    }).toList();

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
            _filterFocus.requestFocus(),
      },
      child: Focus(
        autofocus: false,
        child: Scaffold(
          appBar: GlassAppBar(
            title: 'राजस्व अधिकारी संपर्क सूची',
            actions: [
              if (_district != null)
                IconButton(
                  icon: Icon(Icons.refresh_rounded, color: p.bannerContent, size: 20),
                  tooltip: 'लाइव रिफ्रेश',
                  onPressed: _loading
                      ? null
                      : () => _loadDistrict(_district!, forceRefresh: true),
                ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  GlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'जिला चुनें — आधिकारिक NIC (`*.nic.in`) संपर्क सूची सीधे ऐप में लोड होगी (वेबसाइट फॉलबैक सहित)।',
                          style: TextStyle(fontSize: 14, color: p.textPrimary),
                        ),
                        const SizedBox(height: 12),
                        SelectField(
                          label: 'जिला (District)',
                          valueText: _district == null
                              ? 'जिला चुनें'
                              : '${_district!.hindi} (${_district!.english})',
                          onTap: () async {
                            final picked = await showSearchablePicker<District>(
                              context: context,
                              title: 'जिला चुनें',
                              items: BhulekhApi.districts,
                              labelOf: (d) => '${d.hindi} (${d.english})',
                            );
                            if (picked != null) await _loadDistrict(picked);
                          },
                        ),
                        if (_district != null) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              FilledButton.icon(
                                onPressed: _loading
                                    ? null
                                    : () => _loadDistrict(_district!, forceRefresh: true),
                                icon: const Icon(Icons.refresh_rounded, size: 17),
                                label: const Text('लाइव रिफ्रेश'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => _openUrl(
                                  'अधिकारी संपर्क - ${_district!.hindi}',
                                  _directory?.sourceUrl ??
                                      'https://${OfficerDirectoryApi.districtSlug(_district!)}.nic.in/contact-directory/',
                                ),
                                icon: const Icon(Icons.open_in_new_rounded, size: 17),
                                label: const Text('वेबसाइट (In-App)'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_loading) ...[
                    const SizedBox(height: 12),
                    const LoadingBanner(text: 'NIC संपर्क निर्देशिका लोड हो रही है...'),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    ErrorBanner(
                      message: _error!,
                      onRetry: _district == null
                          ? null
                          : () => _loadDistrict(_district!, forceRefresh: true),
                    ),
                  ],
                  if (_directory != null && _directory!.officers.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    if (_directory!.fromCache && _directory!.fetchedAtMs > 0) ...[
                      OfflineDataBadge(
                        savedAtMs: _directory!.fetchedAtMs,
                        onRefresh: _district == null || _loading
                            ? null
                            : () => _loadDistrict(_district!, forceRefresh: true),
                      ),
                      const SizedBox(height: 8),
                    ],
                    TextField(
                      controller: _filterCtrl,
                      focusNode: _filterFocus,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: 'नाम, पदनाम, फोन या ईमेल खोजें (Ctrl+F)',
                        prefixIcon: Icon(Icons.search_rounded, color: p.accent),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'कुल ${officers.length} अधिकारी • स्रोत: ${_directory!.sourceUrl}',
                      style: TextStyle(fontSize: 12, color: p.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    ...officers.map(
                      (o) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: GlassCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                o.name,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: p.accent,
                                ),
                              ),
                              if (o.designation.isNotEmpty)
                                Text(
                                  o.designation,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: p.textPrimary,
                                  ),
                                ),
                              if (o.address.isNotEmpty)
                                Text(
                                  o.address,
                                  style: TextStyle(fontSize: 12.2, color: p.textSecondary),
                                ),
                              if (o.phones.isNotEmpty || o.email.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    ...o.phones.map(
                                      (ph) => ActionChip(
                                        avatar: const Icon(Icons.copy_rounded, size: 14),
                                        label: Text(ph, style: const TextStyle(fontSize: 12)),
                                        onPressed: () {
                                          Clipboard.setData(ClipboardData(text: ph));
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('$ph कॉपी हुआ।')),
                                          );
                                        },
                                      ),
                                    ),
                                    if (o.email.isNotEmpty)
                                      ActionChip(
                                        avatar: const Icon(Icons.email_outlined, size: 14),
                                        label: Text(o.email, style: const TextStyle(fontSize: 12)),
                                        onPressed: () {
                                          Clipboard.setData(ClipboardData(text: o.email));
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('${o.email} कॉपी हुआ।')),
                                          );
                                        },
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    'राज्य स्तर की सहायता',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: p.accent,
                    ),
                  ),
                  const SizedBox(height: 10),
                  GlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'भूलेख कंप्यूटर सेल, राजस्व परिषद, लखनऊ',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        SelectableText(
                          'फोन: 0522-2217144',
                          style: TextStyle(color: p.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  GlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'वाद (RCCMS) सहायता',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        SelectableText(
                          'ईमेल: rccms-up@gov.in',
                          style: TextStyle(color: p.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
