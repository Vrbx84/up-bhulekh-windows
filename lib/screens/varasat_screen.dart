/// Native Varasat (वरासत स्थिति) screen over rccms.up.gov.in/varasat_api.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/varasat_api.dart';
import 'package:up_bhulekh_windows/screens/portal_browser_screen.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';

class VarasatScreen extends StatefulWidget {
  const VarasatScreen({super.key});

  @override
  State<VarasatScreen> createState() => _VarasatScreenState();
}

class _VarasatScreenState extends State<VarasatScreen> {
  final _caseCtrl = TextEditingController();
  bool _loading = false;
  String _loadingText = 'वरासत आवेदन खोज रहे हैं...';
  String? _error;
  bool _searched = false;
  List<VarasatApplication> _results = const [];
  bool _fromCache = false;
  int _savedAtMs = 0;
  List<({String key, String label, int savedAtMs, int sizeBytes})> _recent = const [];

  @override
  void initState() {
    super.initState();
    _loadRecent();
  }

  Future<void> _loadRecent() async {
    final items = await OfflineCache.instance.recentHeaders('varasat', limit: 8);
    if (mounted) setState(() => _recent = items);
  }

  @override
  void dispose() {
    _caseCtrl.dispose();
    super.dispose();
  }

  void _openPortal() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const PortalBrowserScreen(
          title: 'वरासत पोर्टल (RCCMS)',
          url: VarasatApi.portalUrl,
        ),
      ),
    );
  }

  Future<void> _search({bool forceRefresh = false}) async {
    final q = _caseCtrl.text.trim();
    if (q.isEmpty || _loading) return;
    setState(() {
      _loading = true;
      _loadingText = 'वरासत आवेदन खोज रहे हैं...';
      _error = null;
      _searched = false;
      _results = const [];
      _fromCache = false;
      _savedAtMs = 0;
    });
    try {
      final res = await VarasatApi.instance.searchApplicationsWithCache(
        q,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _results = res.rows;
        _fromCache = res.fromCache;
        _savedAtMs = res.savedAtMs;
        _searched = true;
      });
      await _loadRecent();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error =
            'आवेदन की जानकारी नहीं मिली। कृपया नेटवर्क जांचें या वेबसाइट पर खोलकर देखें।';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openRecent(String cacheKey, String label) async {
    final entry = await OfflineCache.instance.get(cacheKey);
    if (entry == null || !mounted) return;
    try {
      final arr = jsonDecode(entry.payload) as List<dynamic>;
      final rows = arr
          .whereType<Map>()
          .map((e) => VarasatApplication.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      setState(() {
        _caseCtrl.text = label;
        _results = rows;
        _fromCache = true;
        _savedAtMs = entry.savedAtMs;
        _searched = true;
        _error = null;
      });
    } catch (_) {}
  }

  Future<void> _openDetail(VarasatApplication app) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _loadingText = 'पूरा विवरण ला रहे हैं...';
      _error = null;
    });
    VarasatFullDetail full;
    try {
      full = await VarasatApi.instance.fetchFullDetail(app);
    } catch (_) {
      full = VarasatFullDetail(
        application: app,
        gatas: const [],
        waris: const [],
      );
      if (mounted) {
        setState(() {
          _error =
              'गाटा/वारिस विवरण पूरा लोड नहीं हो सका — आवेदन का सारांश दिखाया गया है।';
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _VarasatDetailDialog(full: full),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return Scaffold(
      appBar: const GlassAppBar(title: 'वरासत स्थिति (RCCMS)'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GlassCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'उत्तराधिकार / वरासत आवेदन संख्या डालकर स्थिति और वारिस/गाटा विवरण सीधे ऐप में देखें (बिना कैप्चा)।',
                        style: TextStyle(fontSize: 15, color: p.textPrimary),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _caseCtrl,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _search(),
                        decoration: const InputDecoration(
                          labelText: 'आवेदन संख्या (Application No.)',
                          prefixIcon: Icon(Icons.assignment_ind_rounded),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 44,
                              child: FilledButton.icon(
                                onPressed:
                                    _caseCtrl.text.trim().isEmpty || _loading
                                        ? null
                                        : () => _search(),
                                icon: const Icon(Icons.search_rounded),
                                label: const Text('आवेदन खोजें'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            height: 44,
                            child: OutlinedButton(
                              onPressed: _loading
                                  ? null
                                  : () {
                                      _caseCtrl.clear();
                                      setState(() {
                                        _results = const [];
                                        _searched = false;
                                        _error = null;
                                      });
                                    },
                              child: const Text('रिसेट'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_recent.isNotEmpty) ...[
                  const SizedBox(height: 12),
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
                ],
                if (_loading) ...[
                  const SizedBox(height: 14),
                  LoadingBanner(text: _loadingText),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  ErrorBanner(message: _error!, onRetry: () => _search(forceRefresh: true)),
                ],
                if (_searched && _results.isEmpty) ...[
                  const SizedBox(height: 14),
                  GlassCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'कोई रिकॉर्ड नहीं मिला',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'कृपया आवेदन संख्या दोबारा जांचें और फिर खोजें।',
                          style:
                              TextStyle(fontSize: 13.5, color: p.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_results.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  if (_fromCache && _savedAtMs > 0) ...[
                    OfflineDataBadge(
                      savedAtMs: _savedAtMs,
                      onRefresh: _loading ? null : () => _search(forceRefresh: true),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    'मिले आवेदन (${_results.length})',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: p.accent,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ..._results.asMap().entries.map((entry) {
                    final i = entry.key;
                    final app = entry.value;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: GlassCard(
                        onTap: () => _openDetail(app),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${i + 1}. आवेदन संख्या: ${app.caseNo.isEmpty ? '-' : app.caseNo}',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                            if (app.applicantName.isNotEmpty)
                              Text(
                                'आवेदक: ${app.applicantName}',
                                style: TextStyle(color: p.textPrimary),
                              ),
                            if (app.applicantFatherName.isNotEmpty)
                              Text(
                                '${app.applicantRelationType.isEmpty ? 'पिता/पति' : app.applicantRelationType}: ${app.applicantFatherName}',
                                style: TextStyle(color: p.textSecondary),
                              ),
                            if (app.deceasedName.isNotEmpty)
                              Text(
                                'मृतक खातेदार: ${app.deceasedName}',
                                style: TextStyle(color: p.textSecondary),
                              ),
                            if (app.village.isNotEmpty ||
                                app.tehsil.isNotEmpty)
                              Text(
                                'ग्राम: ${app.village.isEmpty ? '-' : app.village}, तहसील: ${app.tehsil.isEmpty ? '-' : app.tehsil}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: p.textSecondary,
                                ),
                              ),
                            if (app.statusText.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                'स्थिति: ${app.statusText}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: p.accent,
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: () => _openDetail(app),
                              icon: const Icon(Icons.visibility_rounded,
                                  size: 18),
                              label: const Text('विवरण देखें'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 42,
                  child: OutlinedButton.icon(
                    onPressed: _openPortal,
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('वेबसाइट पर खोलकर देखें'),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'स्रोत: rccms.up.gov.in (राजस्व परिषद्, उ० प्र०)। इस सेवा में कैप्चा नहीं लगता।',
                  style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VarasatDetailDialog extends StatelessWidget {
  final VarasatFullDetail full;
  const _VarasatDetailDialog({required this.full});

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final a = full.application;
    final basis = [a.gender, a.khatedarType, a.deceasedName]
        .where((s) => s.isNotEmpty)
        .join(' - ');
    final dAddr = [
      if (a.deceasedMandal.isNotEmpty) 'मण्डल: ${a.deceasedMandal}',
      if (a.deceasedDistrict.isNotEmpty) 'जनपद: ${a.deceasedDistrict}',
      if (a.deceasedTehsil.isNotEmpty) 'तहसील: ${a.deceasedTehsil}',
      if (a.deceasedAddress.isNotEmpty) a.deceasedAddress,
    ].join(', ');

    return Dialog(
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 680),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [p.dialogTop, p.dialogBottom],
            ),
            border: Border.all(color: p.cardBorderTop.withValues(alpha: 0.45)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'वरासत रिपोर्ट: ${a.caseNo.isEmpty ? '-' : a.caseNo}',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: p.textSecondary),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Divider(color: p.fieldBorder.withValues(alpha: 0.45)),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionTitle(p, 'भाग-1: आवेदन का सारांश'),
                      _row(p, 'जनपद', a.district),
                      _row(p, 'तहसील', a.tehsil),
                      _row(p, 'राजस्व ग्राम', a.village),
                      _row(p, 'लेखपाल हल्का', a.lekhpalName),
                      _row(p, 'आवेदन तिथि', a.entryDate),
                      _row(p, 'आवेदक का नाम', a.applicantName),
                      _row(
                        p,
                        a.applicantRelationType.isEmpty
                            ? 'पिता/पति/संरक्षक'
                            : a.applicantRelationType,
                        a.applicantFatherName,
                      ),
                      _row(p, 'मोबाइल', a.applicantMobile),
                      _row(p, 'पता', a.applicantAddress),
                      _row(p, 'आवेदन स्थिति', a.statusText),
                      const SizedBox(height: 10),
                      Divider(color: p.fieldBorder.withValues(alpha: 0.4)),
                      _sectionTitle(p, 'भाग-2: मृतक / खातेदार का विवरण'),
                      _row(p, 'उत्तराधिकार आधार', basis),
                      _row(
                        p,
                        a.khatedarDateLabel.isEmpty
                            ? 'तिथि'
                            : a.khatedarDateLabel,
                        a.deathDate,
                      ),
                      _row(
                        p,
                        a.khatedarFatherLabel.isEmpty
                            ? 'पिता/पति'
                            : a.khatedarFatherLabel,
                        a.deceasedFatherName,
                      ),
                      _row(p, 'सम्पत्ति स्रोत', a.propertySource),
                      _row(p, 'पता', dAddr),
                      const SizedBox(height: 10),
                      Divider(color: p.fieldBorder.withValues(alpha: 0.4)),
                      _sectionTitle(
                        p,
                        'भाग-3: भू-खण्ड / गाटा विवरण (${full.gatas.length})',
                      ),
                      if (full.gatas.isEmpty)
                        Text(
                          'गाटा विवरण उपलब्ध नहीं।',
                          style: TextStyle(color: p.textSecondary),
                        )
                      else
                        ...full.gatas.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final g = entry.value;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: GlassCard(
                              padding: const EdgeInsets.all(10),
                              radius: 12,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${idx + 1}. गाटा: ${g.gataNo.isEmpty ? '-' : g.gataNo} | खाता: ${g.khataNo.isEmpty ? '-' : g.khataNo}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                  _row(
                                    p,
                                    'ग्राम/कोड',
                                    '${g.villageName}/${g.villageCode}',
                                  ),
                                  _row(p, 'खातेदार', g.partyName),
                                  _row(p, 'पिता/पति', g.fatherName),
                                  _row(p, 'यूनीक कोड', g.gataUniqueNo),
                                  _row(p, 'कुल क्षेत्रफल (हे०)', g.gataArea),
                                  _row(p, 'हिस्सा (हे०)', g.gataShare),
                                ],
                              ),
                            ),
                          );
                        }),
                      const SizedBox(height: 10),
                      Divider(color: p.fieldBorder.withValues(alpha: 0.4)),
                      _sectionTitle(
                        p,
                        'भाग-4: वारिसों का विवरण (${full.waris.length})',
                      ),
                      if (full.waris.isEmpty)
                        Text(
                          'वारिस विवरण उपलब्ध नहीं।',
                          style: TextStyle(color: p.textSecondary),
                        )
                      else
                        ...full.waris.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final w = entry.value;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: GlassCard(
                              padding: const EdgeInsets.all(10),
                              radius: 12,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${idx + 1}. ${w.name.isEmpty ? '-' : w.name} (${w.relation.isEmpty ? '-' : w.relation})',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                  _row(
                                    p,
                                    w.guardianType.isEmpty
                                        ? 'पिता/पति'
                                        : w.guardianType,
                                    w.fatherName,
                                  ),
                                  _row(p, 'उम्र', w.age),
                                  _row(p, 'पता', w.address),
                                  _row(p, 'सहमत/असहमत', w.status),
                                  if (w.witnessDetail.isNotEmpty)
                                    _row(p, 'गवाह', w.witnessDetail),
                                ],
                              ),
                            ),
                          );
                        }),
                      if (a.lekhpalStatus.isNotEmpty ||
                          a.riStatus.isNotEmpty ||
                          a.rejectReason.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Divider(color: p.fieldBorder.withValues(alpha: 0.4)),
                        _sectionTitle(p, 'जांच आख्या'),
                        _row(p, 'लेखपाल जांच आख्या', a.lekhpalStatus),
                        _row(p, 'राजस्व निरीक्षक आख्या', a.riStatus),
                        if (a.rejectId == '1') ...[
                          _row(p, 'आदेश दिनांक', a.rejectDate),
                          _row(p, 'आदेश संख्या', a.rejectCaseNo),
                        ] else if (a.rejectId == '2') ...[
                          _row(p, 'पूर्व प्रार्थना पत्र दिनांक', a.rejectDate),
                          _row(
                            p,
                            'पूर्व प्रार्थना पत्र संख्या',
                            a.rejectCaseNo,
                          ),
                        ] else
                          _row(p, 'आदेश संख्या', a.rejectCaseNo),
                        _row(p, 'टिप्पणी', a.rejectReason),
                        _row(p, 'विवाद कारण', a.disputeReason),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('बंद करें'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(GlassPalette p, String title) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 6),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: p.accent,
          ),
        ),
      );

  Widget _row(GlassPalette p, String label, String value) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label: ',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: p.textPrimary,
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: TextStyle(fontSize: 13, color: p.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
