/// Favorites (Pinned Villages & Owners) + Khatauni Monitor (बदलाव अलर्ट) Screen.
import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/screens/global_search_popup.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/app_store.dart';

class MonitorScreen extends StatefulWidget {
  const MonitorScreen({super.key});

  @override
  State<MonitorScreen> createState() => _MonitorScreenState();
}

class _MonitorScreenState extends State<MonitorScreen> {
  final BhulekhApi _api = BhulekhApi.instance;
  List<FavoriteVillage> _favVillages = [];
  List<FavoriteOwner> _favOwners = [];
  List<MonitoredKhata> _monitored = [];
  bool _checking = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final fv = await AppStore.loadFavoriteVillages();
    final fo = await AppStore.loadFavoriteOwners();
    final mk = await AppStore.loadMonitored();
    if (!mounted) return;
    setState(() {
      _favVillages = fv;
      _favOwners = fo;
      _monitored = mk;
    });
  }

  Future<void> _checkAllNow() async {
    if (_monitored.isEmpty) return;
    setState(() {
      _checking = true;
      _status = 'लाइव पोर्टल से बदलाव चेक हो रहे हैं...';
    });
    int changed = 0;
    final updated = <MonitoredKhata>[];
    for (final m in _monitored) {
      try {
        final live = await _api.rorDetail(
          districtCode: m.district.code,
          tehsilCode: m.tehsil.code,
          villageCode: m.village.code,
          khata: m.khata,
          uniqueCode: m.uniqueCode,
          forceRefresh: true,
        );
        final diffs = AppStore.diffMonitored(m, live);
        if (diffs.isNotEmpty) changed++;
        updated.add(
          m.copyWith(
            totalArea: live.totalAreaHectare,
            ownerCount: live.owners.length,
            khasraCount: live.khasraDetails.length,
            chargeCount: live.chargeTexts.length,
            pendingCaseCount: live.pendingCaseTexts.length,
            remarkCount: live.remarks.length,
            snapshotSignature: AppStore.signatureOf(live),
            checkedAtMs: DateTime.now().millisecondsSinceEpoch,
            lastChanges: diffs,
          ),
        );
      } catch (_) {
        updated.add(m);
      }
    }
    await AppStore.saveMonitored(updated);
    if (!mounted) return;
    setState(() {
      _monitored = updated;
      _checking = false;
      _status = changed == 0
          ? 'जांच पूरी — किसी भी खाते में नया बदलाव नहीं मिला।'
          : 'अलर्ट: $changed खाते/खातों में नया बदलाव मिला!';
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return Scaffold(
      appBar: GlassAppBar(
        title: 'पिन किए गए व खतौनी मॉनिटर (Alerts)',
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: p.bannerContent),
            tooltip: 'सभी अभी चेक करें',
            onPressed: _checking ? null : _checkAllNow,
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 940),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_checking) ...[
                  LoadingBanner(text: _status ?? 'जांच हो रही है...'),
                  const SizedBox(height: 12),
                ] else if (_status != null) ...[
                  GlassCard(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      _status!,
                      style: TextStyle(color: p.accent, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Monitored Khatas
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'खतौनी बदलाव मॉनिटर (${_monitored.length})',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.accent),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: (_checking || _monitored.isEmpty) ? null : _checkAllNow,
                      icon: const Icon(Icons.notifications_active_rounded, size: 17),
                      label: const Text('सभी लाइव चेक करें'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_monitored.isEmpty)
                  GlassCard(
                    child: Text(
                      'अभी कोई खाता मॉनिटर में नहीं है। ग्लोबल खोज पॉप-अप में किसी भी खाते पर "मॉनिटर" बटन दबाकर जोड़ें।',
                      style: TextStyle(color: p.textSecondary, fontSize: 13),
                    ),
                  )
                else
                  ..._monitored.map((m) {
                    final hasDiff = m.lastChanges.isNotEmpty;
                    final checked = DateTime.fromMillisecondsSinceEpoch(m.checkedAtMs);
                    final ts =
                        '${checked.day.toString().padLeft(2, '0')}/${checked.month.toString().padLeft(2, '0')}/${checked.year} ${checked.hour.toString().padLeft(2, '0')}:${checked.minute.toString().padLeft(2, '0')}';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GlassCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  hasDiff ? Icons.warning_amber_rounded : Icons.verified_rounded,
                                  color: hasDiff ? const Color(0xFFFFB74D) : p.accent,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'खाता ${m.khata} • ${m.village.hindi} (${m.tehsil.hindi}, ${m.district.hindi})',
                                    style: TextStyle(
                                      color: p.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(Icons.search_rounded, size: 19, color: p.accent),
                                  tooltip: 'पॉप-अप में खोलें',
                                  onPressed: () => showGlobalSearchPopup(
                                    context,
                                    initialQuery: m.khata,
                                    initialDistrict: m.district,
                                    initialTehsil: m.tehsil,
                                    initialVillage: m.village,
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(Icons.delete_outline_rounded, size: 19, color: p.textSecondary),
                                  tooltip: 'हटाएं',
                                  onPressed: () async {
                                    await AppStore.removeMonitored(m.id);
                                    _reload();
                                  },
                                ),
                              ],
                            ),
                            Text(
                              '${m.ownerLabel.isNotEmpty ? "${m.ownerLabel} • " : ""}क्षेत्रफल: ${m.totalArea.toStringAsFixed(6)} हे. • खातेदार: ${m.ownerCount} • गाटा: ${m.khasraCount} • अंतिम जांच: $ts',
                              style: TextStyle(color: p.textSecondary, fontSize: 12),
                            ),
                            if (hasDiff) ...[
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  color: const Color(0xFFFFB74D).withValues(alpha: 0.14),
                                  border: Border.all(color: const Color(0xFFFFB74D).withValues(alpha: 0.45)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: m.lastChanges
                                      .map(
                                        (c) => Text(
                                          '• $c',
                                          style: TextStyle(
                                            color: p.textPrimary,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }),

                const SizedBox(height: 20),
                Text(
                  'पिन किए गए ग्राम (${_favVillages.length})',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.accent),
                ),
                const SizedBox(height: 8),
                if (_favVillages.isEmpty)
                  GlassCard(
                    child: Text('कोई ग्राम पिन नहीं है।', style: TextStyle(color: p.textSecondary)),
                  )
                else
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: _favVillages
                        .map(
                          (fv) => InputChip(
                            avatar: Icon(Icons.star_rounded, color: p.accent, size: 17),
                            label: Text('${fv.village.hindi} (${fv.tehsil.hindi})'),
                            onPressed: () => showGlobalSearchPopup(
                              context,
                              initialDistrict: fv.district,
                              initialTehsil: fv.tehsil,
                              initialVillage: fv.village,
                            ),
                            onDeleted: () async {
                              await AppStore.toggleFavoriteVillage(fv);
                              _reload();
                            },
                          ),
                        )
                        .toList(),
                  ),

                const SizedBox(height: 20),
                Text(
                  'पिन किए गए खातेदार (${_favOwners.length})',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.accent),
                ),
                const SizedBox(height: 8),
                if (_favOwners.isEmpty)
                  GlassCard(
                    child: Text('कोई खातेदार पिन नहीं है।', style: TextStyle(color: p.textSecondary)),
                  )
                else
                  ..._favOwners.map(
                    (fo) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: GlassCard(
                        onTap: () => showGlobalSearchPopup(
                          context,
                          initialQuery: fo.name,
                          initialDistrict: fo.district,
                          initialTehsil: fo.tehsil,
                          initialVillage: fo.village,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Row(
                          children: [
                            Icon(Icons.star_rounded, color: p.accent, size: 18),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    fo.name,
                                    style: TextStyle(
                                      color: p.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${fo.father.isNotEmpty ? "पिता/पति: ${fo.father} • " : ""}${fo.village.hindi} (${fo.district.hindi})',
                                    style: TextStyle(color: p.textSecondary, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.close_rounded, size: 18, color: p.textSecondary),
                              onPressed: () async {
                                await AppStore.toggleFavoriteOwner(fo);
                                _reload();
                              },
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
    );
  }
}
