/// Native Jansunwai / IGRS Complaint Tracker Screen (jansunwai.up.nic.in).
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/jansunwai_api.dart';
import 'package:up_bhulekh_windows/screens/portal_browser_screen.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';

class JansunwaiScreen extends StatefulWidget {
  const JansunwaiScreen({super.key});

  @override
  State<JansunwaiScreen> createState() => _JansunwaiScreenState();
}

class _JansunwaiScreenState extends State<JansunwaiScreen> {
  final JansunwaiSession _session = JansunwaiSession();
  final _codeCtrl = TextEditingController();
  final _mobCtrl = TextEditingController();
  final _capCtrl = TextEditingController();

  Uint8List? _captchaBytes;
  JansunwaiResult? _result;
  bool _loading = false;
  String _loadingText = 'जनसुनवाई कैप्चा लोड हो रहा है...';
  String? _error;
  List<({String key, String label, int savedAtMs, int sizeBytes})> _recent = const [];

  @override
  void initState() {
    super.initState();
    _loadRecent();
    _initCaptcha();
  }

  Future<void> _loadRecent() async {
    final items = await OfflineCache.instance.recentHeaders('jansunwai', limit: 8);
    if (mounted) setState(() => _recent = items);
  }

  Future<void> _openRecent(String key, String label) async {
    final entry = await OfflineCache.instance.get(key);
    if (entry == null || !mounted) return;
    try {
      final res = JansunwaiResult.fromJson(
        Map<String, dynamic>.from(jsonDecode(entry.payload) as Map),
        fromCache: true,
        savedAtMs: entry.savedAtMs,
      );
      setState(() {
        _result = res;
        _error = null;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _mobCtrl.dispose();
    _capCtrl.dispose();
    super.dispose();
  }

  Future<void> _initCaptcha() async {
    setState(() {
      _loading = true;
      _loadingText = 'जनसुनवाई पोर्टल से कैप्चा लोड हो रहा है...';
      _error = null;
      _captchaBytes = null;
      _capCtrl.clear();
    });
    try {
      final bytes = await _session.startAndLoadCaptcha();
      if (mounted) setState(() => _captchaBytes = bytes);
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'कैप्चा लोड नहीं हुआ: $e');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshCaptcha() async {
    setState(() {
      _loading = true;
      _loadingText = 'नया कैप्चा लोड हो रहा है...';
      _error = null;
      _capCtrl.clear();
    });
    try {
      final bytes = await _session.refreshCaptcha();
      if (mounted) setState(() => _captchaBytes = bytes);
    } catch (_) {
      await _initCaptcha();
      return;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _loadingText = 'शिकायत की स्थिति जांची जा रही है...';
      _error = null;
      _result = null;
    });
    try {
      final res = await _session.trackComplaint(
        complaintCode: _codeCtrl.text,
        mobile: _mobCtrl.text,
        captcha: _capCtrl.text,
      );
      if (mounted) setState(() => _result = res);
      await _loadRecent();
      // Reload captcha for next query (matching portal behavior).
      _session.refreshCaptcha().then((bytes) {
        if (mounted) {
          setState(() {
            _captchaBytes = bytes;
            _capCtrl.clear();
          });
        }
      }).catchError((_) {});
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final res = _result;
    return Scaffold(
      appBar: const GlassAppBar(title: 'जनसुनवाई / शिकायत स्थिति (IGRS)'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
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
                        'संदर्भ संख्या (14 अंक) और मोबाइल नंबर डालकर अपनी जनसुनवाई शिकायत की स्थिति सीधे ऐप में देखें:',
                        style: TextStyle(fontSize: 14, color: p.textSecondary),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _codeCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 14,
                        decoration: const InputDecoration(
                          labelText: 'शिकायत संख्या / संदर्भ संख्या (14 अंक)',
                          hintText: 'जैसे 40017324001234',
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _mobCtrl,
                        keyboardType: TextInputType.phone,
                        maxLength: 10,
                        decoration: const InputDecoration(
                          labelText: 'पंजीकृत मोबाइल नंबर (10 अंक)',
                          hintText: 'जैसे 9876543210',
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          if (_captchaBytes != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                color: Colors.white,
                                padding: const EdgeInsets.all(2),
                                child: Image.memory(
                                  _captchaBytes!,
                                  width: 165,
                                  height: 52,
                                  fit: BoxFit.contain,
                                  gaplessPlayback: true,
                                  errorBuilder: (_, __, ___) => SizedBox(
                                    width: 165,
                                    height: 52,
                                    child: Center(
                                      child: Text(
                                        'कैप्चा रेंडर त्रुटि',
                                        style: TextStyle(color: Colors.red.shade700, fontSize: 12),
                                      ),
                                    ),
                                  ),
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
                            onPressed: _loading ? null : _refreshCaptcha,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('नया कैप्चा'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _capCtrl,
                        maxLength: 6,
                        onSubmitted: (_) => _submit(),
                        decoration: const InputDecoration(
                          labelText: '6 अंकों का कैप्चा कोड डालें',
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
                                onPressed: _loading ? null : _submit,
                                icon: const Icon(Icons.search_rounded),
                                label: const Text('स्थिति देखें'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const PortalBrowserScreen(
                                  title: 'जनसुनवाई पोर्टल (Web)',
                                  url: JansunwaiSession.trackerUrl,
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
                const SizedBox(height: 14),
                if (_recent.isNotEmpty) ...[
                  Text(
                    'हाल ही में देखे गए (ऑफ़लाइन)',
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
                            onPressed: () => _openRecent(item.key, item.label),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 10),
                ],
                if (_loading) LoadingBanner(text: _loadingText),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  ErrorBanner(message: _error!, onRetry: _initCaptcha),
                ],
                if (res != null) ...[
                  const SizedBox(height: 14),
                  GlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'शिकायत विवरण',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: p.accent,
                          ),
                        ),
                        if (res.fromCache && res.savedAtMs > 0) ...[
                          const SizedBox(height: 6),
                          OfflineDataBadge(
                            savedAtMs: res.savedAtMs,
                            onRefresh: _loading ? null : _refreshCaptcha,
                          ),
                        ],
                        const SizedBox(height: 10),
                        if (res.pairs.isNotEmpty)
                          ...res.pairs.map(
                            (e) => Padding(
                              padding: const EdgeInsets.only(bottom: 7),
                              child: SelectableText.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: '${e.key}: ',
                                      style: TextStyle(
                                        color: p.accent,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    TextSpan(
                                      text: e.value,
                                      style: TextStyle(
                                        color: p.textPrimary,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        else
                          SelectableText(
                            res.fullText.isEmpty ? 'कोई विवरण नहीं मिला।' : res.fullText,
                            style: TextStyle(color: p.textPrimary, fontSize: 13.5),
                          ),
                      ],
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
