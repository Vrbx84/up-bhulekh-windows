/// Global Pop-up Name Search Dialog for UP Bhulekh Windows.
///
/// Features:
///  - District -> Tehsil -> Village cascade (auto-restores & saves 'recent').
///  - Bilingual English (Roman) <-> Hindi (Devanagari) fuzzy matching ([HindiMatcher]).
///  - Inline full Khatauni + ROR details (auto-expands top match — no extra navigation).
///  - Total land summary (Hectare, Bigha, Biswa, Acre) deduplicated per khata+gata.
///  - Direct buttons: सभी खाते PDF, मूल PDF, Print, ओरिजिनल वेबसाइट (Print/PDF + clipboard copy),
///    नक्शा (pre-filled), वाद (pre-filled), रजिस्ट्री (pre-filled), मॉनिटर (alert snapshot),
///    Pin/Star favorite village & owner, Excel CSV Export (UTF-8 BOM).
///  - App data only (no external wiki/folder scan).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/api/vaad_api.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/screens/naksha_screen.dart';
import 'package:up_bhulekh_windows/screens/portal_browser_screen.dart';
import 'package:up_bhulekh_windows/screens/registry_screen.dart';
import 'package:up_bhulekh_windows/screens/vaad_screen.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/app_store.dart';
import 'package:up_bhulekh_windows/utils/csv_export.dart';
import 'package:up_bhulekh_windows/utils/hindi_matcher.dart';
import 'package:up_bhulekh_windows/utils/khatauni_pdf.dart';
import 'package:up_bhulekh_windows/utils/records_vault.dart';
import 'package:up_bhulekh_windows/utils/windows_files.dart';

Future<void> showGlobalSearchPopup(
  BuildContext context, {
  String initialQuery = '',
  District? initialDistrict,
  Tehsil? initialTehsil,
  Village? initialVillage,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) => GlobalSearchPopup(
      initialQuery: initialQuery,
      initialDistrict: initialDistrict,
      initialTehsil: initialTehsil,
      initialVillage: initialVillage,
    ),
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
  final District? initialDistrict;
  final Tehsil? initialTehsil;
  final Village? initialVillage;

  const GlobalSearchPopup({
    super.key,
    this.initialQuery = '',
    this.initialDistrict,
    this.initialTehsil,
    this.initialVillage,
  });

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

  Set<String> _favVillageIds = {};
  Set<String> _favOwnerIds = {};
  Set<String> _monitoredIds = {};

  bool _loadingLocation = false;
  bool _searching = false;
  String _statusText = '';
  String? _error;
  String? _infoToast;
  bool _hasSearched = false;
  String? _busyKey;
  File? _lastSavedFile;

  @override
  void initState() {
    super.initState();
    _queryCtrl = TextEditingController(text: widget.initialQuery);
    _loadPins();
    _bootstrapLocation();
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  String _ownerKey(Owner o) => '${o.name}\u0001${o.father}';
  String _favVillageId(District d, Tehsil t, Village v) => '${d.code}|${t.code}|${v.code}';
  String _favOwnerId(Village v, Owner o) => '${v.code}|${o.name}|${o.father}';
  String _monitorId(Village v, RecordRow r) => '${v.code}|${r.khata}|${r.uniqueCode}';

  bool _isNumericQuery(String q) =>
      RegExp(r'^[0-9\u0966-\u096F]+[क-हa-zA-Zमि]*$').hasMatch(q.trim());

  Future<void> _loadPins() async {
    final fv = await AppStore.loadFavoriteVillages();
    final fo = await AppStore.loadFavoriteOwners();
    final mk = await AppStore.loadMonitored();
    if (!mounted) return;
    setState(() {
      _favVillageIds = fv.map((e) => e.id).toSet();
      _favOwnerIds = fo.map((e) => e.id).toSet();
      _monitoredIds = mk.map((e) => e.id).toSet();
    });
  }

  Future<void> _bootstrapLocation() async {
    if (widget.initialDistrict != null &&
        widget.initialTehsil != null &&
        widget.initialVillage != null) {
      final d = widget.initialDistrict!;
      final t = widget.initialTehsil!;
      final v = widget.initialVillage!;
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

    // Keep District / Tehsil / Village blank by default unless opened from a pin/monitor jump.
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
            if (HindiMatcher.matches(query, row.cells.join(' '))) {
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
      _infoToast = null;
      _hasSearched = true;
      _ownerHits = [];
      _directRecordHits = [];
      _expandedKeys.clear();
      _statusText = 'खोजा जा रहा है...';
    });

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
        for (final r in combined.take(3)) {
          _loadRorForRecord(r);
        }
        return;
      }

      if (_loadedOwnersVillageCode != v.code || _villageOwners.isEmpty) {
        if (mounted) setState(() => _statusText = '${v.hindi} के सभी खातेदार लोड हो रहे हैं...');
        _villageOwners = await _api.allOwners(d.code, v.code);
        _loadedOwnersVillageCode = v.code;
      }

      if (mounted) setState(() => _statusText = 'नाम मिलान हो रहा है (Hindi + English)...');
      final scored = <_OwnerMatch>[];
      for (final o in _villageOwners) {
        final score = HindiMatcher.matchScore(query, o.name, secondary: o.father);
        if (score > 0) scored.add(_OwnerMatch(o, score));
      }
      scored.sort((a, b) => b.score.compareTo(a.score));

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
      if (scored.isNotEmpty) {
        _expandAndLoadOwner(scored.first.owner);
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
      if (mounted) setState(() => _ownerRowsCache[key] = rows);
      final fetched = <String>{};
      for (final r in rows) {
        final rKey = '${r.khata}|${r.uniqueCode}';
        if (!fetched.add(rKey) || _rorCache.containsKey(rKey)) continue;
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
    } catch (e) {
      if (mounted) setState(() => _ownerErrors[key] = 'विवरण लोड नहीं हुआ: $e');
    } finally {
      if (mounted) setState(() => _loadingOwnerKeys.remove(key));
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

  double _totalAreaForRows(List<RecordRow> rows) {
    final seen = <String>{};
    double sum = 0;
    for (final r in rows) {
      if (seen.add('${r.khata}|${r.khasra}|${r.uniqueCode}')) {
        sum += double.tryParse(r.area.trim()) ?? 0;
      }
    }
    return sum;
  }

  Future<void> _togglePinVillage() async {
    final d = _district;
    final t = _tehsil;
    final v = _village;
    if (d == null || t == null || v == null) return;
    final item = FavoriteVillage(district: d, tehsil: t, village: v);
    final added = await AppStore.toggleFavoriteVillage(item);
    await _loadPins();
    if (!mounted) return;
    setState(() => _infoToast = added ? 'ग्राम "${v.hindi}" पिन हो गया ⭐' : 'ग्राम पिन हटा दिया गया।');
  }

  Future<void> _togglePinOwner(Owner owner) async {
    final d = _district;
    final t = _tehsil;
    final v = _village;
    if (d == null || t == null || v == null) return;
    final added = await AppStore.toggleFavoriteOwner(
      FavoriteOwner(
        district: d,
        tehsil: t,
        village: v,
        name: owner.name,
        father: owner.father,
      ),
    );
    await _loadPins();
    if (!mounted) return;
    setState(() => _infoToast = added ? '"${owner.name}" पिन हो गया ⭐' : 'खातेदार पिन हटा दिया गया।');
  }

  Future<void> _toggleMonitorRecord(RecordRow r, {String ownerLabel = ''}) async {
    final d = _district;
    final t = _tehsil;
    final v = _village;
    if (d == null || t == null || v == null) return;
    final id = _monitorId(v, r);
    if (_monitoredIds.contains(id)) {
      await AppStore.removeMonitored(id);
      await _loadPins();
      if (mounted) setState(() => _infoToast = 'खाता ${r.khata} मॉनिटर से हटाया गया।');
      return;
    }
    final rKey = '${r.khata}|${r.uniqueCode}';
    final detail = _rorCache[rKey] ??
        await _api.rorDetail(
          districtCode: d.code,
          tehsilCode: t.code,
          villageCode: v.code,
          khata: r.khata,
          uniqueCode: r.uniqueCode,
        );
    _rorCache[rKey] = detail;
    await AppStore.addOrUpdateMonitored(
      district: d,
      tehsil: t,
      village: v,
      khata: r.khata,
      uniqueCode: r.uniqueCode,
      ownerLabel: ownerLabel.isNotEmpty ? ownerLabel : (r.name ?? ''),
      detail: detail,
    );
    await _loadPins();
    if (mounted) setState(() => _infoToast = 'खाता ${r.khata} बदलाव अलर्ट मॉनिटर में जुड़ गया 🔔');
  }

  Future<void> _exportVillageOwnersCsv() async {
    final d = _district;
    final t = _tehsil;
    final v = _village;
    if (d == null || t == null || v == null) {
      setState(() => _error = 'Export के लिए पहले जिला, तहसील और ग्राम चुनें।');
      return;
    }
    setState(() {
      _busyKey = 'csv_village';
      _error = null;
    });
    try {
      if (_loadedOwnersVillageCode != v.code || _villageOwners.isEmpty) {
        _villageOwners = await _api.allOwners(d.code, v.code);
        _loadedOwnersVillageCode = v.code;
      }
      final file = await CsvExport.saveOwnersCsv(
        district: d,
        tehsil: t,
        village: v,
        owners: _villageOwners,
      );
      if (mounted) {
        setState(() {
          _lastSavedFile = file;
          _infoToast = 'पूरे ग्राम की Excel CSV तैयार (${_villageOwners.length} खातेदार)!';
        });
      }
      await openLocalFile(file.path);
    } catch (e) {
      if (mounted) setState(() => _error = 'CSV Export नहीं हुआ: $e');
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  Future<void> _exportOwnerCsv(Owner owner) async {
    final d = _district;
    final t = _tehsil;
    final v = _village;
    final key = _ownerKey(owner);
    final rows = _ownerRowsCache[key];
    if (d == null || t == null || v == null || rows == null || rows.isEmpty) return;
    setState(() {
      _busyKey = 'csv|$key';
      _error = null;
    });
    try {
      final file = await CsvExport.saveOwnerDetailsCsv(
        district: d,
        tehsil: t,
        village: v,
        fasli: _fasli,
        ownerName: owner.name,
        records: rows,
        details: _rorCache,
      );
      if (mounted) {
        setState(() {
          _lastSavedFile = file;
          _infoToast = '${owner.name} की Excel CSV सेव हुई!';
        });
      }
      await openLocalFile(file.path);
    } catch (e) {
      if (mounted) setState(() => _error = 'CSV Export त्रुटि: $e');
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  Future<void> _saveCombinedPdf(Owner owner) async {
    final d = _district;
    final t = _tehsil;
    final v = _village;
    final key = _ownerKey(owner);
    final rows = _ownerRowsCache[key];
    if (d == null || t == null || v == null || rows == null || rows.isEmpty) return;
    setState(() {
      _busyKey = 'all|$key';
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
      if (mounted) setState(() => _lastSavedFile = file);
      await openLocalFile(file.path);
    } catch (e) {
      if (mounted) setState(() => _error = 'PDF नहीं बन सका: $e');
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  Future<void> _saveOriginalPdf(RecordRow row, {bool forPrint = false}) async {
    final d = _district;
    final t = _tehsil;
    final v = _village;
    if (d == null || t == null || v == null) return;
    final rKey = '${row.khata}|${row.uniqueCode}';
    setState(() {
      _busyKey = '${forPrint ? "prt" : "orig"}|$rKey';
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
      if (mounted) {
        setState(() {
          _lastSavedFile = file;
          _infoToast = forPrint
              ? 'PDF खुल गया — सीधे Ctrl+P दबाकर प्रिंट करें!'
              : 'मूल प्रारूप PDF सेव हुआ (लाइव सरकारी डेटा)।';
        });
      }
      await openLocalFile(file.path);
    } catch (e) {
      if (mounted) setState(() => _error = 'मूल PDF नहीं बन सका: $e');
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  Future<void> _openOfficialWebsite({RecordRow? record}) async {
    final parts = <String>[];
    if (_district != null) parts.add(_district!.hindi);
    if (_tehsil != null) parts.add(_tehsil!.hindi);
    if (_village != null) parts.add(_village!.hindi);
    if (record != null) {
      parts.add('खाता ${record.khata}');
      parts.add('गाटा ${record.khasra}');
      await Clipboard.setData(ClipboardData(text: record.khata));
    }
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PortalBrowserScreen(
          title: 'UP भूलेख — ओरिजिनल वेबसाइट (Print/PDF)',
          url: 'https://upbhulekh.gov.in/',
          hintBanner: parts.isEmpty
              ? 'ओरिजिनल पोर्टल पर खोलकर प्रिंटर आइकन या Ctrl+P से ओरिजिनल PDF सेव करें।'
              : '${parts.join(" • ")}${record != null ? " (खाता संख्या कॉपी हो गई)" : ""} — ऊपर प्रिंटर आइकन या Ctrl+P से ओरिजिनल PDF सेव करें।',
        ),
      ),
    );
  }

  void _openNaksha(String gata) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NakshaScreen(
          initialDistrictName: _district?.hindi,
          initialTehsilName: _tehsil?.hindi,
          initialVillageName: _village?.hindi,
          initialGata: gata,
        ),
      ),
    );
  }

  void _openVaadGata(String gata) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VaadScreen(
          initialMode: VaadApi.modeGata,
          initialDistrictName: _district?.hindi,
          initialTehsilName: _tehsil?.hindi,
          initialParganaName: _village?.pargana,
          initialVillageName: _village?.hindi,
          initialGata: gata,
        ),
      ),
    );
  }

  void _openVaadParty(String name) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VaadScreen(
          initialMode: VaadApi.modeParty,
          initialPartyName: name,
        ),
      ),
    );
  }

  void _openRegistry() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RegistryScreen(initialDistrict: _district),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final screenH = MediaQuery.of(context).size.height;
    final maxH = (screenH * 0.90).clamp(540.0, 820.0);
    final isCurrentVillagePinned = _district != null &&
        _tehsil != null &&
        _village != null &&
        _favVillageIds.contains(_favVillageId(_district!, _tehsil!, _village!));

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 980, maxHeight: maxH),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [p.dialogTop, p.dialogBottom],
            ),
            border: Border.all(color: p.cardBorderTop.withValues(alpha: 0.55)),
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
                        color: p.accent.withValues(alpha: 0.16),
                      ),
                      child: Icon(Icons.manage_search_rounded, color: p.accent, size: 22),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ग्लोबल खोज (Ctrl+K) — जिला → तहसील → ग्राम → नाम',
                            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: p.textPrimary),
                          ),
                          Text(
                            'Hindi/English मैच • पूरा ROR विवरण • नक्शा, वाद, रजिस्ट्री, मॉनिटर, Excel व PDF',
                            style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    if (_district != null)
                      IconButton(
                        icon: Icon(Icons.description_rounded, color: p.accent, size: 19),
                        tooltip: 'रजिस्ट्री (${_district!.hindi}) खोलें',
                        onPressed: _openRegistry,
                      ),
                    OutlinedButton.icon(
                      onPressed: () => _openOfficialWebsite(),
                      icon: Icon(Icons.public_rounded, size: 15, color: p.accent),
                      label: Text(
                        'ओरिजिनल वेबसाइट',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.accent),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: p.textSecondary),
                      tooltip: 'बंद करें (Esc)',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Location Cascade + Search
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
                                  labelOf: (t) => t.english.isEmpty ? t.hindi : '${t.hindi} (${t.english})',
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
                              label: const Text('खोजें', style: TextStyle(fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (_fasli.isNotEmpty)
                            Text('फसली: $_fasli',
                                style: TextStyle(fontSize: 11.5, color: p.accent, fontWeight: FontWeight.w600)),
                          if (_loadedOwnersVillageCode == _village?.code && _villageOwners.isNotEmpty)
                            Text('कैश: ${_villageOwners.length} खातेदार (ऑफ़लाइन तैयार)',
                                style: TextStyle(fontSize: 11.5, color: p.textSecondary)),
                          if (_village != null) ...[
                            TextButton.icon(
                              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                              onPressed: _togglePinVillage,
                              icon: Icon(
                                isCurrentVillagePinned ? Icons.star_rounded : Icons.star_border_rounded,
                                size: 16,
                                color: p.accent,
                              ),
                              label: Text(
                                isCurrentVillagePinned ? 'पिन किया हुआ' : 'ग्राम पिन करें',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                            TextButton.icon(
                              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                              onPressed: _busyKey == null ? _exportVillageOwnersCsv : null,
                              icon: const Icon(Icons.table_chart_rounded, size: 15),
                              label: Text(
                                _busyKey == 'csv_village' ? 'Export हो रहा...' : 'ग्राम Excel/CSV',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                if (_infoToast != null || _lastSavedFile != null) ...[
                  const SizedBox(height: 8),
                  GlassCard(
                    radius: 12,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    child: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Icon(Icons.check_circle_rounded, color: p.accent, size: 16),
                        Text(
                          _infoToast ?? 'फ़ाइल सेव हो गई: ${_lastSavedFile!.uri.pathSegments.last}',
                          style: TextStyle(color: p.textPrimary, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                        if (_lastSavedFile != null) ...[
                          TextButton.icon(
                            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                            onPressed: () => openLocalFile(_lastSavedFile!.path),
                            icon: const Icon(Icons.open_in_new_rounded, size: 14),
                            label: const Text('खोलें', style: TextStyle(fontSize: 12)),
                          ),
                          TextButton.icon(
                            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                            onPressed: () => revealInFolder(_lastSavedFile!.path),
                            icon: const Icon(Icons.folder_open_rounded, size: 14),
                            label: const Text('फ़ोल्डर', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                if (_loadingLocation || _searching) ...[
                  const SizedBox(height: 8),
                  LoadingBanner(text: _statusText.isEmpty ? 'लोड हो रहा है...' : _statusText),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  ErrorBanner(message: _error!, onRetry: _runSearch),
                ],

                const SizedBox(height: 8),

                // Scrollable results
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
                                      size: 46, color: p.accent.withValues(alpha: 0.55)),
                                  const SizedBox(height: 10),
                                  Text(
                                    'जिला → तहसील → ग्राम चुनकर Hindi या English में नाम / गाटा / खाता खोजें।',
                                    style: TextStyle(color: p.textSecondary, fontSize: 13.5),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'उदाहरण: "Asgar Ali", "Mo Moosa", "असगर अली", या गाटा "551" • शॉर्टकट: Ctrl+K',
                                    style: TextStyle(color: p.textSecondary.withValues(alpha: 0.8), fontSize: 12),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (_ownerHits.isNotEmpty) ...[
                          _sectionTitle(
                            p,
                            'खातेदार मिलान (${_ownerHits.length})',
                            trailing: TextButton.icon(
                              onPressed: () => _openVaadParty(_queryCtrl.text.trim()),
                              icon: const Icon(Icons.gavel_rounded, size: 15),
                              label: const Text('वाद (RCCMS) में नाम खोजें'),
                            ),
                          ),
                          ..._ownerHits.take(40).map((hit) => _buildOwnerCard(p, hit.owner)),
                        ],
                        if (_directRecordHits.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          _sectionTitle(p, 'खतौनी रिकॉर्ड (${_directRecordHits.length})'),
                          ..._directRecordHits.map((r) => _buildRecordBlock(p, r, showOwnerHeader: true)),
                        ],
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
                                  Text('"${_queryCtrl.text.trim()}" से कोई रिकॉर्ड नहीं मिला।',
                                      style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600)),
                                  const SizedBox(height: 8),
                                  OutlinedButton.icon(
                                    onPressed: () => _openVaadParty(_queryCtrl.text.trim()),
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
            child: Text(text, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.accent)),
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
    final pinned = _village != null && _favOwnerIds.contains(_favOwnerId(_village!, owner));
    final totalHa = rows != null ? _totalAreaForRows(rows) : 0.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        radius: 16,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => expanded ? setState(() => _expandedKeys.remove(key)) : _expandAndLoadOwner(owner),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelectableText(
                          owner.name,
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.textPrimary),
                        ),
                        if (owner.father.isNotEmpty)
                          Text('पिता/पति: ${owner.father}', style: TextStyle(fontSize: 12.5, color: p.textSecondary)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      pinned ? Icons.star_rounded : Icons.star_border_rounded,
                      color: p.accent,
                      size: 20,
                    ),
                    tooltip: pinned ? 'पिन हटाएं' : 'खातेदार पिन करें',
                    onPressed: () => _togglePinOwner(owner),
                  ),
                  Icon(expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: p.accent),
                ],
              ),
            ),
            if (rows != null && rows.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: p.accent.withValues(alpha: 0.11),
                  border: Border.all(color: p.accent.withValues(alpha: 0.3)),
                ),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'कुल भूमि (${rows.length} प्रविष्टियाँ): ${totalHa.toStringAsFixed(6)} हे. • '
                      '${AreaConverter.hectareToBigha(totalHa).toStringAsFixed(3)} बीघा • '
                      '${AreaConverter.hectareToBiswa(totalHa).toStringAsFixed(2)} बिस्वा • '
                      '${AreaConverter.hectareToAcre(totalHa).toStringAsFixed(3)} एकड़',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textPrimary),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                      onPressed: _busyKey == null ? () => _saveCombinedPdf(owner) : null,
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 15, color: Color(0xFFEF5350)),
                      label: Text(
                        _busyKey == 'all|$key' ? 'PDF...' : 'सभी खाते PDF',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFFEF5350)),
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                      onPressed: _busyKey == null ? () => _exportOwnerCsv(owner) : null,
                      icon: const Icon(Icons.table_chart_rounded, size: 15),
                      label: Text(
                        _busyKey == 'csv|$key' ? 'CSV...' : 'Excel/CSV',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                      onPressed: () => _openVaadParty(owner.name),
                      icon: const Icon(Icons.gavel_rounded, size: 14),
                      label: const Text('नाम से वाद', style: TextStyle(fontSize: 11.5)),
                    ),
                  ],
                ),
              ),
            ],
            if (expanded) ...[
              const SizedBox(height: 10),
              if (loading && rows == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                      SizedBox(width: 10),
                      Text('खतौनी, गाटा व पूरा विवरण लोड हो रहा है...'),
                    ],
                  ),
                )
              else if (err != null)
                ErrorBanner(message: err, onRetry: () => _expandAndLoadOwner(owner))
              else if (rows != null && rows.isEmpty)
                Text('कोई खाता/गाटा रिकॉर्ड नहीं मिला।', style: TextStyle(color: p.textSecondary))
              else if (rows != null)
                ...rows.map((r) => _buildRecordBlock(p, r, showOwnerHeader: false, ownerLabel: owner.name)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRecordBlock(
    GlassPalette p,
    RecordRow r, {
    required bool showOwnerHeader,
    String ownerLabel = '',
  }) {
    final rKey = '${r.khata}|${r.uniqueCode}';
    final detail = _rorCache[rKey];
    final monitored = _village != null && _monitoredIds.contains(_monitorId(_village!, r));

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: p.bgMid.withValues(alpha: 0.35),
        border: Border.all(color: p.cardBorderTop.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showOwnerHeader && (r.name != null || r.father != null))
            SelectableText(
              '${r.name ?? ''}${r.father != null ? ' / ${r.father}' : ''}',
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.textPrimary),
            ),
          SelectableText(
            'खाता: ${r.khata}  •  गाटा/खसरा: ${r.khasra}  •  क्षेत्रफल: ${r.area} हे.  •  यूनीक: ${r.uniqueCode}',
            style: TextStyle(fontSize: 13.2, fontWeight: FontWeight.w700, color: p.textPrimary),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: _busyKey == null ? () => _saveOriginalPdf(r) : null,
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 14, color: Color(0xFFEF5350)),
                label: Text(
                  _busyKey == 'orig|$rKey' ? 'PDF...' : 'मूल PDF',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFFEF5350)),
                ),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: _busyKey == null ? () => _saveOriginalPdf(r, forPrint: true) : null,
                icon: const Icon(Icons.print_rounded, size: 14),
                label: const Text('प्रिंट', style: TextStyle(fontSize: 11.5)),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: () => _openOfficialWebsite(record: r),
                icon: Icon(Icons.public_rounded, size: 14, color: p.accent),
                label: Text('ओरिजिनल पोर्टल', style: TextStyle(fontSize: 11.5, color: p.accent)),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: () => _openNaksha(r.khasra),
                icon: const Icon(Icons.map_rounded, size: 14),
                label: const Text('नक्शा देखें', style: TextStyle(fontSize: 11.5)),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: () => _openVaadGata(r.khasra),
                icon: const Icon(Icons.gavel_rounded, size: 14),
                label: const Text('गाटा वाद', style: TextStyle(fontSize: 11.5)),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: () async {
                  await RecordsVault.add(
                    category: 'khatauni',
                    title: 'खाता ${r.khata} / गाटा ${r.khasra} (${_village?.hindi ?? ''})',
                    subtitle: '${_district?.hindi ?? ''} / ${_tehsil?.hindi ?? ''} • $ownerLabel',
                    details: detail != null
                        ? 'कुल रकबा: ${detail.totalAreaHectare.toStringAsFixed(6)} हे. • खातेदार: ${detail.owners.length} • आदेश: ${detail.remarks.length}'
                        : 'रकबा: ${r.area} हे. • यूनीक कोड: ${r.uniqueCode}',
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('खतौनी रिकॉर्ड वॉल्ट में सेव हुआ।')),
                    );
                  }
                },
                icon: Icon(Icons.bookmark_add_rounded, size: 14, color: p.accent),
                label: Text('वॉल्ट', style: TextStyle(fontSize: 11.5, color: p.accent)),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                onPressed: () => _toggleMonitorRecord(r, ownerLabel: ownerLabel),
                icon: Icon(
                  monitored ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
                  size: 14,
                  color: monitored ? const Color(0xFFFFB74D) : p.textSecondary,
                ),
                label: Text(
                  monitored ? 'मॉनिटर चालू' : 'मॉनिटर',
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
            ],
          ),
          if (detail == null) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              onPressed: () => _loadRorForRecord(r),
              icon: const Icon(Icons.article_rounded, size: 14),
              label: const Text('पूरा ROR विवरण लोड करें', style: TextStyle(fontSize: 12)),
            ),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              'खाता कुल: ${detail.totalAreaHectare.toStringAsFixed(6)} हे. '
              '(${AreaConverter.hectareToBigha(detail.totalAreaHectare).toStringAsFixed(3)} बीघा)'
              '${detail.revenuePayable.isNotEmpty ? " • भू-राजस्व: ₹${detail.revenuePayable}" : ""}',
              style: TextStyle(fontSize: 12, color: p.accent, fontWeight: FontWeight.w600),
            ),
            if (detail.landTypes.isNotEmpty)
              SelectableText('श्रेणी: ${detail.landTypes.join(' | ')}',
                  style: TextStyle(fontSize: 11.8, color: p.textSecondary)),
            if (detail.khasraDetails.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text('गाटा / खसरा (${detail.khasraDetails.length}):',
                  style: TextStyle(fontSize: 11.8, fontWeight: FontWeight.w700, color: p.textPrimary)),
              Wrap(
                spacing: 8,
                runSpacing: 3,
                children: detail.khasraDetails
                    .map((k) => SelectableText(
                          '• ${k.khasra} (${k.area} हे.${k.year.isEmpty ? '' : ', ${k.year}'})',
                          style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                        ))
                    .toList(),
              ),
            ],
            if (detail.owners.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text('सह-खातेदार (${detail.owners.length}):',
                  style: TextStyle(fontSize: 11.8, fontWeight: FontWeight.w700, color: p.textPrimary)),
              ...detail.owners.take(10).map((o) => SelectableText(
                    '• ${o.name} / ${o.father}'
                    '${o.address.isNotEmpty ? ' • ${o.address}' : ''}'
                    '${o.hissa.isNotEmpty ? ' • हिस्सा: ${o.hissa} हे.' : ''}'
                    '${o.share.isNotEmpty && o.share != '-' ? ' • अंश: ${o.share}' : ''}',
                    style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                  )),
              if (detail.owners.length > 10)
                Text('... और ${detail.owners.length - 10} खातेदार (मूल PDF में देखें)',
                    style: TextStyle(fontSize: 11, color: p.accent)),
            ],
            if (detail.chargeTexts.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text('बंधक / भार (18.1):',
                  style: TextStyle(fontSize: 11.8, fontWeight: FontWeight.w700, color: p.accent)),
              ...detail.chargeTexts.map((t) =>
                  SelectableText('• $t', style: TextStyle(fontSize: 11.5, color: p.textSecondary))),
            ],
            if (detail.pendingCaseTexts.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text('विचाराधीन वाद (17):',
                  style: TextStyle(fontSize: 11.8, fontWeight: FontWeight.w700, color: p.accent)),
              ...detail.pendingCaseTexts.map((t) =>
                  SelectableText('• $t', style: TextStyle(fontSize: 11.5, color: p.textSecondary))),
            ],
            if (detail.remarks.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text('टिप्पणी / आदेश (${detail.remarks.length}):',
                  style: TextStyle(fontSize: 11.8, fontWeight: FontWeight.w700, color: p.textPrimary)),
              ...detail.remarks.take(6).map((t) =>
                  SelectableText('• $t', style: TextStyle(fontSize: 11.5, color: p.textSecondary))),
              if (detail.remarks.length > 6)
                Text('... और ${detail.remarks.length - 6} आदेश (मूल PDF में देखें)',
                    style: TextStyle(fontSize: 11, color: p.accent)),
            ],
          ],
        ],
      ),
    );
  }
}
