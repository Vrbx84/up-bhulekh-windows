/// Native Daily Mandi Rate Screen (Agmarknet / data.gov.in).
/// Liquid Glass Windows desktop port of Android MandiRate.kt.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:up_bhulekh_windows/api/mandi_api.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/records_vault.dart';
import 'package:up_bhulekh_windows/widgets/charts.dart';

class MandiRateScreen extends StatefulWidget {
  const MandiRateScreen({super.key});

  @override
  State<MandiRateScreen> createState() => _MandiRateScreenState();
}

class _MandiRateScreenState extends State<MandiRateScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _districtCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  MandiState _state = MandiApi.states.first;
  MandiResult? _result;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _districtCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final saved = await MandiApi.loadSavedState();
    final savedDist = await MandiApi.loadSavedDistrict();
    final cached = await MandiApi.loadCache(saved.english, district: savedDist);
    if (!mounted) return;
    setState(() {
      _state = saved;
      _districtCtrl.text = savedDist;
      _result = cached;
    });
    await _loadRates();
  }

  Future<void> _loadRates() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final dist = _districtCtrl.text.trim();
    await MandiApi.saveSelectedDistrict(dist);
    try {
      final res = await MandiApi.fetchRates(state: _state.english, district: dist);
      if (!mounted) return;
      setState(() => _result = res);
    } catch (_) {
      final cached = await MandiApi.loadCache(_state.english, district: dist);
      if (!mounted) return;
      setState(() {
        if (cached != null) {
          _result = cached;
          _error = 'इंटरनेट या सर्वर धीमा है — सेव किया हुआ पुराना डेटा दिखाया जा रहा है।';
        } else {
          _error = 'मंडी रेट लोड नहीं हो पाए। इंटरनेट जांचकर फिर कोशिश करें।';
        }
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickState() async {
    final picked = await showSearchablePicker<MandiState>(
      context: context,
      title: 'राज्य चुनें (State)',
      items: MandiApi.states,
      labelOf: (s) => '${s.hindi} (${s.english})',
    );
    if (picked == null) return;
    await MandiApi.saveSelectedState(picked);
    final cached = await MandiApi.loadCache(
      picked.english,
      district: _districtCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _state = picked;
      _result = cached;
    });
    await _loadRates();
  }

  Future<void> _editApiKey() async {
    final current = await MandiApi.loadApiKey();
    if (!mounted) return;
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => _ApiKeyDialog(initialKey: current),
    );
    if (saved == null) return;
    await MandiApi.saveApiKey(saved);
    await _loadRates();
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = (_result?.records ?? const <MandiRecord>[]).where((r) {
      if (q.isEmpty) return true;
      return r.commodity.toLowerCase().contains(q) ||
          r.market.toLowerCase().contains(q) ||
          r.district.toLowerCase().contains(q) ||
          r.variety.toLowerCase().contains(q);
    }).toList();

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
            _searchFocus.requestFocus(),
      },
      child: Focus(
        autofocus: false,
        child: Scaffold(
          appBar: GlassAppBar(
        title: 'मंडी भाव (दैनिक)',
        actions: [
          IconButton(
            icon: Icon(Icons.key_rounded, color: p.bannerContent, size: 19),
            tooltip: 'data.gov.in API Key सेटिंग',
            onPressed: _editApiKey,
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            children: [
              GlassCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectField(
                      label: 'राज्य (State)',
                      valueText: '${_state.hindi} (${_state.english})',
                      onTap: _pickState,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _districtCtrl,
                            onSubmitted: (_) => _loadRates(),
                            decoration: const InputDecoration(
                              isDense: true,
                              labelText: 'जिला फ़िल्टर (वैकल्पिक, English)',
                              prefixIcon: Icon(Icons.location_city_rounded),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            focusNode: _searchFocus,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              isDense: true,
                              labelText: 'फसल / मंडी / जिला खोजें',
                              prefixIcon: Icon(Icons.search_rounded),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        FilledButton.icon(
                          onPressed: _loading ? null : _loadRates,
                          icon: _loading
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(_loading ? 'लोड हो रहा है...' : 'ताज़ा भाव लाएं'),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: _editApiKey,
                          icon: const Icon(Icons.vpn_key_rounded, size: 16),
                          label: Text(
                            _result?.isSampleKey == false ? 'कस्टम API Key सक्रिय' : 'API Key सेट करें',
                          ),
                        ),
                        const Spacer(),
                        if (_result != null)
                          Text(
                            '${filtered.length} / ${_result!.total} रिकॉर्ड'
                            '${_result!.fromCache ? ' (कैश)' : ''}',
                            style: TextStyle(fontSize: 12, color: p.textSecondary),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: TextStyle(color: p.accent, fontSize: 13)),
              ],
              if (_result != null && _result!.fromCache && _result!.fetchedAtMillis > 0) ...[
                const SizedBox(height: 8),
                OfflineDataBadge(
                  savedAtMs: _result!.fetchedAtMillis,
                  onRefresh: _loading ? null : _loadRates,
                ),
              ],
              if (_result?.updatedDate.isNotEmpty == true) ...[
                const SizedBox(height: 8),
                Text(
                  'स्रोत: Agmarknet (data.gov.in) • अपडेट: ${_result!.updatedDate}',
                  style: TextStyle(fontSize: 12, color: p.textSecondary),
                ),
              ],
              const SizedBox(height: 12),
              if (filtered.isEmpty && !_loading)
                GlassCard(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      'कोई मंडी भाव नहीं मिला।',
                      style: TextStyle(fontSize: 14, color: p.textSecondary),
                    ),
                  ),
                )
              else
                ...filtered.map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GlassCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.commodity + (r.variety.isNotEmpty ? ' (${r.variety})' : ''),
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: p.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${r.market} • ${r.district}'
                                  '${r.arrivalDate.isNotEmpty ? ' • ${r.arrivalDate}' : ''}',
                                  style: TextStyle(fontSize: 12.2, color: p.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '₹${r.modalPrice}/क्विंटल',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: p.accent,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'वॉल्ट में सेव करें',
                                    icon: Icon(Icons.bookmark_add_rounded, size: 17, color: p.accent),
                                    onPressed: () async {
                                      await RecordsVault.add(
                                        category: 'mandi',
                                        title: '${r.commodity} ₹${r.modalPrice}/क्विंटल',
                                        subtitle: '${r.market}, ${r.district} (${r.arrivalDate})',
                                        details: 'न्यूनतम: ₹${r.minPrice} • मॉडल: ₹${r.modalPrice} • अधिकतम: ₹${r.maxPrice}',
                                      );
                                      if (mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('मंडी भाव वॉल्ट में सेव हुआ।')),
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                              SizedBox(
                                width: 150,
                                child: MandiPriceBar(
                                  minPrice: r.minPrice,
                                  modalPrice: r.modalPrice,
                                  maxPrice: r.maxPrice,
                                  accent: p.accent,
                                  trackColor: p.fieldBorder,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'न्यूनतम ₹${r.minPrice} • अधिकतम ₹${r.maxPrice}',
                                style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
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

class _ApiKeyDialog extends StatefulWidget {
  final String initialKey;
  const _ApiKeyDialog({required this.initialKey});

  @override
  State<_ApiKeyDialog> createState() => _ApiKeyDialogState();
}

class _ApiKeyDialogState extends State<_ApiKeyDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialKey);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return AlertDialog(
      backgroundColor: p.dialogTop,
      title: Text('data.gov.in API Key (वैकल्पिक)', style: TextStyle(color: p.textPrimary)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'डिफ़ॉल्ट सैंपल कुंजी से 10 रिकॉर्ड आते हैं। अपनी मुफ्त data.gov.in API key डालने पर 100 तक ताज़ा रिकॉर्ड मिलेंगे।',
            style: TextStyle(fontSize: 12.5, color: p.textSecondary),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            decoration: const InputDecoration(
              labelText: 'API Key',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('रद्द करें')),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text.trim()),
          child: const Text('सेव करें'),
        ),
      ],
    );
  }
}
