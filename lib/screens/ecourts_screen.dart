/// Hybrid eCourts District Court CNR Status Screen.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/ecourts_api.dart';
import 'package:up_bhulekh_windows/screens/portal_browser_screen.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';
import 'package:up_bhulekh_windows/utils/records_vault.dart';

class EcourtsScreen extends StatefulWidget {
  const EcourtsScreen({super.key});

  @override
  State<EcourtsScreen> createState() => _EcourtsScreenState();
}

class _EcourtsScreenState extends State<EcourtsScreen> {
  final EcourtsSession _session = EcourtsSession();
  final _cnrCtrl = TextEditingController();
  final _capCtrl = TextEditingController();

  Uint8List? _captchaBytes;
  EcourtsCaseResult? _result;
  bool _loading = false;
  String _loadingText = 'eCourts कैप्चा लोड हो रहा है...';
  String? _error;
  List<({String key, String label, int savedAtMs, int sizeBytes})> _recent = const [];

  @override
  void initState() {
    super.initState();
    _loadRecent();
    _loadCaptcha(freshSession: true);
  }

  @override
  void dispose() {
    _cnrCtrl.dispose();
    _capCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadRecent() async {
    final items = await OfflineCache.instance.recentHeaders('ecourts', limit: 8);
    if (mounted) setState(() => _recent = items);
  }

  Future<void> _loadCaptcha({required bool freshSession}) async {
    setState(() {
      _loading = true;
      _loadingText = 'eCourts कैप्चा लोड हो रहा है...';
      _error = null;
      _capCtrl.clear();
    });
    try {
      final bytes = freshSession
          ? await _session.startAndLoadCaptcha()
          : await _session.refreshCaptcha();
      if (mounted) setState(() => _captchaBytes = bytes);
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'कैप्चा लोड नहीं हुआ: $e');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _search() async {
    final norm = EcourtsApi.normalizeCnr(_cnrCtrl.text);
    _cnrCtrl.value = TextEditingValue(
      text: norm,
      selection: TextSelection.collapsed(offset: norm.length),
    );
    setState(() {
      _loading = true;
      _loadingText = 'केस स्थिति लोड हो रही है...';
      _error = null;
      _result = null;
    });
    try {
      final res = await _session.searchByCnr(norm, _capCtrl.text);
      if (!mounted) return;
      setState(() {
        _result = res.result;
        _capCtrl.clear();
        if (res.freshCaptcha != null) _captchaBytes = res.freshCaptcha;
      });
      await _loadRecent();
    } on EcourtsCaptchaException catch (e) {
      if (mounted) setState(() => _error = e.message);
      await _loadCaptcha(freshSession: false);
    } catch (e) {
      final cached = await EcourtsApi.loadCachedByCnr(norm);
      if (!mounted) return;
      if (cached != null) {
        setState(() {
          _result = cached;
          _error = 'नेटवर्क अनुपलब्ध — सेव किया हुआ केस परिणाम दिखाया जा रहा है।';
        });
      } else {
        setState(() => _error = 'डेटा लोड नहीं हुआ: $e');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openCached(String cnr) async {
    final cached = await EcourtsApi.loadCachedByCnr(cnr);
    if (cached == null || !mounted) return;
    setState(() {
      _cnrCtrl.text = EcourtsApi.normalizeCnr(cnr);
      _result = cached;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final res = _result;
    return Scaffold(
      appBar: const GlassAppBar(title: 'eCourts ज़िला न्यायालय (CNR)'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 840),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GlassCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '16 अक्षर/अंक का CNR नंबर डालें (स्पेस या डैश अपने-आप हट जाएंगे)।',
                        style: TextStyle(fontSize: 13.5, color: p.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _cnrCtrl,
                        onChanged: (v) {
                          final norm = EcourtsApi.normalizeCnr(v);
                          if (norm.length <= 16 && norm != v) {
                            _cnrCtrl.value = TextEditingValue(
                              text: norm,
                              selection: TextSelection.collapsed(offset: norm.length),
                            );
                          }
                        },
                        maxLength: 16,
                        decoration: const InputDecoration(
                          labelText: '16-अंकीय CNR नंबर',
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          if (_captchaBytes != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                color: Colors.white,
                                child: Image.memory(
                                  _captchaBytes!,
                                  width: 170,
                                  height: 54,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            )
                          else
                            Text(
                              'कैप्चा लोड नहीं हुआ',
                              style: TextStyle(color: p.textSecondary, fontSize: 13),
                            ),
                          const SizedBox(width: 12),
                          OutlinedButton.icon(
                            onPressed: _loading ? null : () => _loadCaptcha(freshSession: false),
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('नया कैप्चा'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _capCtrl,
                        maxLength: 6,
                        onSubmitted: (_) => _search(),
                        decoration: const InputDecoration(
                          labelText: 'कैप्चा कोड दर्ज करें',
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 44,
                              child: FilledButton.icon(
                                onPressed: _loading || _captchaBytes == null ? null : _search,
                                icon: const Icon(Icons.search_rounded),
                                label: const Text('केस स्थिति देखें'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const PortalBrowserScreen(
                                  title: 'eCourts ज़िला न्यायालय',
                                  url: EcourtsApi.baseUrl,
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.public_rounded),
                            label: const Text('वेबसाइट (In-App)'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_recent.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'हाल ही में देखे गए CNR (ऑफ़लाइन)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.accent),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: _recent
                        .map(
                          (item) => ActionChip(
                            avatar: const Icon(Icons.history_rounded, size: 15),
                            label: Text(item.label.isEmpty ? item.key : item.label),
                            onPressed: () => _openCached(item.label),
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 12),
                if (_loading) LoadingBanner(text: _loadingText),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  ErrorBanner(
                    message: _error!,
                    onRetry: () => _loadCaptcha(freshSession: true),
                  ),
                ],
                if (res != null) ...[
                  const SizedBox(height: 14),
                  GlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                res.notFound ? 'केस नहीं मिला' : 'केस विवरण',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: p.accent,
                                ),
                              ),
                            ),
                            if (!res.notFound)
                              IconButton(
                                tooltip: 'वॉल्ट में सेव करें',
                                icon: Icon(Icons.bookmark_add_rounded, color: p.accent),
                                onPressed: () async {
                                  await RecordsVault.add(
                                    category: 'vaad',
                                    title: 'eCourts CNR ${_cnrCtrl.text.trim()}',
                                    subtitle: 'ज़िला न्यायालय केस विवरण',
                                    details: res.pairs.isNotEmpty
                                        ? res.pairs.map((e) => '${e.key}: ${e.value}').join('\n')
                                        : res.fullText,
                                  );
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('केस विवरण वॉल्ट में सेव हुआ।')),
                                    );
                                  }
                                },
                              ),
                          ],
                        ),
                        if (res.fromCache && res.savedAtMs > 0) ...[
                          const SizedBox(height: 6),
                          OfflineDataBadge(
                            savedAtMs: res.savedAtMs,
                            onRefresh: _loading ? null : () => _loadCaptcha(freshSession: true),
                          ),
                        ],
                        const SizedBox(height: 10),
                        if (res.pairs.isNotEmpty)
                          ...res.pairs.map(
                            (e) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: SelectableText.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: '${e.key}: ',
                                      style: TextStyle(
                                        color: p.accent,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    TextSpan(
                                      text: e.value,
                                      style: TextStyle(color: p.textPrimary, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        else
                          SelectableText(
                            res.fullText.isEmpty ? 'कोई विवरण नहीं मिला।' : res.fullText,
                            style: TextStyle(color: p.textPrimary, fontSize: 13),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  'नोट: पक्षकार नाम / केस संख्या / FIR खोजने के लिए ऊपर "वेबसाइट (In-App)" बटन दबाकर आधिकारिक पोर्टल खोलें। स्रोत: services.ecourts.gov.in',
                  style: TextStyle(fontSize: 12, color: p.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
