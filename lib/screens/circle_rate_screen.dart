/// Real IGRSUP Circle Rate Screen — captcha session, local cache, PDF download to Downloads.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/api/igrs_api.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';
import 'package:up_bhulekh_windows/utils/windows_files.dart';

class CircleRateScreen extends StatefulWidget {
  const CircleRateScreen({super.key});

  @override
  State<CircleRateScreen> createState() => _CircleRateScreenState();
}

class _CircleRateScreenState extends State<CircleRateScreen> {
  final _captchaCtrl = TextEditingController();
  IgrsSession _session = IgrsApi.circleRateSession();

  District? _district;
  List<SroOffice> _sros = [];
  SroOffice? _sro;
  Uint8List? _captchaBytes;
  List<RateDoc> _docs = [];

  bool _loading = false;
  String _loadingText = 'लोड हो रहा है...';
  String? _error;
  String? _status;
  int? _cachedAtMs;

  @override
  void dispose() {
    _captchaCtrl.dispose();
    super.dispose();
  }

  String _cacheKey() => 'rate_${_district?.code}|${_sro?.code}';

  Future<void> _loadSros(District d) async {
    setState(() {
      _district = d;
      _sro = null;
      _sros = [];
      _docs = [];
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

  Future<void> _onSelectSro(SroOffice s) async {
    setState(() {
      _sro = s;
      _docs = [];
      _error = null;
      _cachedAtMs = null;
    });
    // Show cached docs immediately if present (OfflineCache first, legacy SharedPreferences fallback)
    try {
      final cached = await OfflineCache.instance.get('circle_rate:${_cacheKey()}');
      String? raw = cached?.payload;
      int? savedAt = cached?.savedAtMs;
      if (raw == null) {
        final prefs = await SharedPreferences.getInstance();
        raw = prefs.getString(_cacheKey());
      }
      if (raw != null) {
        final arr = jsonDecode(raw) as List<dynamic>;
        if (mounted) {
          setState(() {
            _docs = arr
                .map((x) => RateDoc.fromJson(Map<String, dynamic>.from(x as Map)))
                .toList();
            _cachedAtMs = savedAt ?? 0;
          });
        }
      }
    } catch (_) {}
    await _loadCaptcha();
  }

  Future<void> _loadCaptcha() async {
    final d = _district;
    if (d == null) return;
    setState(() {
      _loading = true;
      _loadingText = 'पोर्टल कैप्चा लोड हो रहा है...';
      _error = null;
      _captchaBytes = null;
      _captchaCtrl.clear();
    });
    try {
      _session = IgrsApi.circleRateSession();
      final bytes = await _session.startCircleRate(d.code);
      if (mounted) setState(() => _captchaBytes = bytes);
    } catch (e) {
      if (mounted) setState(() => _error = 'कैप्चा लोड नहीं हुआ: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _fetchDocs() async {
    final d = _district;
    final s = _sro;
    final cap = _captchaCtrl.text.trim();
    if (d == null || s == null || cap.isEmpty) {
      setState(() => _error = 'जिला, SRO और कैप्चा ज़रूरी हैं।');
      return;
    }
    setState(() {
      _loading = true;
      _loadingText = 'सर्कल रेट सूची लोड हो रही है...';
      _error = null;
    });
    try {
      final docs = await _session.circleRateDocs(
        districtCode: d.code,
        sroCode: s.code,
        captcha: cap,
        onAttempt: (n) {
          if (mounted) {
            setState(() => _loadingText = 'IGRSUP पोर्टल नोड प्रयास #$n...');
          }
        },
      );
      if (mounted) {
        setState(() {
          _docs = docs;
          _cachedAtMs = null;
        });
      }
      if (docs.isNotEmpty) {
        final encoded = jsonEncode(docs.map((x) => x.toJson()).toList());
        await OfflineCache.instance.put(
          'circle_rate',
          'circle_rate:${_cacheKey()}',
          encoded,
          label: '${d.hindi} / ${s.name}',
        );
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_cacheKey(), encoded);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _downloadPdf(RateDoc doc) async {
    setState(() {
      _loading = true;
      _loadingText = 'PDF डाउनलोड हो रही है...';
      _status = null;
      _error = null;
    });
    try {
      final res = await IgrsApi.downloadRateDoc(doc);
      final dir = await getSafeDownloadsDir();
      final file = File(p.join(dir.path, res.value));
      await file.writeAsBytes(res.key);
      if (mounted) setState(() => _status = 'PDF सेव हुआ: ${file.path}');
      await openLocalFile(file.path);
    } catch (e) {
      if (mounted) setState(() => _error = 'PDF डाउनलोड विफल: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return Scaffold(
      appBar: const GlassAppBar(title: 'मूल्यांकन सूची (सर्कल रेट)'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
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
                          if (picked != null) await _onSelectSro(picked);
                        },
                      ),
                      if (_sro != null) ...[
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
                          onSubmitted: (_) => _fetchDocs(),
                          decoration: const InputDecoration(labelText: 'पोर्टल कैप्चा डालें'),
                        ),
                      ],
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: FilledButton.icon(
                          onPressed: _loading ? null : _fetchDocs,
                          icon: const Icon(Icons.search_rounded),
                          label: const Text('मूल्यांकन सूची देखें'),
                        ),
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
                if (_status != null) ...[
                  const SizedBox(height: 8),
                  GlassCard(
                    child: SelectableText(
                      _status!,
                      style: TextStyle(color: p.accent, fontSize: 13),
                    ),
                  ),
                ],
                if (_docs.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  if (_cachedAtMs != null && _cachedAtMs! > 0) ...[
                    OfflineDataBadge(
                      savedAtMs: _cachedAtMs!,
                      onRefresh: _loading ? null : _loadCaptcha,
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    'उपलब्ध सर्कल रेट PDF (${_docs.length})',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.accent),
                  ),
                  const SizedBox(height: 8),
                  ..._docs.map(
                    (doc) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: GlassCard(
                        onTap: () => _downloadPdf(doc),
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Icon(Icons.picture_as_pdf_rounded, color: p.accent),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                doc.label,
                                style: TextStyle(color: p.textPrimary, fontSize: 14),
                              ),
                            ),
                            const Icon(Icons.download_rounded),
                          ],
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
