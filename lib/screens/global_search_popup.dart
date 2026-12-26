/// Global Pop-up Name Search Dialog for UP Bhulekh Windows.
///
/// Features:
///  - District -> Tehsil -> Village cascade right inside the pop-up
///    (auto-loads & persists 'recent' selection from SharedPreferences).
///  - Bilingual English (Roman) <-> Hindi (Devanagari) fuzzy matching
///    via [HindiMatcher] (e.g. "Asgar Ali" matches "असगर अली").
///  - Shows FULL details right inside the pop-up (no screen navigation required):
///      * All Khatauni khatas, gatas/khasras, areas (hectare + bigha)
///      * Full ROR detail (all co-owners, address, share/hissa, land type,
///        revenue payable, mortgage/charges, pending cases, remarks/orders)
///      * Cached IGRSUP Registry matches saved inside the app
///  - One-click PDF buttons right on each person card:
///      * "सभी खाते PDF" (easy combined owner summary PDF)
///      * "मूल PDF" (official portal-format landscape single khata PDF)
///      * "ओरिजिनल वेबसाइट" (opens upbhulekh.gov.in in-app browser)
///  - App data only (no external local folders/wiki).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/api/vaad_api.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/screens/portal_browser_screen.dart';
import 'package:up_bhulekh_windows/screens/vaad_screen.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/hindi_matcher.dart';
import 'package:up_bhulekh_windows/utils/khatauni_pdf.dart';
import 'package:up_bhulekh_windows/utils/windows_files.dart';

Future<void> showGlobalSearchPopup(
  BuildContext context, {
  String initialQuery = '',
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) => GlobalSearchPopup(initialQuery: initialQuery),
  );
}

class _CachedRegistryHit {
  final String cacheKey;
  final RegistryRow row;
  const _CachedRegistryHit(this.cacheKey, this.row);
}

class _OwnerMatch {
  final Owner owner;
  final int score;
  const _OwnerMatch(this.owner, this.score);
}

class GlobalSearchPopup extends StatefulWidget {
  final String initialQuery;
  const GlobalSearchPopup({super.key, this.initialQuery = ''});

  @override
  State<GlobalSearchPopup> createState() => _GlobalSearchPopupState();
}

class _GlobalSearchPopupState extends State<GlobalSearchPopup> {
  final BhulekhApi _api = BhulekhApi.instance;
  late final TextEditingController _queryCtrl;

  List<Tehsil> _tehsils = [];
  List<Village> _villages = [];
  District? _district;
  Tehsil? _tehsil;
  Village? _village;
  String _fasli = '';

  List<Owner> _villageOwners = [];
  String _loadedOwnersVillageCode = '';

  List<_OwnerMatch> _ownerHits = [];
  List<RecordRow> _directRecordHits = [];
  List<_CachedRegistryHit> _registryHits = [];

  final Set<String> _expandedKeys = {};
  final Map<String, List<RecordRow>> _ownerRowsCache = {};
  final Map<String, RorDetail> _rorCache = {};
  final Set<String> _loadingOwnerKeys = {};
  final Map<String, String> _ownerErrors = {};

  bool _loadingLocation = false;
  bool _searching = false;
  String _statusText = '';
  String? _error;
  bool _hasSearched = false;
  String? _busyPdfKey;
  File? _lastSavedPdf;

  @override
  void initState() {
    super.initState();
    _queryCtrl = TextEditingController(text: widget.initialQuery);
    _restoreRecent();
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  String _ownerKey(Owner o) => '${o.name}\u0001${o.father}';

  bool _isNumericQuery(String q) =>
      RegExp(r'^[0-9\u0966-\u096F]+[क-हa-zA-Zमि]*$').hasMatch(q.trim());

  Future<void> _restoreRecent() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('recent');
      if (raw != null && raw.isNotEmpty) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        final d = District.fromJson(Map<String, dynamic>.from(map['district'] as Map));
        final t = Tehsil.fromJson(Map<String, dynamic>.from(map['tehsil'] as Map));
        final v = Village.fromJson(Map<String, dynamic>.from(map['village'] as Map));
        if (!mounted) return;
        setState(() {
          _district = d;
          _tehsil = t;
          _village = v;
        });
        _api.currentFasli(v.code, d.code).then((f) {
          if (mounted) setState(() => _fasli = f);
        });
        _loadTehsils(d.code, keepSelection: true);
        _loadVillages(d.code, t.code, keepSelection: true);
        if (widget.initialQuery.trim().isNotEmpty) {
          await _runSearch();
        }
        return;
      }
    } catch (_) {}

    // Even without a selected village, search cached app registry rows if query exists.
    if (widget.initialQuery.trim().isNotEmpty) {
      await _searchCachedRegistry(widget.initialQuery.trim());
    }
  }

  Future<void> _saveRecent() async {
    if (_district == null || _tehsil == null || _village == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'recent',
        jsonEncode({
          'district': _district!.toJson(),
          'tehsil': _tehsil!.toJson(),
          'village': _village!.toJson(),
        }),
      );
    } catch (_) {}
  }

  Future<void> _loadTehsils(String districtCode, {bool keepSelection = false}) async {
    if (!keepSelection) {
      setState(() {
        _loadingLocation = true;
        _statusText = 'तहसील सूची लोड हो रही है...';
        _error = null;
      });
    }
    try {
      final list = await _api.tehsils(districtCode);
      if (!mounted) return;
      setState(() {
        _tehsils = list;
        if (!keepSelection) {
          _tehsil = null;
          _village = null;
          _villages = [];
          _villageOwners = [];
          _loadedOwnersVillageCode = '';
          _ownerHits = [];
          _directRecordHits = [];
          _fasli = '';
          _hasSearched = false;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'तहसील सूची लोड नहीं हुई: $e');
    } finally {
      if (mounted && !keepSelection) setState(() => _loadingLocation = false);
    }
  }

  Future<void> _loadVillages(
    String districtCode,
    String tehsilCode, {
    bool keepSelection = false,
  }) async {
    if (!keepSelection) {
      setState(() {
        _loadingLocation = true;
        _statusText = 'ग्राम सूची लोड हो रही है...';
        _error = null;
      });
    }
    try {
      final list = await _api.villages(districtCode, tehsilCode);
      if (!mounted) return;
      setState(() {
        _villages = list;
        if (!keepSelection) {
          _village = null;
          _villageOwners = [];
          _loadedOwnersVillageCode = '';
          _ownerHits = [];
          _directRecordHits = [];
          _fasli = '';
          _hasSearched = false;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'ग्राम सूची लोड नहीं हुई: $e');
    } finally {
      if (mounted && !keepSelection) setState(() => _loadingLocation = false);
    }
  }

  Future<void> _searchCachedRegistry(String query) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hits = <_CachedRegistryHit>[];
      for (final k in prefs.getKeys()) {
        if (!k.startsWith('reg_')) continue;
        final raw = prefs.getString(k);
        if (raw == null || raw.isEmpty) continue;
        try {
          final arr = jsonDecode(raw) as List<dynamic>;
          for (final item in arr) {
            if (item is! Map) continue;
            final row = RegistryRow.fromJson(Map<String, dynamic>.from(item));
            final text = row.cells.join(' ');
            if (HindiMatcher.matches(query, text)) {
              hits.add(_CachedRegistryHit(k.substring(4), row));
            }
          }
        } catch (_) {}
      }
      if (mounted) setState(() => _registryHits = hits);
    } catch (_) {}
  }

  Future<void> _runSearch() async {
    final query = _queryCtrl.text.trim();
    if (query.isEmpty) {
      setState(() => _error = 'खोजने के लिए नाम (Hindi / English), गाटा या खाता संख्या लिखें।');
      return;
    }

    setState(() {
      _searching = true;
      _error = null;
      _hasSearched = true;
      _ownerHits = [];
      _directRecordHits = [];
      _expandedKeys.clear();
      _statusText = 'खोजा जा रहा है...';
    });

    // Always search app's cached registry entries immediately.
    await _searchCachedRegistry(query);

    final d = _district;
    final t = _tehsil;
    final v = _village;
    if (d == null || t == null || v == null) {
      if (mounted) {
        setState(() {
          _searching = false;
          _error = 'खतौनी और गाटा विवरण के लिए ऊपर जिला → तहसील → ग्राम चुनें।';
        });
      }
      return;
    }

    _saveRecent();

    try {
      if (_isNumericQuery(query)) {
        if (mounted) setState(() => _statusText = 'गाटा और खाता संख्या से खतौनी खोजी जा रही है...');
        final normalized = HindiMatcher.normalizeRaw(query);
        final results = await Future.wait([
          _api.searchByGata(d.code, v.code, normalized).catchError((_) => <RecordRow>[]),
          _api.searchByKhata(d.code, v.code, normalized).catchError((_) => <RecordRow>[]),
        ]);
        final seen = <String>{};
        final combined = <RecordRow>[];
        for (final list in results) {
          for (final r in list) {
            final key = '${r.khata}|${r.khasra}|${r.uniqueCode}|${r.name ?? ""}';
            if (seen.add(key)) combined.add(r);
          }
        }
        if (mounted) {
          setState(() {
            _directRecordHits = combined;
            _searching = false;
          });
        }
        // Auto-load full ROR detail for the first few matched numeric records.
        for (final r in combined.take(3)) {
          _loadRorForRecord(r);
        }
        return;
      }

      // Name search (supports English/Roman <-> Hindi Devanagari!)
      if (_loadedOwnersVillageCode != v.code || _villageOwners.isEmpty) {
        if (mounted) {
          setState(() => _statusText = '${v.hindi} के सभी खातेदार लोड हो रहे हैं...');
        }
        final owners = await _api.allOwners(d.code, v.code);
        _villageOwners = owners;
        _loadedOwnersVillageCode = v.code;
      }

      if (mounted) {
        setState(() => _statusText = 'नाम मिलान हो रहा है (Hindi + English)...');
      }

      final scored = <_OwnerMatch>[];
      for (final o in _villageOwners) {
        final score = HindiMatcher.matchScore(query, o.name, secondary: o.father);
        if (score > 0) {
          scored.add(_OwnerMatch(o, score));
        }
      }
      scored.sort((a, b) => b.score.compareTo(a.score));

      // Fallback: if Hindi query returned 0 in cached master list, try portal live name API.
      if (scored.isEmpty && HindiMatcher.containsDevanagari(query)) {
        final liveRows = await _api.searchByName(d.code, v.code, query).catchError((_) => <RecordRow>[]);
        if (liveRows.isNotEmpty) {
          if (mounted) {
            setState(() {
              _directRecordHits = liveRows;
              _searching = false;
            });
          }
          for (final r in liveRows.take(3)) {
            _loadRorForRecord(r);
          }
          return;
        }
      }

      if (mounted) {
        setState(() {
          _ownerHits = scored;
          _searching = false;
        });
      }

      // Auto-expand & fetch FULL Khatauni + ROR details for the top match
      // so details appear right on the popup without clicking inside!
      if (scored.isNotEmpty) {
        final top = scored.first.owner;
        _expandAndLoadOwner(top);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _searching = false;
          _error = 'खोज में त्रुटि: $e';
        });
      }
    }
  }

  Future<void> _expandAndLoadOwner(Owner owner) async {
    final key = _ownerKey(owner);
    setState(() {
      _expandedKeys.add(key);
      _ownerErrors.remove(key);
    });
    if (_ownerRowsCache.containsKey(key)) return;

    final d = _district;
    final t = _tehsil;
    final v = _village;
    if (d == null || t == null || v == null) return;

    setState(() => _loadingOwnerKeys.add(key));
    try {
      final rows = await _api.ownerRecords(d.code, v.code, owner.name);
      if (mounted) {
        setState(() => _ownerRowsCache[key] = rows);
      }
      // Fetch full ROR details for each unique khata so everything shows inline.
      final fetchedKhatas = <String>{};
      for (final r in rows) {
        final rKey = '${r.khata}|${r.uniqueCode}';
        if (!fetchedKhatas.add(rKey) || _rorCache.containsKey(rKey)) continue;
        try {
          final detail = await _api.rorDetail(
            districtCode: d.code,
            tehsilCode: t.code,
            villageCode: v.code,
            khata: r.khata,
            uniqueCode: r.uniqueCode,
          );
          if (mounted) {
            setState(() => _rorCache[rKey] = detail);
          }
        } catch (_) {}
      }
    } catch (e) {
      if (mounted) {
        setState(() => _ownerErrors[key] = 'विवरण लोड नहीं हुआ: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _loadingOwnerKeys.remove(key));
      }
    }
  }

  Future<void> _loadRorForRecord(RecordRow r) async {
    final d = _district;
    final t = _tehsil;
    final v = _village;
    if (d == null || t == null || v == null) return;
    final rKey = '${r.khata}|${r.uniqueCode}';
    if (_rorCache.containsKey(rKey)) return;
    try {
      final detail = await _api.rorDetail(
        districtCode: d.code,
        tehsilCode: t.code,
        villageCode: v.code,
        khata: r.khata,
        uniqueCode: r.uniqueCode,
      );
      if (mounted) setState(() => _rorCache[rKey] = detail);
    } catch (_) {}
  }

  Future<void> _saveCombinedPdf(Owner owner) async {
    final d = _district;
    final t = _tehsil;
    final v = _village;
    final key = _ownerKey(owner);
    final rows = _ownerRowsCache[key];
    if (d == null || t == null || v == null || rows == null || rows.isEmpty) return;

    setState(() {
      _busyPdfKey = 'all|$key';
      _error = null;
    });
    try {
      final details = <String, RorDetail>{};
      for (final r in rows) {
        final rKey = '${r.khata}|${r.uniqueCode}';
        final cached = _rorCache[rKey];
        if (cached != null) {
          details[rKey] = cached;
        } else {
          try {
            final detail = await _api.rorDetail(
              districtCode: d.code,
              tehsilCode: t.code,
              villageCode: v.code,
              khata: r.khata,
              uniqueCode: r.uniqueCode,
            );
            details[rKey] = detail;
            _rorCache[rKey] = detail;
          } catch (_) {}
        }
      }
      final file = await KhatauniPdf.saveEasyOwnerPdf(
        district: d,
        tehsil: t,
        village: v,
        fasli: _fasli,
        owner: owner,
        records: rows,
        details: details,
      );
      if (mounted) setState(() => _lastSavedPdf = file);
      await openLocalFile(file.path);
    } catch (e) {
      if (mounted) setState(() => _error = 'PDF नहीं बन सका: $e');
    } finally {
      if (mounted) setState(() => _busyPdfKey = null);
    }
  }

  Future<void> _saveOriginalPdf(RecordRow row) async {
    final d = _district;
    final t = _tehsil;
    final v = _village;
    if (d == null || t == null || v == null) return;
    final rKey = '${row.khata}|${row.uniqueCode}';

    setState(() {
      _busyPdfKey = 'orig|$rKey';
      _error = null;
    });
    try {
      final detail = _rorCache[rKey] ??
          await _api.rorDetail(
            districtCode: d.code,
            tehsilCode: t.code,
            villageCode: v.code,
            khata: row.khata,
            uniqueCode: row.uniqueCode,
          );
      _rorCache[rKey] = detail;
      final file = await KhatauniPdf.saveOriginalKhataPdf(
        district: d,
        tehsil: t,
        village: v,
        fasli: _fasli,
        record: row,
        detail: detail,
      );
      if (mounted) setState(() => _lastSavedPdf = file);
      await openLocalFile(file.path);
    } catch (e) {
      if (mounted) setState(() => _error = 'मूल PDF नहीं बन सका: $e');
    } finally {
      if (mounted) setState(() => _busyPdfKey = null);
    }
  }

  void _openOfficialWebsite() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const PortalBrowserScreen(
          title: 'UP भूलेख (ओरिजिनल वेबसाइट)',
          url: 'https://upbhulekh.gov.in/',
        ),
      ),
    );
  }

  void _openVaadSearch() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const VaadScreen(initialMode: VaadApi.modeParty),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final screenH = MediaQuery.of(context).size.height;
    final maxH = (screenH * 0.88).clamp(520.0, 780.0);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 940, maxHeight: maxH),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [p.dialogTop, p.dialogBottom],
            ),
            border: Border.all(color: p.cardBorderTop.withOpacity(0.55)),
          ),
          child: Material(
            color: Colors.transparent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(11),
                        color: p.accent.withOpacity(0.16),
                      ),
                      child: Icon(Icons.manage_search_rounded, color: p.accent, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ग्लोबल खोज — जिला → तहसील → ग्राम → नाम',
                            style: TextStyle(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          Text(
                            'Hindi या English में नाम लिखें • खतौनी, गाटा, पूरा विवरण व PDF यहीं पॉप-अप में',
                            style: TextStyle(fontSize: 12, color: p.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _openOfficialWebsite,
                      icon: Icon(Icons.public_rounded, size: 15, color: p.accent),
                      label: Text(
                        'ओरिजिनल वेबसाइट',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.accent),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: p.textSecondary),
                      tooltip: 'बंद करें',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Cascade selector row: District -> Tehsil -> Village
                GlassCard(
                  radius: 16,
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final wide = constraints.maxWidth >= 680;
                          final fields = [
                            SelectField(
                              label: '1. जिला (District)',
                              valueText: _district == null
                                  ? 'जिला चुनें'
                                  : '${_district!.hindi} (${_district!.english})',
                              onTap: () async {
                                final picked = await showSearchablePicker<District>(
                                  context: context,
                                  title: 'जिला चुनें (Hindi / English)',
                                  items: BhulekhApi.districts,
                                  labelOf: (d) => '${d.hindi} (${d.english})',
                                );
                                if (picked != null) {
                                  setState(() => _district = picked);
                                  _api.prefetchTehsils(picked.code);
                                  await _loadTehsils(picked.code);
                                }
                              },
                            ),
                            SelectField(
                              label: '2. तहसील (Tehsil)',
                              valueText: _tehsil?.hindi ?? 'तहसील चुनें',
                              enabled: _tehsils.isNotEmpty,
                              onTap: () async {
                                final picked = await showSearchablePicker<Tehsil>(
                                  context: context,
                                  title: 'तहसील चुनें (Hindi / English)',
                                  items: _tehsils,
                                  labelOf: (t) => t.english.isEmpty
                                      ? t.hindi
                                      : '${t.hindi} (${t.english})',
                                );
                                if (picked != null && _district != null) {
                                  setState(() => _tehsil = picked);
                                  await _loadVillages(_district!.code, picked.code);
                                }
                              },
                            ),
                            SelectField(
                              label: '3. ग्राम (Village)',
                              valueText: _village == null
                                  ? 'ग्राम चुनें'
                                  : '${_village!.hindi} (${_village!.code})',
                              enabled: _villages.isNotEmpty,
                              onTap: () async {
                                final picked = await showSearchablePicker<Village>(
                                  context: context,
                                  title: 'ग्राम चुनें (Hindi / English)',
                                  items: _villages,
                                  labelOf: (v) =>
                                      '${v.hindi}${v.english.isEmpty ? '' : ' (${v.english})'}${v.pargana.isEmpty ? '' : ' • ${v.pargana}'}',
                                );
                                if (picked != null && _district != null) {
                                  setState(() {
                                    _village = picked;
                                    _villageOwners = [];
                                    _loadedOwnersVillageCode = '';
                                    _ownerHits = [];
                                    _directRecordHits = [];
                                    _hasSearched = false;
                                  });
                                  _api.prefetchOwners(_district!.code, picked.code);
                                  _api.currentFasli(picked.code, _district!.code).then((f) {
                                    if (mounted) setState(() => _fasli = f);
                                  });
                                  _saveRecent();
                                }
                              },
                            ),
                          ];

                          if (wide) {
                            return Row(
                              children: [
                                Expanded(child: fields[0]),
                                const SizedBox(width: 8),
                                Expanded(child: fields[1]),
                                const SizedBox(width: 8),
                                Expanded(child: fields[2]),
                              ],
                            );
                          }
                          return Column(
                            children: [
                              fields[0],
                              const SizedBox(height: 8),
                              fields[1],
                              const SizedBox(height: 8),
                              fields[2],
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _queryCtrl,
                              autofocus: true,
                              onSubmitted: (_) => _runSearch(),
                              decoration: InputDecoration(
                                isDense: true,
                                prefixIcon: Icon(Icons.search_rounded, color: p.accent),
                                labelText: 'नाम (उदा. Asgar Ali / असगर अली), गाटा या खाता संख्या',
                                suffixIcon: _queryCtrl.text.isEmpty
                                    ? null
                                    : IconButton(
                                        icon: const Icon(Icons.clear_rounded, size: 18),
                                        onPressed: () {
                                          _queryCtrl.clear();
                                          setState(() {});
                                        },
                                      ),
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            height: 46,
                            child: FilledButton.icon(
                              onPressed: (_searching || _loadingLocation) ? null : _runSearch,
                              icon: const Icon(Icons.person_search_rounded, size: 19),
                              label: const Text(
                                'खोजें',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_fasli.isNotEmpty || _loadedOwnersVillageCode.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 12,
                          children: [
                            if (_fasli.isNotEmpty)
                              Text(
                                'फसली वर्ष: $_fasli',
                                style: TextStyle(fontSize: 11.5, color: p.accent, fontWeight: FontWeight.w600),
                              ),
                            if (_loadedOwnersVillageCode == _village?.code && _villageOwners.isNotEmpty)
                              Text(
                                'ग्राम कैश: ${_villageOwners.length} खातेदार तैयार',
                                style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                if (_lastSavedPdf != null) ...[
                  const SizedBox(height: 8),
                  GlassCard(
                    radius: 12,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Icon(Icons.check_circle_rounded, color: p.accent, size: 17),
                        Text(
                          'PDF सेव हो गया: ${_lastSavedPdf!.uri.pathSegments.last}',
                          style: TextStyle(color: p.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                        TextButton.icon(
                          onPressed: () => openLocalFile(_lastSavedPdf!.path),
                          icon: const Icon(Icons.open_in_new_rounded, size: 15),
                          label: const Text('खोलें'),
                        ),
                        TextButton.icon(
                          onPressed: () => revealInFolder(_lastSavedPdf!.path),
                          icon: const Icon(Icons.folder_open_rounded, size: 15),
                          label: const Text('फ़ोल्डर दिखाएं'),
                        ),
                      ],
                    ),
                  ),
                ],

                if (_loadingLocation || _searching) ...[
                  const SizedBox(height: 10),
                  LoadingBanner(text: _statusText.isEmpty ? 'लोड हो रहा है...' : _statusText),
                ],

                if (_error != null) ...[
                  const SizedBox(height: 8),
                  ErrorBanner(message: _error!, onRetry: _runSearch),
                ],

                const SizedBox(height: 10),

                // Scrollable inline results
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!_hasSearched && !_searching)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 28),
                            child: Center(
                              child: Column(
                                children: [
                                  Icon(Icons.travel_explore_rounded,
                                      size: 46, color: p.accent.withOpacity(0.55)),
                                  const SizedBox(height: 10),
                                  Text(
                                    'ऊपर जिला → तहसील → ग्राम चुनकर किसी का भी नाम (Hindi या English) खोजें।',
                                    style: TextStyle(color: p.textSecondary, fontSize: 13.5),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'जैसे: "Asgar Ali", "Ram Kumar", "Mo Moosa", "असगर अली" या गाटा "551"',
                                    style: TextStyle(color: p.textSecondary.withOpacity(0.8), fontSize: 12),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),

                        // Matched Owners (expanded inline with full Khatauni/ROR/PDF)
                        if (_ownerHits.isNotEmpty) ...[
                          _sectionTitle(
                            p,
                            'खातेदार मिलान (${_ownerHits.length}) — क्लिक करते ही पूरा विवरण नीचे खुलेगा',
                            trailing: TextButton.icon(
                              onPressed: _openVaadSearch,
                              icon: const Icon(Icons.gavel_rounded, size: 15),
                              label: const Text('वाद (RCCMS) में भी खोजें'),
                            ),
                          ),
                          ..._ownerHits.take(40).map((hit) => _buildOwnerCard(p, hit.owner)),
                          if (_ownerHits.length > 40)
                            Padding(
                              padding: const EdgeInsets.only(top: 4, bottom: 8),
                              child: Text(
                                '... और ${_ownerHits.length - 40} परिणाम हैं। पिता का नाम जोड़कर और सटीक खोजें।',
                                style: TextStyle(color: p.textSecondary, fontSize: 12),
                              ),
                            ),
                        ],

                        // Direct Gata / Khata / Live Name hits
                        if (_directRecordHits.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          _sectionTitle(p, 'खतौनी रिकॉर्ड (${_directRecordHits.length})'),
                          ..._directRecordHits.map((r) => _buildRecordDetailBlock(p, r, showOwnerHeader: true)),
                        ],

                        // App-cached Registry hits
                        if (_registryHits.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _sectionTitle(p, 'ऐप कैश में मिली रजिस्ट्री (${_registryHits.length})'),
                          ..._registryHits.take(25).map(
                                (hit) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: GlassCard(
                                    radius: 14,
                                    padding: const EdgeInsets.all(12),
                                    child: SelectableText(
                                      hit.row.cells.where((c) => c.trim().isNotEmpty).join(' • '),
                                      style: TextStyle(color: p.textPrimary, fontSize: 12.5),
                                    ),
                                  ),
                                ),
                              ),
                        ],

                        if (_hasSearched &&
                            !_searching &&
                            _error == null &&
                            _ownerHits.isEmpty &&
                            _directRecordHits.isEmpty &&
                            _registryHits.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 28),
                            child: Center(
                              child: Column(
                                children: [
                                  Text(
                                    '"${_queryCtrl.text.trim()}" से कोई रिकॉर्ड नहीं मिला।',
                                    style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'नाम की स्पेलिंग बदलकर या सिर्फ पहला नाम डालकर कोशिश करें।',
                                    style: TextStyle(color: p.textSecondary, fontSize: 12.5),
                                  ),
                                  const SizedBox(height: 10),
                                  OutlinedButton.icon(
                                    onPressed: _openVaadSearch,
                                    icon: const Icon(Icons.gavel_rounded, size: 16),
                                    label: const Text('वाद पोर्टल (RCCMS) में खोजें'),
                                  ),
                                ],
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
        ),
      ),
    );
  }

  Widget _sectionTitle(GlassPalette p, String text, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.accent),
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _buildOwnerCard(GlassPalette p, Owner owner) {
    final key = _ownerKey(owner);
    final expanded = _expandedKeys.contains(key);
    final loading = _loadingOwnerKeys.contains(key);
    final rows = _ownerRowsCache[key];
    final err = _ownerErrors[key];

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        radius: 16,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () {
                if (expanded) {
                  setState(() => _expandedKeys.remove(key));
                } else {
                  _expandAndLoadOwner(owner);
                }
              },
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelectableText(
                          owner.name,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        if (owner.father.isNotEmpty)
                          Text(
                            'पिता/पति: ${owner.father}',
                            style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                          ),
                      ],
                    ),
                  ),
                  if (rows != null && rows.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: OutlinedButton.icon(
                        onPressed: _busyPdfKey == null ? () => _saveCombinedPdf(owner) : null,
                        icon: _busyPdfKey == 'all|$key'
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.picture_as_pdf_rounded,
                                size: 16, color: Color(0xFFEF5350)),
                        label: Text(
                          _busyPdfKey == 'all|$key' ? 'PDF...' : 'सभी खाते PDF',
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFEF5350)),
                        ),
                      ),
                    ),
                  Icon(
                    expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    color: p.accent,
                  ),
                ],
              ),
            ),
            if (expanded) ...[
              const SizedBox(height: 10),
              Divider(height: 1, color: p.cardBorderTop.withOpacity(0.35)),
              const SizedBox(height: 10),
              if (loading && rows == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 10),
                      Text('खतौनी, गाटा व पूरा विवरण लोड हो रहा है...'),
                    ],
                  ),
                )
              else if (err != null)
                ErrorBanner(message: err, onRetry: () => _expandAndLoadOwner(owner))
              else if (rows != null && rows.isEmpty)
                Text('कोई खाता/गाटा रिकॉर्ड नहीं मिला।', style: TextStyle(color: p.textSecondary))
              else if (rows != null) ...[
                Text(
                  'कुल ${rows.length} खाता/गाटा प्रविष्टियाँ:',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.accent),
                ),
                const SizedBox(height: 6),
                ...rows.map((r) => _buildRecordDetailBlock(p, r, showOwnerHeader: false)),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRecordDetailBlock(
    GlassPalette p,
    RecordRow r, {
    required bool showOwnerHeader,
  }) {
    final rKey = '${r.khata}|${r.uniqueCode}';
    final detail = _rorCache[rKey];
    final isPdfBusy = _busyPdfKey == 'orig|$rKey';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: p.bgMid.withOpacity(0.35),
        border: Border.all(color: p.cardBorderTop.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showOwnerHeader && (r.name != null || r.father != null))
                      SelectableText(
                        '${r.name ?? ''}${r.father != null ? ' / ${r.father}' : ''}',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                    SelectableText(
                      'खाता: ${r.khata}  •  गाटा/खसरा: ${r.khasra}  •  क्षेत्रफल: ${r.area} हे.',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      'यूनीक कोड: ${r.uniqueCode}',
                      style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _busyPdfKey == null ? () => _saveOriginalPdf(r) : null,
                icon: isPdfBusy
                    ? const SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.picture_as_pdf_rounded,
                        size: 15, color: Color(0xFFEF5350)),
                label: Text(
                  isPdfBusy ? 'बन रहा...' : 'मूल PDF',
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFEF5350)),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                icon: Icon(Icons.public_rounded, size: 18, color: p.accent),
                tooltip: 'ओरिजिनल वेबसाइट (upbhulekh.gov.in) पर खोलें',
                onPressed: _openOfficialWebsite,
              ),
            ],
          ),
          if (detail == null) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () => _loadRorForRecord(r),
              icon: const Icon(Icons.article_rounded, size: 15),
              label: const Text('पूरा ROR विवरण लोड करें'),
            ),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              'कुल क्षेत्रफल: ${detail.totalAreaHectare.toStringAsFixed(6)} हे. '
              '(लगभग ${AreaConverter.hectareToBigha(detail.totalAreaHectare).toStringAsFixed(3)} बीघा)'
              '${detail.revenuePayable.isNotEmpty ? " • भू-राजस्व: ₹${detail.revenuePayable}" : ""}',
              style: TextStyle(fontSize: 12, color: p.accent, fontWeight: FontWeight.w600),
            ),
            if (detail.landTypes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: SelectableText(
                  'श्रेणी: ${detail.landTypes.join(' | ')}',
                  style: TextStyle(fontSize: 12, color: p.textSecondary),
                ),
              ),
            if (detail.khasraDetails.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('सभी गाटा / खसरा (${detail.khasraDetails.length}):',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textPrimary)),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: detail.khasraDetails
                    .map(
                      (k) => SelectableText(
                        '• ${k.khasra} (${k.area} हे.${k.year.isEmpty ? '' : ', ${k.year}'})',
                        style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                      ),
                    )
                    .toList(),
              ),
            ],
            if (detail.owners.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('खातेदार / सह-खातेदार (${detail.owners.length}):',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textPrimary)),
              ...detail.owners.take(10).map(
                    (o) => SelectableText(
                      '• ${o.name} / ${o.father}'
                      '${o.address.isNotEmpty ? ' • ${o.address}' : ''}'
                      '${o.hissa.isNotEmpty ? ' • हिस्सा: ${o.hissa} हे.' : ''}'
                      '${o.share.isNotEmpty && o.share != '-' ? ' • अंश: ${o.share}' : ''}',
                      style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                    ),
                  ),
              if (detail.owners.length > 10)
                Text(
                  '... और ${detail.owners.length - 10} खातेदार (पूरा मूल PDF में देखें)',
                  style: TextStyle(fontSize: 11, color: p.accent),
                ),
            ],
            if (detail.chargeTexts.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('बंधक / भार (18.1):',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.accent)),
              ...detail.chargeTexts
                  .map((t) => SelectableText('• $t', style: TextStyle(fontSize: 11.5, color: p.textSecondary))),
            ],
            if (detail.pendingCaseTexts.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('विचाराधीन वाद (17):',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.accent)),
              ...detail.pendingCaseTexts
                  .map((t) => SelectableText('• $t', style: TextStyle(fontSize: 11.5, color: p.textSecondary))),
            ],
            if (detail.remarks.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('टिप्पणी / आदेश (${detail.remarks.length}):',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textPrimary)),
              ...detail.remarks.take(6).map(
                    (t) => SelectableText('• $t', style: TextStyle(fontSize: 11.5, color: p.textSecondary)),
                  ),
              if (detail.remarks.length > 6)
                Text(
                  '... और ${detail.remarks.length - 6} आदेश (पूरा मूल PDF में देखें)',
                  style: TextStyle(fontSize: 11, color: p.accent),
                ),
            ],
          ],
        ],
      ),
    );
  }
}
