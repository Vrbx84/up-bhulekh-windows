/// Real UP Bhulekh Khatauni Screen — full 1:1 phone-app flow on Windows.
/// - Click any owner name -> opens instant glass popup with red "PDF डाउनलोड" (all khatas)
///   and each record row with its own "मूल PDF" button (official landscape format).
/// - Click any record row -> opens instant ROR detail glass popup with "मूल PDF" + "खोलें".
/// - Real Hindi-safe PDF generation via Canvas/DirectWrite + pure-Dart `pdf` package.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/hindi_matcher.dart';
import 'package:up_bhulekh_windows/utils/khatauni_pdf.dart';
import 'package:up_bhulekh_windows/utils/records_vault.dart';
import 'package:up_bhulekh_windows/utils/windows_files.dart';

class KhatauniScreen extends StatefulWidget {
  final bool openRecent;
  const KhatauniScreen({super.key, this.openRecent = false});

  @override
  State<KhatauniScreen> createState() => _KhatauniScreenState();
}

class _KhatauniScreenState extends State<KhatauniScreen> {
  final BhulekhApi _api = BhulekhApi.instance;
  final TextEditingController _queryCtrl = TextEditingController();
  final TextEditingController _ownerFilterCtrl = TextEditingController();

  List<Tehsil> _tehsils = [];
  List<Village> _villages = [];
  District? _district;
  Tehsil? _tehsil;
  Village? _village;
  String _fasli = '';

  // 0=gata, 1=khata, 2=name, 3=all owners
  int _mode = 0;

  List<RecordRow> _records = [];
  List<Owner> _owners = [];
  Set<String> _openedOwners = {};

  bool _loading = false;
  String _loadingText = 'लोड हो रहा है...';
  String? _error;
  bool _searched = false;

  @override
  void initState() {
    super.initState();
    if (widget.openRecent) {
      _loadRecent();
    }
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    _ownerFilterCtrl.dispose();
    super.dispose();
  }

  void _showSavedSnack(File file, String label) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 7),
        content: Text('$label सेव हुआ: ${file.path}'),
        action: SnackBarAction(
          label: 'खोलें (Open)',
          onPressed: () => openLocalFile(file.path),
        ),
      ),
    );
  }

  Future<void> _loadRecent() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('recent');
      if (raw == null) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final d = District.fromJson(Map<String, dynamic>.from(map['district'] as Map));
      final t = Tehsil.fromJson(Map<String, dynamic>.from(map['tehsil'] as Map));
      final v = Village.fromJson(Map<String, dynamic>.from(map['village'] as Map));
      setState(() {
        _district = d;
        _tehsil = t;
        _village = v;
      });
      await _loadOpenedOwners(v.code);
      _api.currentFasli(v.code, d.code).then((f) {
        if (mounted) setState(() => _fasli = f);
      });
      _loadTehsils(d.code, keepSelection: true);
      _loadVillages(d.code, t.code, keepSelection: true);
    } catch (_) {}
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

  Future<void> _loadOpenedOwners(String villageCode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList('opened_$villageCode') ?? const [];
      if (mounted) setState(() => _openedOwners = list.toSet());
    } catch (_) {}
  }

  Future<void> _markOwnerOpened(Owner owner) async {
    final v = _village;
    if (v == null) return;
    final key = '${owner.name}\u0001${owner.father}';
    setState(() => _openedOwners.add(key));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('opened_${v.code}', _openedOwners.toList());
    } catch (_) {}
  }

  Future<void> _loadTehsils(String districtCode, {bool keepSelection = false}) async {
    setState(() {
      _loading = true;
      _loadingText = 'तहसील सूची लोड हो रही है...';
      _error = null;
    });
    try {
      final list = await _api.tehsils(districtCode);
      if (!mounted) return;
      setState(() {
        _tehsils = list;
        if (!keepSelection) {
          _tehsil = null;
          _village = null;
          _villages = [];
          _records = [];
          _owners = [];
          _fasli = '';
          _searched = false;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'तहसील सूची लोड नहीं हुई: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadVillages(
    String districtCode,
    String tehsilCode, {
    bool keepSelection = false,
  }) async {
    setState(() {
      _loading = true;
      _loadingText = 'ग्राम सूची लोड हो रही है...';
      _error = null;
    });
    try {
      final list = await _api.villages(districtCode, tehsilCode);
      if (!mounted) return;
      setState(() {
        _villages = list;
        if (!keepSelection) {
          _village = null;
          _records = [];
          _owners = [];
          _fasli = '';
          _searched = false;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'ग्राम सूची लोड नहीं हुई: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _search() async {
    final d = _district;
    final t = _tehsil;
    final v = _village;
    if (d == null || t == null || v == null) {
      setState(() => _error = 'कृपया जिला, तहसील और ग्राम चुनें।');
      return;
    }
    final q = _queryCtrl.text.trim();
    if (_mode != 3 && q.isEmpty) {
      setState(() => _error = 'कृपया खोजने के लिए संख्या या नाम डालें।');
      return;
    }
    setState(() {
      _loading = true;
      _loadingText = _mode == 3
          ? 'पूरे ग्राम के खातेदार लोड हो रहे हैं...'
          : 'खतौनी रिकॉर्ड खोजा जा रहा है...';
      _error = null;
      _records = [];
      _owners = [];
      _searched = true;
    });
    try {
      if (_mode == 0) {
        final rows = await _api.searchByGata(d.code, v.code, q);
        if (mounted) setState(() => _records = rows);
      } else if (_mode == 1) {
        final rows = await _api.searchByKhata(d.code, v.code, q);
        if (mounted) setState(() => _records = rows);
      } else if (_mode == 2) {
        final rows = await _api.searchByName(d.code, v.code, q);
        if (mounted) setState(() => _records = rows);
      } else {
        final list = await _api.allOwners(d.code, v.code);
        if (mounted) setState(() => _owners = list);
      }
      _saveRecent();
    } catch (e) {
      if (mounted) setState(() => _error = 'डेटा नहीं मिला: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Opens Owner Glass Popup immediately (matches phone ModalBottomSheet!).
  void _openOwnerPopup(Owner owner) {
    final d = _district;
    final t = _tehsil;
    final v = _village;
    if (d == null || t == null || v == null) return;
    _markOwnerOpened(owner);
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => _OwnerSheetDialog(
        api: _api,
        district: d,
        tehsil: t,
        village: v,
        fasli: _fasli,
        owner: owner,
        onPdfSaved: (file, label) => _showSavedSnack(file, label),
        onOpenRecordRor: (record) {
          Navigator.of(ctx).pop();
          _openRorPopup(record, owner: owner);
        },
      ),
    );
  }

  /// Opens ROR Detail Glass Popup immediately with spinner while loading!
  void _openRorPopup(RecordRow record, {Owner? owner}) {
    final d = _district;
    final t = _tehsil;
    final v = _village;
    if (d == null || t == null || v == null) return;
    if (owner != null) _markOwnerOpened(owner);
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => _RorPopupDialog(
        api: _api,
        district: d,
        tehsil: t,
        village: v,
        fasli: _fasli,
        record: record,
        onPdfSaved: (file, label) => _showSavedSnack(file, label),
      ),
    );
  }

  Future<void> _downloadOriginalForRow(RecordRow row) async {
    final d = _district;
    final t = _tehsil;
    final v = _village;
    if (d == null || t == null || v == null) return;
    setState(() {
      _loading = true;
      _loadingText = 'खाता ${row.khata} का मूल PDF बन रहा है...';
      _error = null;
    });
    try {
      final detail = await _api.rorDetail(
        districtCode: d.code,
        tehsilCode: t.code,
        villageCode: v.code,
        khata: row.khata,
        uniqueCode: row.uniqueCode,
      );
      final file = await KhatauniPdf.saveOriginalKhataPdf(
        district: d,
        tehsil: t,
        village: v,
        fasli: _fasli,
        record: row,
        detail: detail,
      );
      _showSavedSnack(file, 'मूल PDF');
      await openLocalFile(file.path);
    } catch (e) {
      if (mounted) setState(() => _error = 'PDF नहीं बन सका: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final filterText = _ownerFilterCtrl.text.trim();
    final filteredOwners = filterText.isEmpty
        ? _owners
        : _owners
            .where((o) => HindiMatcher.matches(filterText, o.name, secondary: o.father))
            .toList();

    return Scaffold(
      appBar: const GlassAppBar(title: 'खतौनी (Real Time Khatauni)'),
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
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          SizedBox(
                            width: 260,
                            child: SelectField(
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
                                if (picked != null) {
                                  setState(() => _district = picked);
                                  _api.prefetchTehsils(picked.code);
                                  await _loadTehsils(picked.code);
                                }
                              },
                            ),
                          ),
                          SizedBox(
                            width: 260,
                            child: SelectField(
                              label: 'तहसील (Tehsil)',
                              valueText: _tehsil?.hindi ?? 'तहसील चुनें',
                              enabled: _tehsils.isNotEmpty,
                              onTap: () async {
                                final picked = await showSearchablePicker<Tehsil>(
                                  context: context,
                                  title: 'तहसील चुनें',
                                  items: _tehsils,
                                  labelOf: (t) =>
                                      t.english.isEmpty ? t.hindi : '${t.hindi} (${t.english})',
                                );
                                if (picked != null && _district != null) {
                                  setState(() => _tehsil = picked);
                                  await _loadVillages(_district!.code, picked.code);
                                }
                              },
                            ),
                          ),
                          SizedBox(
                            width: 280,
                            child: SelectField(
                              label: 'ग्राम (Village)',
                              valueText: _village == null
                                  ? 'ग्राम चुनें'
                                  : '${_village!.hindi} (${_village!.code})',
                              enabled: _villages.isNotEmpty,
                              onTap: () async {
                                final picked = await showSearchablePicker<Village>(
                                  context: context,
                                  title: 'ग्राम चुनें',
                                  items: _villages,
                                  labelOf: (v) =>
                                      '${v.hindi}${v.pargana.isEmpty ? '' : ' • ${v.pargana}'} (${v.code})',
                                );
                                if (picked != null && _district != null) {
                                  setState(() {
                                    _village = picked;
                                    _records = [];
                                    _owners = [];
                                    _searched = false;
                                  });
                                  _loadOpenedOwners(picked.code);
                                  _api.prefetchOwners(_district!.code, picked.code);
                                  _api.currentFasli(picked.code, _district!.code).then((f) {
                                    if (mounted) setState(() => _fasli = f);
                                  });
                                  _saveRecent();
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      if (_fasli.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          'फसली वर्ष: $_fasli',
                          style: TextStyle(fontSize: 12.5, color: p.accent, fontWeight: FontWeight.w600),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _modeChip(0, 'गाटा/खसरा'),
                          _modeChip(1, 'खाता संख्या'),
                          _modeChip(2, 'नाम से'),
                          _modeChip(3, 'पूरा ग्राम (सभी खातेदार)'),
                        ],
                      ),
                      if (_mode != 3) ...[
                        const SizedBox(height: 14),
                        TextField(
                          controller: _queryCtrl,
                          onSubmitted: (_) => _search(),
                          decoration: InputDecoration(
                            labelText: _mode == 0
                                ? 'गाटा / खसरा संख्या डालें (जैसे 551)'
                                : _mode == 1
                                    ? 'खाता संख्या डालें (जैसे 152)'
                                    : 'खातेदार का नाम डालें (हिंदी में)',
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: FilledButton.icon(
                          onPressed: _loading ? null : _search,
                          icon: const Icon(Icons.search_rounded),
                          label: Text(_mode == 3 ? 'सभी खातेदार लोड करें' : 'खतौनी खोजें'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (_loading) LoadingBanner(text: _loadingText),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  ErrorBanner(message: _error!, onRetry: _search),
                ],
                if (!_loading && _mode != 3 && _records.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'कुल ${_records.length} रिकॉर्ड मिले (नाम/कार्ड पर क्लिक करके पॉपअप या मूल PDF खोलें):',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.accent),
                  ),
                  const SizedBox(height: 8),
                  ..._records.map(
                    (r) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: GlassCard(
                        onTap: () => _openRorPopup(r),
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    r.name ?? 'खाता: ${r.khata}',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                  if (r.father != null)
                                    Text(
                                      'पिता/पति: ${r.father}',
                                      style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                                    ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'खाता: ${r.khata} • गाटा: ${r.khasra} • क्षेत्रफल: ${r.area} हे.',
                                    style: TextStyle(fontSize: 12, color: p.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              onPressed: _loading ? null : () => _downloadOriginalForRow(r),
                              icon: const Icon(Icons.picture_as_pdf_rounded, size: 16, color: Color(0xFFEF5350)),
                              label: const Text(
                                'मूल PDF',
                                style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFEF5350)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                if (!_loading && _mode == 3 && _owners.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _ownerFilterCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.filter_list_rounded),
                      labelText: 'खातेदार या पिता के नाम से फ़िल्टर — Hindi / English (${_owners.length})',
                    ),
                  ),
                  const SizedBox(height: 10),
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: filteredOwners.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (_, i) {
                      final o = filteredOwners[i];
                      final opened = _openedOwners.contains('${o.name}\u0001${o.father}');
                      return GlassCard(
                        onTap: () => _openOwnerPopup(o),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    o.name,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                  if (o.father.isNotEmpty)
                                    Text(
                                      'पिता/पति: ${o.father}',
                                      style: TextStyle(fontSize: 12, color: p.textSecondary),
                                    ),
                                ],
                              ),
                            ),
                            if (opened)
                              Icon(Icons.check_circle_rounded, color: p.accent, size: 18)
                            else
                              Icon(Icons.chevron_right_rounded, color: p.textSecondary),
                          ],
                        ),
                      );
                    },
                  ),
                ],
                if (!_loading &&
                    _searched &&
                    _error == null &&
                    ((_mode != 3 && _records.isEmpty) || (_mode == 3 && _owners.isEmpty)))
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: GlassCard(
                      child: Center(
                        child: Text(
                          'कोई रिकॉर्ड नहीं मिला।',
                          style: TextStyle(color: p.textSecondary),
                        ),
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

  Widget _modeChip(int value, String label) {
    final selected = _mode == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() {
        _mode = value;
        _records = [];
        _owners = [];
        _searched = false;
        _error = null;
      }),
    );
  }
}

/// Instant Owner Details Popup — mirrors Android ModalBottomSheet with PDF डाउनलोड + मूल PDF!
class _OwnerSheetDialog extends StatefulWidget {
  final BhulekhApi api;
  final District district;
  final Tehsil tehsil;
  final Village village;
  final String fasli;
  final Owner owner;
  final void Function(File file, String label) onPdfSaved;
  final void Function(RecordRow row) onOpenRecordRor;

  const _OwnerSheetDialog({
    required this.api,
    required this.district,
    required this.tehsil,
    required this.village,
    required this.fasli,
    required this.owner,
    required this.onPdfSaved,
    required this.onOpenRecordRor,
  });

  @override
  State<_OwnerSheetDialog> createState() => _OwnerSheetDialogState();
}

class _OwnerSheetDialogState extends State<_OwnerSheetDialog> {
  List<RecordRow>? _rows;
  String? _error;
  String? _busyKey;
  File? _lastPdf;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() {
      _rows = null;
      _error = null;
    });
    try {
      final list = await widget.api.ownerRecords(
        widget.district.code,
        widget.village.code,
        widget.owner.name,
      );
      if (mounted) setState(() => _rows = list);
    } catch (e) {
      if (mounted) setState(() => _error = 'खातेदार विवरण लोड नहीं हुआ: $e');
    }
  }

  Future<void> _downloadCombinedPdf() async {
    final rows = _rows;
    if (rows == null || rows.isEmpty) return;
    setState(() {
      _busyKey = 'combined';
      _error = null;
    });
    try {
      final details = <String, RorDetail>{};
      for (final r in rows) {
        try {
          final d = await widget.api.rorDetail(
            districtCode: widget.district.code,
            tehsilCode: widget.tehsil.code,
            villageCode: widget.village.code,
            khata: r.khata,
            uniqueCode: r.uniqueCode,
          );
          details['${r.khata}|${r.uniqueCode}'] = d;
        } catch (_) {}
      }
      final file = await KhatauniPdf.saveEasyOwnerPdf(
        district: widget.district,
        tehsil: widget.tehsil,
        village: widget.village,
        fasli: widget.fasli,
        owner: widget.owner,
        records: rows,
        details: details,
      );
      if (mounted) setState(() => _lastPdf = file);
      widget.onPdfSaved(file, 'आसान PDF');
      await openLocalFile(file.path);
    } catch (e) {
      if (mounted) setState(() => _error = 'PDF बनाने में त्रुटि: $e');
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  Future<void> _downloadOriginalPdf(RecordRow row) async {
    final key = 'orig|${row.khata}|${row.uniqueCode}';
    setState(() {
      _busyKey = key;
      _error = null;
    });
    try {
      final detail = await widget.api.rorDetail(
        districtCode: widget.district.code,
        tehsilCode: widget.tehsil.code,
        villageCode: widget.village.code,
        khata: row.khata,
        uniqueCode: row.uniqueCode,
      );
      final file = await KhatauniPdf.saveOriginalKhataPdf(
        district: widget.district,
        tehsil: widget.tehsil,
        village: widget.village,
        fasli: widget.fasli,
        record: row,
        detail: detail,
      );
      if (mounted) setState(() => _lastPdf = file);
      widget.onPdfSaved(file, 'मूल PDF');
      await openLocalFile(file.path);
    } catch (e) {
      if (mounted) setState(() => _error = 'मूल PDF नहीं बन सका: $e');
    } finally {
      if (mounted) setState(() => _busyKey = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700, maxHeight: 620),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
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
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'खातेदार विवरण: ${widget.owner.name}',
                            style: TextStyle(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          if (widget.owner.father.isNotEmpty)
                            Text(
                              'पिता/पति: ${widget.owner.father}',
                              style: TextStyle(fontSize: 13, color: p.textSecondary),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: p.textSecondary),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      _rows == null ? 'रिकॉर्ड लोड हो रहे हैं...' : 'कुल रिकॉर्ड: ${_rows!.length}',
                      style: TextStyle(color: p.accent, fontWeight: FontWeight.w700, fontSize: 13.5),
                    ),
                    const Spacer(),
                    OutlinedButton.icon(
                      onPressed: (_rows != null && _rows!.isNotEmpty && _busyKey == null)
                          ? _downloadCombinedPdf
                          : null,
                      icon: _busyKey == 'combined'
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.picture_as_pdf_rounded, size: 17, color: Color(0xFFEF5350)),
                      label: Text(
                        _busyKey == 'combined' ? 'PDF बन रहा है...' : 'PDF डाउनलोड',
                        style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFEF5350)),
                      ),
                    ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  ErrorBanner(message: _error!, onRetry: _fetch),
                ],
                if (_lastPdf != null) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('सेव हो गया!', style: TextStyle(color: p.accent, fontWeight: FontWeight.w700, fontSize: 12.5)),
                      TextButton.icon(
                        onPressed: () => openLocalFile(_lastPdf!.path),
                        icon: const Icon(Icons.open_in_new_rounded, size: 15),
                        label: const Text('PDF खोलें'),
                      ),
                      TextButton.icon(
                        onPressed: () => revealInFolder(_lastPdf!.path),
                        icon: const Icon(Icons.folder_open_rounded, size: 15),
                        label: const Text('फ़ोल्डर दिखाएं'),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                if (_rows == null && _error == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_rows != null && _rows!.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text('कोई गाटा रिकॉर्ड नहीं मिला।', style: TextStyle(color: p.textSecondary)),
                    ),
                  )
                else if (_rows != null)
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _rows!.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final r = _rows![i];
                        final key = 'orig|${r.khata}|${r.uniqueCode}';
                        return GlassCard(
                          onTap: () => widget.onOpenRecordRor(r),
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'खाता: ${r.khata} • गाटा: ${r.khasra}',
                                      style: TextStyle(
                                        color: p.textPrimary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                    Text(
                                      'क्षेत्रफल: ${r.area} हे. • यूनिक: ${r.uniqueCode}',
                                      style: TextStyle(color: p.textSecondary, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: _busyKey == null ? () => _downloadOriginalPdf(r) : null,
                                icon: _busyKey == key
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : const Icon(Icons.picture_as_pdf_rounded, size: 15, color: Color(0xFFEF5350)),
                                label: Text(
                                  _busyKey == key ? 'बन रहा...' : 'मूल PDF',
                                  style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFEF5350)),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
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

/// Instant ROR Detail Popup — loads detail inside dialog + real Original PDF button!
class _RorPopupDialog extends StatefulWidget {
  final BhulekhApi api;
  final District district;
  final Tehsil tehsil;
  final Village village;
  final String fasli;
  final RecordRow record;
  final void Function(File file, String label) onPdfSaved;

  const _RorPopupDialog({
    required this.api,
    required this.district,
    required this.tehsil,
    required this.village,
    required this.fasli,
    required this.record,
    required this.onPdfSaved,
  });

  @override
  State<_RorPopupDialog> createState() => _RorPopupDialogState();
}

class _RorPopupDialogState extends State<_RorPopupDialog> {
  RorDetail? _detail;
  String? _error;
  bool _pdfBusy = false;
  File? _savedPdf;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() {
      _detail = null;
      _error = null;
    });
    try {
      final d = await widget.api.rorDetail(
        districtCode: widget.district.code,
        tehsilCode: widget.tehsil.code,
        villageCode: widget.village.code,
        khata: widget.record.khata,
        uniqueCode: widget.record.uniqueCode,
      );
      if (mounted) setState(() => _detail = d);
    } catch (e) {
      if (mounted) setState(() => _error = 'खतौनी विवरण लोड नहीं हुआ: $e');
    }
  }

  Future<void> _saveOriginalPdf() async {
    final detail = _detail;
    if (detail == null) return;
    setState(() {
      _pdfBusy = true;
      _error = null;
    });
    try {
      final file = await KhatauniPdf.saveOriginalKhataPdf(
        district: widget.district,
        tehsil: widget.tehsil,
        village: widget.village,
        fasli: widget.fasli,
        record: widget.record,
        detail: detail,
      );
      if (mounted) setState(() => _savedPdf = file);
      widget.onPdfSaved(file, 'मूल PDF');
      await openLocalFile(file.path);
    } catch (e) {
      if (mounted) setState(() => _error = 'PDF नहीं बन सका: $e');
    } finally {
      if (mounted) setState(() => _pdfBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final d = _detail;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyP, control: true): () {
          if (d != null && !_pdfBusy) _saveOriginalPdf();
        },
      },
      child: Focus(
        autofocus: true,
        child: Dialog(
          backgroundColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780, maxHeight: 680),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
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
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'खतौनी विवरण — खाता ${widget.record.khata}',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          Text(
                            '${widget.village.hindi} • ${widget.tehsil.hindi} • ${widget.district.hindi}${widget.fasli.isEmpty ? "" : " | फसली: ${widget.fasli}"}',
                            style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: p.textSecondary),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_error != null) ...[
                  ErrorBanner(message: _error!, onRetry: _fetch),
                  const SizedBox(height: 8),
                ],
                if (d == null && _error == null)
                  const Expanded(child: Center(child: CircularProgressIndicator()))
                else if (d != null)
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _infoRow(p, 'यूनीक कोड', d.uniqueCode),
                          _infoRow(
                            p,
                            'कुल क्षेत्रफल',
                            '${d.totalAreaHectare.toStringAsFixed(6)} हे. (लगभग ${AreaConverter.hectareToBigha(d.totalAreaHectare).toStringAsFixed(3)} बीघा)',
                          ),
                          if (d.landTypes.isNotEmpty)
                            _infoRow(p, 'भूमि श्रेणी', d.landTypes.join(' | ')),
                          if (d.revenuePayable.isNotEmpty)
                            _infoRow(p, 'देय भू-राजस्व', '₹${d.revenuePayable}'),
                          const SizedBox(height: 12),
                          _heading(p, 'खातेदारों का विवरण (${d.owners.length})'),
                          ...d.owners.map(
                            (o) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: GlassCard(
                                padding: const EdgeInsets.all(10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SelectableText(
                                      '${o.name}, पिता/पति: ${o.father}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      'पता: ${o.address}'
                                      '${o.share.isNotEmpty && o.share != "-" ? " • अंश: ${o.share}" : ""}'
                                      '${o.hissa.isNotEmpty ? " • हिस्सा: ${o.hissa} हे." : ""}',
                                      style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _heading(p, 'गाटा / खसरा (${d.khasraDetails.length})'),
                          ...d.khasraDetails.map(
                            (k) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: SelectableText(
                                '• गाटा ${k.khasra} — ${k.area} हे.${k.year.isEmpty ? "" : " (वर्ष: ${k.year})"}',
                                style: TextStyle(color: p.textPrimary, fontSize: 13.5),
                              ),
                            ),
                          ),
                          if (d.chargeTexts.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            _heading(p, 'बंधक / भार (18.1)'),
                            ...d.chargeTexts.map((t) => Text('• $t', style: TextStyle(color: p.textSecondary, fontSize: 12.5))),
                          ],
                          if (d.dechargeTexts.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            _heading(p, 'बंधक-मुक्त (18.2)'),
                            ...d.dechargeTexts.map((t) => Text('• $t', style: TextStyle(color: p.textSecondary, fontSize: 12.5))),
                          ],
                          if (d.pendingCaseTexts.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            _heading(p, 'विचाराधीन वाद (17)'),
                            ...d.pendingCaseTexts.map((t) => Text('• $t', style: TextStyle(color: p.textSecondary, fontSize: 12.5))),
                          ],
                          if (d.remarks.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            _heading(p, 'टिप्पणी / आदेश (${d.remarks.length})'),
                            ...d.remarks.map(
                              (r) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: SelectableText('• $r', style: TextStyle(color: p.textSecondary, fontSize: 12.5)),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                if (_savedPdf != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('PDF सेव हुआ!', style: TextStyle(color: p.accent, fontWeight: FontWeight.w700, fontSize: 12.5)),
                        TextButton.icon(
                          onPressed: () => openLocalFile(_savedPdf!.path),
                          icon: const Icon(Icons.open_in_new_rounded, size: 15),
                          label: const Text('PDF खोलें'),
                        ),
                        TextButton.icon(
                          onPressed: () => revealInFolder(_savedPdf!.path),
                          icon: const Icon(Icons.folder_open_rounded, size: 15),
                          label: const Text('फ़ोल्डर दिखाएं'),
                        ),
                      ],
                    ),
                  ),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: (d != null && !_pdfBusy) ? _saveOriginalPdf : null,
                      icon: _pdfBusy
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.picture_as_pdf_rounded, size: 17, color: Color(0xFFEF5350)),
                      label: Text(
                        _pdfBusy ? 'PDF बन रहा है...' : 'मूल PDF डाउनलोड',
                        style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFEF5350)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final det = _detail;
                        await RecordsVault.add(
                          category: 'khatauni',
                          title: 'खाता ${det?.khata ?? widget.record.khata} (${widget.village.hindi})',
                          subtitle: '${widget.district.hindi} / ${widget.tehsil.hindi}',
                          details: det != null
                              ? 'कुल रकबा: ${det.totalAreaHectare.toStringAsFixed(6)} हे. • खातेदार: ${det.owners.map((o) => o.name).take(5).join(", ")}'
                              : 'गाटा: ${widget.record.khasra} • रकबा: ${widget.record.area} हे.',
                        );
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('खतौनी रिकॉर्ड वॉल्ट में सेव हुआ।')),
                          );
                        }
                      },
                      icon: const Icon(Icons.bookmark_add_rounded, size: 17),
                      label: const Text('वॉल्ट में सेव'),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('बंद करें'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
        ),
      ),
    );
  }

  Widget _heading(GlassPalette p, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.accent),
        ),
      );

  Widget _infoRow(GlassPalette p, String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          children: [
            Text('$k: ', style: TextStyle(color: p.textSecondary, fontSize: 13)),
            Expanded(
              child: SelectableText(
                v,
                style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
          ],
        ),
      );
}
