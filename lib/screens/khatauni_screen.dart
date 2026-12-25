/// Real UP Bhulekh Khatauni Screen — wired to live PublicBhuApi (AES + JWT).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:url_launcher/url_launcher.dart';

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
      _api.prefetchFasli(v.code, d.code);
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
          ? 'पूरे ग्राम के खातेदार लोड हो रहे हैं (इसमें कुछ सेकंड लग सकते हैं)...'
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

  Future<void> _openOwnerRecords(Owner owner) async {
    final d = _district;
    final v = _village;
    if (d == null || v == null) return;
    _markOwnerOpened(owner);
    setState(() {
      _loading = true;
      _loadingText = '${owner.name} के गाटा रिकॉर्ड लोड हो रहे हैं...';
      _error = null;
    });
    try {
      final rows = await _api.ownerRecords(d.code, v.code, owner.name);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => _OwnerRecordsDialog(
          owner: owner,
          rows: rows,
          onSelectRow: (row) {
            Navigator.of(ctx).pop();
            _openRor(row);
          },
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = 'खातेदार विवरण नहीं मिला: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openRor(RecordRow row) async {
    final d = _district;
    final t = _tehsil;
    final v = _village;
    if (d == null || t == null || v == null) return;
    setState(() {
      _loading = true;
      _loadingText = 'उद्धरण खतौनी (ROR) लोड हो रही है...';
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
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => _RorDetailDialog(
          district: d,
          tehsil: t,
          village: v,
          fasli: _fasli,
          detail: detail,
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = 'खतौनी विवरण नहीं मिला: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final filterText = _ownerFilterCtrl.text.trim().toLowerCase();
    final filteredOwners = filterText.isEmpty
        ? _owners
        : _owners
            .where((o) =>
                o.name.toLowerCase().contains(filterText) ||
                o.father.toLowerCase().contains(filterText))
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
                    'कुल ${_records.length} रिकॉर्ड मिले (पूरा ROR देखने के लिए क्लिक करें):',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.accent),
                  ),
                  const SizedBox(height: 8),
                  ..._records.map(
                    (r) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: GlassCard(
                        onTap: () => _openRor(r),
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
                                    'खाता: ${r.khata} • गाटा: ${r.khasra} • यूनिक कोड: ${r.uniqueCode}',
                                    style: TextStyle(fontSize: 12, color: p.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${r.area} हे.',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: p.accent,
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
                      labelText: 'खातेदार या पिता के नाम से फ़िल्टर (${_owners.length})',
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
                        onTap: () => _openOwnerRecords(o),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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

class _OwnerRecordsDialog extends StatelessWidget {
  final Owner owner;
  final List<RecordRow> rows;
  final ValueChanged<RecordRow> onSelectRow;

  const _OwnerRecordsDialog({
    required this.owner,
    required this.rows,
    required this.onSelectRow,
  });

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 580),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(colors: [p.dialogTop, p.dialogBottom]),
            border: Border.all(color: p.cardBorderTop.withOpacity(0.45)),
          ),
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
                          owner.name,
                          style: TextStyle(
                            fontSize: 17,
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
                  IconButton(
                    icon: Icon(Icons.close, color: p.textSecondary),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Flexible(
                child: rows.isEmpty
                    ? Center(
                        child: Text(
                          'कोई गाटा रिकॉर्ड नहीं मिला।',
                          style: TextStyle(color: p.textSecondary),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: rows.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final r = rows[i];
                          return GlassCard(
                            onTap: () => onSelectRow(r),
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'खाता: ${r.khata} • गाटा: ${r.khasra} • यूनिक: ${r.uniqueCode}',
                                    style: TextStyle(color: p.textPrimary, fontSize: 13.5),
                                  ),
                                ),
                                Text(
                                  '${r.area} हे.',
                                  style: TextStyle(
                                    color: p.accent,
                                    fontWeight: FontWeight.w700,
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
    );
  }
}

class _RorDetailDialog extends StatefulWidget {
  final District district;
  final Tehsil tehsil;
  final Village village;
  final String fasli;
  final RorDetail detail;

  const _RorDetailDialog({
    required this.district,
    required this.tehsil,
    required this.village,
    required this.fasli,
    required this.detail,
  });

  @override
  State<_RorDetailDialog> createState() => _RorDetailDialogState();
}

class _RorDetailDialogState extends State<_RorDetailDialog> {
  String? _savedMsg;

  Future<void> _exportText() async {
    try {
      final d = widget.detail;
      final buf = StringBuffer()
        ..writeln('उद्धरण खतौनी (अप्रमाणित प्रति)')
        ..writeln('ग्राम: ${widget.village.hindi} (${widget.village.code})')
        ..writeln('तहसील: ${widget.tehsil.hindi} | जनपद: ${widget.district.hindi}')
        ..writeln('फसली: ${widget.fasli} | खाता: ${d.khata} | यूनिक कोड: ${d.uniqueCode}')
        ..writeln('कुल क्षेत्रफल: ${d.totalAreaHectare.toStringAsFixed(6)} हेक्टेयर')
        ..writeln('देय भू-राजस्व: ${d.revenuePayable}')
        ..writeln('\n--- खातेदार ---');
      for (final o in d.owners) {
        buf.writeln('${o.name} / ${o.father} | पता: ${o.address} | अंश: ${o.share} | हिस्सा: ${o.hissa}');
      }
      buf.writeln('\n--- गाटा / खसरा ---');
      for (final k in d.khasraDetails) {
        buf.writeln('गाटा: ${k.khasra} | क्षेत्रफल: ${k.area} हे. | वर्ष: ${k.year}');
      }
      if (d.remarks.isNotEmpty) {
        buf.writeln('\n--- आदेश / अभ्युक्ति ---');
        for (final r in d.remarks) {
          buf.writeln('• $r');
        }
      }
      final dir = (await getDownloadsDirectory()) ?? await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, 'Khatauni_${widget.village.code}_${d.khata}.txt'));
      await file.writeAsString(buf.toString(), encoding: utf8);
      if (mounted) {
        setState(() => _savedMsg = 'सेव हो गया: ${file.path}');
      }
      await launchUrl(Uri.file(file.path));
    } catch (e) {
      if (mounted) setState(() => _savedMsg = 'सेव नहीं हो सका: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final d = widget.detail;
    return Dialog(
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760, maxHeight: 680),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(colors: [p.dialogTop, p.dialogBottom]),
            border: Border.all(color: p.cardBorderTop.withOpacity(0.45)),
          ),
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
                          'उद्धरण खतौनी • खाता ${d.khata}',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        Text(
                          '${widget.village.hindi} • ${widget.tehsil.hindi} • ${widget.district.hindi} | फसली: ${widget.fasli}',
                          style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: p.textSecondary),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _infoRow(p, 'यूनिक कोड', d.uniqueCode),
                      _infoRow(p, 'कुल क्षेत्रफल', '${d.totalAreaHectare.toStringAsFixed(6)} हेक्टेयर'),
                      if (d.landTypes.isNotEmpty)
                        _infoRow(p, 'भूमि श्रेणी', d.landTypes.join(' | ')),
                      if (d.revenuePayable.isNotEmpty)
                        _infoRow(p, 'देय भू-राजस्व', d.revenuePayable),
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
                                  '${o.name} / ${o.father}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: p.textPrimary,
                                  ),
                                ),
                                if (o.address.isNotEmpty)
                                  Text('पता: ${o.address}',
                                      style: TextStyle(fontSize: 12, color: p.textSecondary)),
                                if (o.share.isNotEmpty || o.hissa.isNotEmpty)
                                  Text('अंश: ${o.share} | हिस्सा क्षेत्रफल: ${o.hissa}',
                                      style: TextStyle(fontSize: 12, color: p.accent)),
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
                          child: Text(
                            '• गाटा: ${k.khasra} — ${k.area} हे.${k.year.isEmpty ? '' : ' (वर्ष: ${k.year})'}',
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
                        _heading(p, 'अभ्युक्ति / पूर्व आदेश (${d.remarks.length})'),
                        ...d.remarks.map(
                          (r) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: SelectableText(
                              '• $r',
                              style: TextStyle(color: p.textSecondary, fontSize: 12.5),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (_savedMsg != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: SelectableText(
                    _savedMsg!,
                    style: TextStyle(fontSize: 12, color: p.accent),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _exportText,
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('Downloads में सेव करें (.txt)'),
                    ),
                  ),
                ],
              ),
            ],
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
