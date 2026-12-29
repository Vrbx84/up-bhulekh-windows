/// Real RCCMS Vaad Screen — wired to vaad.up.gov.in ASP.NET WebForms client.
/// Supports Case No, Gata-wise (district->tehsil->pargana->village), and Party Name modes.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/vaad_api.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';
import 'package:up_bhulekh_windows/utils/records_vault.dart';
import 'package:up_bhulekh_windows/utils/hindi_matcher.dart';

class VaadScreen extends StatefulWidget {
  final int initialMode;
  final String? initialGata;
  final String? initialPartyName;
  final String? initialDistrictName;
  final String? initialTehsilName;
  final String? initialParganaName;
  final String? initialVillageName;

  const VaadScreen({
    super.key,
    this.initialMode = VaadApi.modeCase,
    this.initialGata,
    this.initialPartyName,
    this.initialDistrictName,
    this.initialTehsilName,
    this.initialParganaName,
    this.initialVillageName,
  });

  @override
  State<VaadScreen> createState() => _VaadScreenState();
}

class _VaadScreenState extends State<VaadScreen> {
  late int _mode;
  final _caseSession = VaadSession();
  final _gataSession = VaadSession();
  final _partySession = VaadSession();

  final _caseCtrl = TextEditingController();
  final _gataCtrl = TextEditingController();
  final _partyCtrl = TextEditingController();

  // Gata cascade
  List<VaadOption> _gDistricts = [];
  List<VaadOption> _gTehsils = [];
  List<VaadOption> _gParganas = [];
  List<VaadOption> _gVillages = [];
  VaadOption? _gDistrict, _gTehsil, _gPargana, _gVillage;

  // Party cascade
  String _pLevel = '3';
  String _petType = 'P';
  List<VaadOption> _pYears = [const VaadOption('0', 'सभी वर्ष')];
  VaadOption _pYear = const VaadOption('0', 'सभी वर्ष');
  List<VaadOption> _pMandals = [];
  List<VaadOption> _pDistricts = [];
  List<VaadOption> _pTehsils = [];
  List<VaadOption> _pCourts = [];
  VaadOption? _pMandal, _pDistrict, _pTehsil, _pCourt;

  VaadResult? _result;
  bool _loading = false;
  String _loadingText = 'लोड हो रहा है...';
  String? _error;
  List<({String key, String label, int savedAtMs, int sizeBytes})> _recent = const [];

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _loadRecent();
    if (widget.initialGata != null && widget.initialGata!.trim().isNotEmpty) {
      _gataCtrl.text = widget.initialGata!.trim();
    }
    if (widget.initialPartyName != null && widget.initialPartyName!.trim().isNotEmpty) {
      _partyCtrl.text = widget.initialPartyName!.trim();
    }
    if (_mode == VaadApi.modeGata) _initGata(autoMatch: widget.initialDistrictName != null);
    if (_mode == VaadApi.modeParty) _initParty();
  }

  Future<void> _loadRecent() async {
    final items = await OfflineCache.instance.recentHeaders('vaad', limit: 8);
    if (mounted) setState(() => _recent = items);
  }

  Future<void> _openRecent(String key) async {
    final entry = await OfflineCache.instance.get(key);
    if (entry == null || !mounted) return;
    try {
      final res = VaadResult.fromJson(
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

  VaadOption? _bestVaadMatch(List<VaadOption> options, String? target) {
    final q = (target ?? '').trim();
    if (q.isEmpty || options.isEmpty) return null;
    VaadOption? best;
    int bestScore = 0;
    for (final o in options) {
      final score = HindiMatcher.matchScore(q, o.label);
      if (score > bestScore) {
        bestScore = score;
        best = o;
      }
    }
    return bestScore >= 65 ? best : null;
  }

  @override
  void dispose() {
    _caseCtrl.dispose();
    _gataCtrl.dispose();
    _partyCtrl.dispose();
    super.dispose();
  }

  Future<void> _initGata({bool autoMatch = false}) async {
    if (_gDistricts.isNotEmpty) return;
    setState(() {
      _loading = true;
      _loadingText = 'वाद पोर्टल से जिला सूची लोड हो रही है...';
      _error = null;
    });
    try {
      final list = await _gataSession.startGata();
      if (!mounted) return;
      setState(() => _gDistricts = list);
      if (autoMatch) {
        final d = _bestVaadMatch(list, widget.initialDistrictName);
        if (d != null) {
          setState(() => _gDistrict = d);
          final tehsils = await _gataSession.gataCascade(0, d.value);
          if (!mounted) return;
          setState(() => _gTehsils = tehsils);
          final t = _bestVaadMatch(tehsils, widget.initialTehsilName);
          if (t != null) {
            setState(() => _gTehsil = t);
            final parganas = await _gataSession.gataCascade(1, t.value);
            if (!mounted) return;
            setState(() => _gParganas = parganas);
            final pg = _bestVaadMatch(parganas, widget.initialParganaName) ??
                (parganas.length == 1 ? parganas.first : null);
            if (pg != null) {
              setState(() => _gPargana = pg);
              final villages = await _gataSession.gataCascade(2, pg.value);
              if (!mounted) return;
              setState(() => _gVillages = villages);
              final v = _bestVaadMatch(villages, widget.initialVillageName);
              if (v != null) {
                setState(() => _gVillage = v);
                if (_gataCtrl.text.trim().isNotEmpty) {
                  await _search();
                }
              }
            }
          }
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'जिला सूची नहीं मिली: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _initParty() async {
    if (_pMandals.isNotEmpty) return;
    setState(() {
      _loading = true;
      _loadingText = 'वाद पोर्टल से मण्डल सूची लोड हो रही है...';
      _error = null;
    });
    try {
      final pair = await _partySession.startParty(level: _pLevel);
      if (mounted) {
        setState(() {
          _pMandals = pair.key;
          if (pair.value.isNotEmpty) {
            _pYears = pair.value;
            _pYear = pair.value.first;
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'मण्डल सूची नहीं मिली: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _search() async {
    setState(() {
      _loading = true;
      _loadingText = 'वाद रिकॉर्ड खोजे जा रहे हैं...';
      _error = null;
      _result = null;
    });
    try {
      VaadResult res;
      if (_mode == VaadApi.modeCase) {
        if (_caseCtrl.text.trim().isEmpty) {
          throw StateError('कृपया कंप्यूटरीकृत वाद संख्या डालें।');
        }
        res = await _caseSession.searchByCaseNo(_caseCtrl.text.trim());
      } else if (_mode == VaadApi.modeGata) {
        if (_gVillage == null || _gataCtrl.text.trim().isEmpty) {
          throw StateError('कृपया जिला, तहसील, परगना, ग्राम और गाटा संख्या डालें।');
        }
        res = await _gataSession.searchByGata(_gataCtrl.text.trim());
      } else {
        if (_partyCtrl.text.trim().isEmpty) {
          throw StateError('कृपया वादी/प्रतिवादी का नाम डालें।');
        }
        res = await _partySession.searchByParty(
          petType: _petType,
          caseYear: _pYear.value,
          name: _partyCtrl.text.trim(),
        );
      }
      if (mounted) setState(() => _result = res);
      await _loadRecent();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openDetail(VaadRow row) async {
    final url = row.detailUrl;
    if (url == null || url.isEmpty) return;
    final session = _mode == VaadApi.modeCase
        ? _caseSession
        : _mode == VaadApi.modeGata
            ? _gataSession
            : _partySession;
    setState(() {
      _loading = true;
      _loadingText = 'वाद का पूरा विवरण लोड हो रहा है...';
      _error = null;
    });
    try {
      final detail = await session.caseDetail(url);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => _VaadDetailDialog(detail: detail),
      );
    } catch (e) {
      if (mounted) setState(() => _error = 'विवरण लोड नहीं हुआ: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return Scaffold(
      appBar: const GlassAppBar(title: 'वाद स्थिति (RCCMS राजस्व न्यायालय)'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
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
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('वाद संख्या द्वारा'),
                            selected: _mode == VaadApi.modeCase,
                            onSelected: (_) => setState(() {
                              _mode = VaadApi.modeCase;
                              _result = null;
                              _error = null;
                            }),
                          ),
                          ChoiceChip(
                            label: const Text('गाटा द्वारा'),
                            selected: _mode == VaadApi.modeGata,
                            onSelected: (_) {
                              setState(() {
                                _mode = VaadApi.modeGata;
                                _result = null;
                                _error = null;
                              });
                              _initGata();
                            },
                          ),
                          ChoiceChip(
                            label: const Text('नाम द्वारा (वादी/प्रतिवादी)'),
                            selected: _mode == VaadApi.modeParty,
                            onSelected: (_) {
                              setState(() {
                                _mode = VaadApi.modeParty;
                                _result = null;
                                _error = null;
                              });
                              _initParty();
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (_mode == VaadApi.modeCase)
                        TextField(
                          controller: _caseCtrl,
                          onSubmitted: (_) => _search(),
                          decoration: const InputDecoration(
                            labelText: 'कंप्यूटरीकृत वाद संख्या',
                            hintText: 'जैसे T201902570401234',
                          ),
                        )
                      else if (_mode == VaadApi.modeGata)
                        _buildGataForm()
                      else
                        _buildPartyForm(),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: FilledButton.icon(
                          onPressed: _loading ? null : _search,
                          icon: const Icon(Icons.search_rounded),
                          label: const Text('वाद खोजें'),
                        ),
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
                            onPressed: () => _openRecent(item.key),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 10),
                ],
                if (_loading) LoadingBanner(text: _loadingText),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  ErrorBanner(message: _error!, onRetry: _search),
                ],
                if (_result != null) ...[
                  const SizedBox(height: 14),
                  if (_result!.fromCache && _result!.savedAtMs > 0) ...[
                    OfflineDataBadge(
                      savedAtMs: _result!.savedAtMs,
                      onRefresh: _loading ? null : _search,
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (_result!.totalText != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        _result!.totalText!,
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.accent),
                      ),
                    ),
                  if (_result!.message != null)
                    GlassCard(
                      child: SelectableText(
                        _result!.message!,
                        style: TextStyle(color: p.textSecondary, fontSize: 13.5),
                      ),
                    ),
                  ..._result!.rows.map(
                    (row) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: GlassCard(
                        onTap: row.detailUrl != null ? () => _openDetail(row) : null,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: List.generate(row.cells.length, (i) {
                            final header = i < _result!.headers.length ? _result!.headers[i] : 'कॉलम ${i + 1}';
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Text(
                                '$header: ${row.cells[i]}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: i == 0 || i == 1 ? p.textPrimary : p.textSecondary,
                                  fontWeight: i == 0 || i == 1 ? FontWeight.w700 : FontWeight.w400,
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

  Widget _buildGataForm() {
    return Column(
      children: [
        SelectField(
          label: 'जिला',
          valueText: _gDistrict?.label ?? 'जिला चुनें',
          enabled: _gDistricts.isNotEmpty,
          onTap: () async {
            final picked = await showSearchablePicker<VaadOption>(
              context: context,
              title: 'जिला चुनें',
              items: _gDistricts,
              labelOf: (o) => o.label,
            );
            if (picked == null) return;
            setState(() {
              _gDistrict = picked;
              _gTehsil = _gPargana = _gVillage = null;
              _gTehsils = _gParganas = _gVillages = [];
              _loading = true;
              _loadingText = 'तहसील सूची लोड हो रही है...';
            });
            try {
              final next = await _gataSession.gataCascade(0, picked.value);
              if (mounted) setState(() => _gTehsils = next);
            } catch (e) {
              if (mounted) setState(() => _error = '$e');
            } finally {
              if (mounted) setState(() => _loading = false);
            }
          },
        ),
        const SizedBox(height: 10),
        SelectField(
          label: 'तहसील',
          valueText: _gTehsil?.label ?? 'तहसील चुनें',
          enabled: _gTehsils.isNotEmpty,
          onTap: () async {
            final picked = await showSearchablePicker<VaadOption>(
              context: context,
              title: 'तहसील चुनें',
              items: _gTehsils,
              labelOf: (o) => o.label,
            );
            if (picked == null) return;
            setState(() {
              _gTehsil = picked;
              _gPargana = _gVillage = null;
              _gParganas = _gVillages = [];
              _loading = true;
              _loadingText = 'परगना सूची लोड हो रही है...';
            });
            try {
              final next = await _gataSession.gataCascade(1, picked.value);
              if (mounted) setState(() => _gParganas = next);
            } catch (e) {
              if (mounted) setState(() => _error = '$e');
            } finally {
              if (mounted) setState(() => _loading = false);
            }
          },
        ),
        const SizedBox(height: 10),
        SelectField(
          label: 'परगना',
          valueText: _gPargana?.label ?? 'परगना चुनें',
          enabled: _gParganas.isNotEmpty,
          onTap: () async {
            final picked = await showSearchablePicker<VaadOption>(
              context: context,
              title: 'परगना चुनें',
              items: _gParganas,
              labelOf: (o) => o.label,
            );
            if (picked == null) return;
            setState(() {
              _gPargana = picked;
              _gVillage = null;
              _gVillages = [];
              _loading = true;
              _loadingText = 'ग्राम सूची लोड हो रही है...';
            });
            try {
              final next = await _gataSession.gataCascade(2, picked.value);
              if (mounted) setState(() => _gVillages = next);
            } catch (e) {
              if (mounted) setState(() => _error = '$e');
            } finally {
              if (mounted) setState(() => _loading = false);
            }
          },
        ),
        const SizedBox(height: 10),
        SelectField(
          label: 'ग्राम',
          valueText: _gVillage?.label ?? 'ग्राम चुनें',
          enabled: _gVillages.isNotEmpty,
          onTap: () async {
            final picked = await showSearchablePicker<VaadOption>(
              context: context,
              title: 'ग्राम चुनें',
              items: _gVillages,
              labelOf: (o) => o.label,
            );
            if (picked == null) return;
            _gataSession.setGataVillage(picked.value);
            setState(() => _gVillage = picked);
          },
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _gataCtrl,
          onSubmitted: (_) => _search(),
          decoration: const InputDecoration(labelText: 'गाटा संख्या (जैसे 536)'),
        ),
      ],
    );
  }

  Widget _buildPartyForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: VaadApi.partyLevels.map((lvl) {
            return ChoiceChip(
              label: Text(lvl.label),
              selected: _pLevel == lvl.value,
              onSelected: (_) async {
                setState(() {
                  _pLevel = lvl.value;
                  _pMandal = _pDistrict = _pTehsil = _pCourt = null;
                  _pDistricts = _pTehsils = _pCourts = [];
                  _loading = true;
                  _loadingText = 'स्तर बदल रहा है...';
                });
                try {
                  final mandals = await _partySession.partyLevelChange(lvl.value);
                  if (mounted) setState(() => _pMandals = mandals);
                } catch (e) {
                  if (mounted) setState(() => _error = '$e');
                } finally {
                  if (mounted) setState(() => _loading = false);
                }
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        SelectField(
          label: 'मण्डल',
          valueText: _pMandal?.label ?? 'मण्डल चुनें',
          enabled: _pMandals.isNotEmpty,
          onTap: () async {
            final picked = await showSearchablePicker<VaadOption>(
              context: context,
              title: 'मण्डल चुनें',
              items: _pMandals,
              labelOf: (o) => o.label,
            );
            if (picked == null) return;
            setState(() {
              _pMandal = picked;
              _pDistrict = _pTehsil = _pCourt = null;
              _pDistricts = _pTehsils = _pCourts = [];
              _loading = true;
              _loadingText = 'जनपद लोड हो रहे हैं...';
            });
            try {
              final next = await _partySession.partyCascade(0, picked.value);
              if (mounted) setState(() => _pDistricts = next);
            } catch (e) {
              if (mounted) setState(() => _error = '$e');
            } finally {
              if (mounted) setState(() => _loading = false);
            }
          },
        ),
        if (_pLevel == '2' || _pLevel == '3') ...[
          const SizedBox(height: 10),
          SelectField(
            label: 'जनपद',
            valueText: _pDistrict?.label ?? 'जनपद चुनें',
            enabled: _pDistricts.isNotEmpty,
            onTap: () async {
              final picked = await showSearchablePicker<VaadOption>(
                context: context,
                title: 'जनपद चुनें',
                items: _pDistricts,
                labelOf: (o) => o.label,
              );
              if (picked == null) return;
              setState(() {
                _pDistrict = picked;
                _pTehsil = _pCourt = null;
                _pTehsils = _pCourts = [];
                _loading = true;
                _loadingText = 'तहसील / न्यायालय लोड हो रहे हैं...';
              });
              try {
                final next = await _partySession.partyCascade(1, picked.value);
                if (mounted) {
                  setState(() {
                    if (_pLevel == '2') {
                      _pCourts = next;
                    } else {
                      _pTehsils = next;
                    }
                  });
                }
              } catch (e) {
                if (mounted) setState(() => _error = '$e');
              } finally {
                if (mounted) setState(() => _loading = false);
              }
            },
          ),
        ],
        if (_pLevel == '3') ...[
          const SizedBox(height: 10),
          SelectField(
            label: 'तहसील',
            valueText: _pTehsil?.label ?? 'तहसील चुनें',
            enabled: _pTehsils.isNotEmpty,
            onTap: () async {
              final picked = await showSearchablePicker<VaadOption>(
                context: context,
                title: 'तहसील चुनें',
                items: _pTehsils,
                labelOf: (o) => o.label,
              );
              if (picked == null) return;
              setState(() {
                _pTehsil = picked;
                _pCourt = null;
                _pCourts = [];
                _loading = true;
                _loadingText = 'न्यायालय लोड हो रहे हैं...';
              });
              try {
                final next = await _partySession.partyCascade(2, picked.value);
                if (mounted) setState(() => _pCourts = next);
              } catch (e) {
                if (mounted) setState(() => _error = '$e');
              } finally {
                if (mounted) setState(() => _loading = false);
              }
            },
          ),
        ],
        if (_pCourts.isNotEmpty) ...[
          const SizedBox(height: 10),
          SelectField(
            label: 'न्यायालय (Court)',
            valueText: _pCourt?.label ?? 'न्यायालय चुनें',
            onTap: () async {
              final picked = await showSearchablePicker<VaadOption>(
                context: context,
                title: 'न्यायालय चुनें',
                items: _pCourts,
                labelOf: (o) => o.label,
              );
              if (picked == null) return;
              _partySession.setPartyCourt(picked.value);
              setState(() => _pCourt = picked);
            },
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            ChoiceChip(
              label: const Text('वादी (Petitioner)'),
              selected: _petType == 'P',
              onSelected: (_) => setState(() => _petType = 'P'),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('प्रतिवादी (Respondent)'),
              selected: _petType == 'R',
              onSelected: (_) => setState(() => _petType = 'R'),
            ),
            const Spacer(),
            SizedBox(
              width: 170,
              child: SelectField(
                label: 'वर्ष',
                valueText: _pYear.label,
                onTap: () async {
                  final picked = await showSearchablePicker<VaadOption>(
                    context: context,
                    title: 'वर्ष चुनें',
                    items: _pYears,
                    labelOf: (o) => o.label,
                  );
                  if (picked != null) setState(() => _pYear = picked);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _partyCtrl,
          onSubmitted: (_) => _search(),
          decoration: const InputDecoration(labelText: 'वादी / प्रतिवादी का नाम'),
        ),
      ],
    );
  }
}

class _VaadDetailDialog extends StatelessWidget {
  final VaadDetail detail;
  const _VaadDetailDialog({required this.detail});

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 740, maxHeight: 640),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(colors: [p.dialogTop, p.dialogBottom]),
            border: Border.all(color: p.cardBorderTop.withValues(alpha: 0.45)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'वाद का पूरा विवरण',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'वॉल्ट में सेव करें',
                    icon: Icon(Icons.bookmark_add_rounded, color: p.accent),
                    onPressed: () async {
                      final summary = detail.pairs.isNotEmpty
                          ? detail.pairs.map((e) => '${e.key}: ${e.value}').join('\n')
                          : detail.text;
                      await RecordsVault.add(
                        category: 'vaad',
                        title: detail.pairs.isNotEmpty ? detail.pairs.first.value : 'राजस्व वाद विवरण',
                        subtitle: 'RCCMS वाद रिकॉर्ड',
                        details: summary,
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('वाद विवरण वॉल्ट में सेव हुआ।')),
                        );
                      }
                    },
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: p.textSecondary),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: SingleChildScrollView(
                  child: detail.pairs.isNotEmpty
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: detail.pairs
                              .map(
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
                                          style: TextStyle(
                                            color: p.textPrimary,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        )
                      : SelectableText(
                          detail.text,
                          style: TextStyle(color: p.textPrimary, fontSize: 13),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
