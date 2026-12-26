/// Real Bhu-Naksha Screen — wired to live upbhunaksha.gov.in API (base64 PNG map).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:up_bhulekh_windows/utils/windows_files.dart';
import 'package:up_bhulekh_windows/api/naksha_api.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/hindi_matcher.dart';

class NakshaScreen extends StatefulWidget {
  final String? initialDistrictName;
  final String? initialTehsilName;
  final String? initialVillageName;
  final String? initialGata;

  const NakshaScreen({
    super.key,
    this.initialDistrictName,
    this.initialTehsilName,
    this.initialVillageName,
    this.initialGata,
  });

  @override
  State<NakshaScreen> createState() => _NakshaScreenState();
}

class _NakshaScreenState extends State<NakshaScreen> {
  final NakshaSession _session = NakshaSession();
  final _gataCtrl = TextEditingController();

  List<NakshaPlace> _districts = [];
  List<NakshaPlace> _tehsils = [];
  List<NakshaPlace> _villages = [];
  NakshaPlace? _district;
  NakshaPlace? _tehsil;
  NakshaPlace? _village;

  bool _loading = false;
  String _loadingText = 'लोड हो रहा है...';
  String? _error;
  String? _plotInfo;
  Uint8List? _mapBytes;
  String? _savedPath;

  @override
  void initState() {
    super.initState();
    if (widget.initialGata != null && widget.initialGata!.trim().isNotEmpty) {
      _gataCtrl.text = widget.initialGata!.trim();
    }
    _loadDistricts(autoMatch: widget.initialDistrictName != null);
  }

  @override
  void dispose() {
    _gataCtrl.dispose();
    super.dispose();
  }

  NakshaPlace? _bestMatch(List<NakshaPlace> items, String? target) {
    final q = (target ?? '').trim();
    if (q.isEmpty || items.isEmpty) return null;
    NakshaPlace? best;
    int bestScore = 0;
    for (final it in items) {
      final score = HindiMatcher.matchScore(q, it.name, secondary: it.nameEn);
      if (score > bestScore) {
        bestScore = score;
        best = it;
      }
    }
    return bestScore >= 65 ? best : null;
  }

  Future<void> _loadDistricts({bool autoMatch = false}) async {
    setState(() {
      _loading = true;
      _loadingText = 'भू-नक्शा जिला सूची लोड हो रही है...';
      _error = null;
    });
    try {
      final list = await _session.levelValues(1, '');
      if (!mounted) return;
      setState(() => _districts = list);
      if (autoMatch) {
        final d = _bestMatch(list, widget.initialDistrictName);
        if (d != null) {
          await _loadTehsils(d, autoMatch: true);
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'जिला सूची नहीं मिली: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadTehsils(NakshaPlace d, {bool autoMatch = false}) async {
    setState(() {
      _district = d;
      _tehsil = null;
      _village = null;
      _tehsils = [];
      _villages = [];
      _loading = true;
      _loadingText = 'तहसील सूची लोड हो रही है...';
      _error = null;
    });
    try {
      final list = await _session.levelValues(2, d.code);
      if (!mounted) return;
      setState(() => _tehsils = list);
      if (autoMatch) {
        final t = _bestMatch(list, widget.initialTehsilName);
        if (t != null) {
          await _loadVillages(t, autoMatch: true);
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'तहसील सूची नहीं मिली: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadVillages(NakshaPlace t, {bool autoMatch = false}) async {
    final d = _district;
    if (d == null) return;
    setState(() {
      _tehsil = t;
      _village = null;
      _villages = [];
      _loading = true;
      _loadingText = 'ग्राम सूची लोड हो रही है...';
      _error = null;
    });
    try {
      final list = await _session.levelValues(3, '${d.code},${t.code}');
      if (!mounted) return;
      setState(() => _villages = list);
      if (autoMatch) {
        final v = _bestMatch(list, widget.initialVillageName);
        if (v != null) {
          setState(() => _village = v);
          if (_gataCtrl.text.trim().isNotEmpty) {
            await _fetchPlot();
          }
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'ग्राम सूची नहीं मिली: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _fetchPlot() async {
    final d = _district;
    final t = _tehsil;
    final v = _village;
    final gata = _gataCtrl.text.trim();
    if (d == null || t == null || v == null || gata.isEmpty) {
      setState(() => _error = 'कृपया जिला, तहसील, ग्राम और गाटा संख्या डालें।');
      return;
    }
    final gisCode = '${d.code}${t.code}${v.code}';
    setState(() {
      _loading = true;
      _loadingText = 'गाटा नक्शा लोड हो रहा है...';
      _error = null;
      _plotInfo = null;
      _mapBytes = null;
      _savedPath = null;
    });
    try {
      final info = await _session.plotInfo(gisCode, gata);
      final b64 = await _session.plotImageBase64(gisCode, gata);
      Uint8List? bytes;
      if (b64 != null && b64.isNotEmpty) {
        final cleaned = b64.contains(',') ? b64.split(',').last : b64;
        bytes = base64Decode(cleaned.replaceAll(RegExp(r'\s+'), ''));
      }
      if (mounted) {
        setState(() {
          _plotInfo = info;
          _mapBytes = bytes;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'नक्शा लोड नहीं हुआ: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveImage() async {
    final bytes = _mapBytes;
    if (bytes == null) return;
    try {
      final dir = await getSafeDownloadsDir();
      final file = File(p.join(dir.path, 'Naksha_${_village?.code ?? 'plot'}_${_gataCtrl.text.trim()}.png'));
      await file.writeAsBytes(bytes);
      if (mounted) setState(() => _savedPath = 'नक्शा सेव हुआ: ${file.path}');
      await openLocalFile(file.path);
    } catch (e) {
      if (mounted) setState(() => _savedPath = 'सेव नहीं हुआ: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return Scaffold(
      appBar: const GlassAppBar(title: 'भू-नक्शा (गाटा नक्शा)'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 840),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      SelectField(
                        label: 'जिला',
                        valueText: _district?.name ?? 'जिला चुनें',
                        enabled: _districts.isNotEmpty,
                        onTap: () async {
                          final picked = await showSearchablePicker<NakshaPlace>(
                            context: context,
                            title: 'जिला चुनें',
                            items: _districts,
                            labelOf: (x) => x.nameEn.isEmpty ? x.name : '${x.name} (${x.nameEn})',
                          );
                          if (picked != null) await _loadTehsils(picked);
                        },
                      ),
                      const SizedBox(height: 12),
                      SelectField(
                        label: 'तहसील',
                        valueText: _tehsil?.name ?? 'तहसील चुनें',
                        enabled: _tehsils.isNotEmpty,
                        onTap: () async {
                          final picked = await showSearchablePicker<NakshaPlace>(
                            context: context,
                            title: 'तहसील चुनें',
                            items: _tehsils,
                            labelOf: (x) => x.nameEn.isEmpty ? x.name : '${x.name} (${x.nameEn})',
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
                          final picked = await showSearchablePicker<NakshaPlace>(
                            context: context,
                            title: 'ग्राम चुनें',
                            items: _villages,
                            labelOf: (x) => x.nameEn.isEmpty ? x.name : '${x.name} (${x.nameEn})',
                          );
                          if (picked != null) setState(() => _village = picked);
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _gataCtrl,
                        onSubmitted: (_) => _fetchPlot(),
                        decoration: const InputDecoration(
                          labelText: 'गाटा / प्लॉट संख्या',
                          hintText: 'जैसे 551',
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: FilledButton.icon(
                          onPressed: _loading ? null : _fetchPlot,
                          icon: const Icon(Icons.map_rounded),
                          label: const Text('नक्शा देखें'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (_loading) LoadingBanner(text: _loadingText),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  ErrorBanner(message: _error!, onRetry: _fetchPlot),
                ],
                if (_plotInfo != null || _mapBytes != null) ...[
                  const SizedBox(height: 14),
                  GlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_mapBytes != null) ...[
                          Center(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                color: Colors.white,
                                padding: const EdgeInsets.all(8),
                                child: Image.memory(
                                  _mapBytes!,
                                  fit: BoxFit.contain,
                                  height: 360,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _saveImage,
                            icon: const Icon(Icons.save_alt_rounded),
                            label: const Text('नक्शा PNG सेव करें'),
                          ),
                          if (_savedPath != null) ...[
                            const SizedBox(height: 6),
                            SelectableText(_savedPath!, style: TextStyle(color: p.accent, fontSize: 12)),
                          ],
                          const SizedBox(height: 12),
                        ],
                        if (_plotInfo != null && _plotInfo!.isNotEmpty) ...[
                          Text(
                            'प्लॉट विवरण:',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.accent),
                          ),
                          const SizedBox(height: 6),
                          SelectableText(
                            _plotInfo!,
                            style: TextStyle(color: p.textPrimary, fontSize: 13.5),
                          ),
                        ],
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
