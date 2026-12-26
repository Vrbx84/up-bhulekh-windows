/// Real IGRSUP Registry Screen — pinned JSESSIONID session, captcha image, local cache, fallback link.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/api/igrs_api.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/screens/portal_browser_screen.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';

const _registryLabels = [
  'क्र.',
  'वर्ष',
  'पंजी सं.',
  'पक्षकार का नाम',
  'पक्षकार का पता',
  'सम्पत्ति का विवरण',
  'खसरा/गाटा संख्या',
  'पंजीकरण तिथि',
  'लेखपत्र का विवरण',
];

class RegistryScreen extends StatefulWidget {
  final District? initialDistrict;
  const RegistryScreen({super.key, this.initialDistrict});

  @override
  State<RegistryScreen> createState() => _RegistryScreenState();
}

class _RegistryScreenState extends State<RegistryScreen> {
  final _addressCtrl = TextEditingController();
  final _captchaCtrl = TextEditingController();

  IgrsSession _session = IgrsApi.registrySession();
  District? _district;
  List<SroOffice> _sros = [];
  SroOffice? _sro;
  List<IgrsVillage> _villages = [];
  IgrsVillage? _village;
  int _year = DateTime.now().year;

  Uint8List? _captchaBytes;
  List<RegistryRow> _rows = [];
  bool _loading = false;
  String _loadingText = 'लोड हो रहा है...';
  String? _error;
  bool _fromCache = false;

  @override
  void initState() {
    super.initState();
    final d = widget.initialDistrict;
    if (d != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadSros(d);
      });
    }
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    _captchaCtrl.dispose();
    super.dispose();
  }

  String _cacheKey() =>
      '${_district?.code}|${_sro?.code}|${_village?.code}|$_year|${_addressCtrl.text.trim()}';

  Future<void> _loadSros(District d) async {
    setState(() {
      _district = d;
      _sro = null;
      _village = null;
      _sros = [];
      _villages = [];
      _captchaBytes = null;
      _loading = true;
      _loadingText = 'SRO कार्यालय लोड हो रहे हैं...';
      _error = null;
    });
    try {
      final list = await IgrsApi.sroList(d.code);
      if (mounted) setState(() => _sros = list);
    } catch (e) {
      if (mounted) setState(() => _error = 'SRO सूची नहीं मिली: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadVillages(SroOffice s) async {
    final d = _district;
    if (d == null) return;
    setState(() {
      _sro = s;
      _village = null;
      _villages = [];
      _captchaBytes = null;
      _loading = true;
      _loadingText = 'ग्राम सूची लोड हो रही है...';
      _error = null;
    });
    try {
      final list = await IgrsApi.villageList(d.code, s.code);
      if (mounted) setState(() => _villages = list);
    } catch (e) {
      if (mounted) setState(() => _error = 'ग्राम सूची नहीं मिली: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadCaptcha() async {
    final d = _district;
    final s = _sro;
    if (d == null || s == null) return;
    setState(() {
      _loading = true;
      _loadingText = 'पोर्टल कैप्चा लोड हो रहा है...';
      _error = null;
      _captchaBytes = null;
      _captchaCtrl.clear();
    });
    try {
      _session = IgrsApi.registrySession();
      final bytes = await _session.startRegistry(
        districtCode: d.code,
        sroCode: s.code,
        address: _addressCtrl.text.trim(),
      );
      if (mounted) setState(() => _captchaBytes = bytes);
    } catch (e) {
      if (mounted) setState(() => _error = 'कैप्चा लोड नहीं हुआ: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _search() async {
    final d = _district;
    final s = _sro;
    final v = _village;
    final cap = _captchaCtrl.text.trim();
    if (d == null || s == null || v == null || cap.isEmpty) {
      setState(() => _error = 'जिला, SRO, ग्राम और कैप्चा ज़रूरी हैं।');
      return;
    }
    setState(() {
      _loading = true;
      _loadingText = 'रजिस्ट्री इंडेक्स खोजा जा रहा है...';
      _error = null;
      _rows = [];
      _fromCache = false;
    });
    try {
      final list = await _session.searchRegistry(
        districtCode: d.code,
        sroCode: s.code,
        villageCode: v.code,
        address: _addressCtrl.text.trim(),
        year: '$_year',
        captcha: cap,
        onAttempt: (n) {
          if (mounted) {
            setState(() => _loadingText = 'IGRSUP पोर्टल नोड प्रयास #$n...');
          }
        },
      );
      if (mounted) setState(() => _rows = list);
      if (list.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'reg_${_cacheKey()}',
          jsonEncode(list.map((r) => r.toJson()).toList()),
        );
      }
    } catch (e) {
      // Fall back to cache if available
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString('reg_${_cacheKey()}');
      if (cached != null) {
        final arr = jsonDecode(cached) as List<dynamic>;
        if (mounted) {
          setState(() {
            _rows = arr
                .map((x) => RegistryRow.fromJson(Map<String, dynamic>.from(x as Map)))
                .toList();
            _fromCache = true;
            _error = '$e (पुराना सेव्ड कैश दिखाया गया है)';
          });
        }
      } else {
        if (mounted) setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final years = List.generate(15, (i) => DateTime.now().year - i);
    return Scaffold(
      appBar: const GlassAppBar(title: 'जमीन की रजिस्ट्री (IGRSUP)'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectField(
                        label: 'जिला',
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
                          if (picked != null) await _loadSros(picked);
                        },
                      ),
                      const SizedBox(height: 12),
                      SelectField(
                        label: 'SRO कार्यालय',
                        valueText: _sro?.name ?? 'SRO चुनें',
                        enabled: _sros.isNotEmpty,
                        onTap: () async {
                          final picked = await showSearchablePicker<SroOffice>(
                            context: context,
                            title: 'SRO चुनें',
                            items: _sros,
                            labelOf: (s) => s.name,
                          );
                          if (picked != null) await _loadVillages(picked);
                        },
                      ),
                      const SizedBox(height: 12),
                      SelectField(
                        label: 'ग्राम',
                        valueText: _village?.name ?? 'ग्राम चुनें',
                        enabled: _villages.isNotEmpty,
                        onTap: () async {
                          final picked = await showSearchablePicker<IgrsVillage>(
                            context: context,
                            title: 'ग्राम चुनें',
                            items: _villages,
                            labelOf: (v) => '${v.name} (${v.code})',
                          );
                          if (picked != null) {
                            setState(() => _village = picked);
                            await _loadCaptcha();
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              value: _year,
                              items: years
                                  .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                                  .toList(),
                              onChanged: (v) => setState(() => _year = v ?? _year),
                              decoration: const InputDecoration(labelText: 'वर्ष'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _addressCtrl,
                              decoration: const InputDecoration(
                                labelText: 'पता / गाटा (वैकल्पिक)',
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_village != null) ...[
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            if (_captchaBytes != null)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  color: Colors.white,
                                  child: Image.memory(_captchaBytes!, width: 170, height: 56),
                                ),
                              )
                            else
                              Text(
                                'कैप्चा लोड करने के लिए बटन दबाएं',
                                style: TextStyle(color: p.textSecondary, fontSize: 13),
                              ),
                            const SizedBox(width: 12),
                            OutlinedButton.icon(
                              onPressed: _loading ? null : _loadCaptcha,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('नया कैप्चा'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _captchaCtrl,
                          onSubmitted: (_) => _search(),
                          decoration: const InputDecoration(
                            labelText: 'पोर्टल कैप्चा डालें',
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 44,
                              child: FilledButton.icon(
                                onPressed: _loading ? null : _search,
                                icon: const Icon(Icons.search_rounded),
                                label: const Text('रजिस्ट्री खोजें'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const PortalBrowserScreen(
                                  title: 'IGRSUP रजिस्ट्री पोर्टल',
                                  url: 'https://igrsup.gov.in/igrsup/fehristNEWOderedGaonList',
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.open_in_new_rounded),
                            label: const Text('वेबसाइट'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (_loading) LoadingBanner(text: _loadingText),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  ErrorBanner(message: _error!),
                ],
                if (_rows.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    'रजिस्ट्री रिकॉर्ड (${_rows.length})${_fromCache ? " • Cached" : ""}',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.accent),
                  ),
                  const SizedBox(height: 8),
                  ..._rows.map(
                    (row) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GlassCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: List.generate(row.cells.length, (i) {
                            final label = i < _registryLabels.length ? _registryLabels[i] : 'कॉलम ${i + 1}';
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: SelectableText(
                                '$label: ${row.cells[i]}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: i == 2 || i == 3 ? p.textPrimary : p.textSecondary,
                                  fontWeight: i == 2 || i == 3 ? FontWeight.w700 : FontWeight.w400,
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
