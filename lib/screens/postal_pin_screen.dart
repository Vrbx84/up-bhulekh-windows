/// Hybrid India Post PIN Code & Post Office Lookup Screen.
/// Uses bundled Offline All-India DB (`pincode_in.tsv.gz`) first for 0ms search,
/// with automatic online fallback to api.postalpincode.in.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:up_bhulekh_windows/api/citizen_apis.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/offline_dbs.dart';
import 'package:up_bhulekh_windows/utils/records_vault.dart';

class PostalPinScreen extends StatefulWidget {
  const PostalPinScreen({super.key});

  @override
  State<PostalPinScreen> createState() => _PostalPinScreenState();
}

class _PostalPinScreenState extends State<PostalPinScreen> {
  final TextEditingController _queryCtrl = TextEditingController();
  final FocusNode _queryFocus = FocusNode();
  List<PostOfficeItem> _results = [];
  bool _loading = false;
  bool _searched = false;
  String? _error;
  String _sourceLabel = '';
  int? _offlineCount;

  @override
  void initState() {
    super.initState();
    OfflinePostalDb.count().then((c) {
      if (mounted) setState(() => _offlineCount = c);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    _queryFocus.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _queryCtrl.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _loading = true;
      _searched = true;
      _error = null;
      _sourceLabel = '';
    });
    try {
      // 1. Instant Offline DB lookup
      final local = await OfflinePostalDb.search(q);
      if (local.isNotEmpty) {
        if (!mounted) return;
        setState(() {
          _results = local;
          _sourceLabel = 'ऑफ़लाइन डेटाबेस (${local.length} परिणाम • 0ms)';
        });
        return;
      }
      // 2. Fallback to live India Post API
      final live = await PostalPinApi.search(q);
      if (!mounted) return;
      setState(() {
        _results = live;
        _sourceLabel = 'लाइव इंडिया पोस्ट API (${live.length} परिणाम)';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _results = [];
        _error = 'जानकारी लोड नहीं हुई: $e';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
            _queryFocus.requestFocus(),
      },
      child: Focus(
        autofocus: false,
        child: Scaffold(
          appBar: const GlassAppBar(title: 'डाकघर / PIN कोड खोज (ऑफ़लाइन + लाइव)'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            children: [
              GlassCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _queryCtrl,
                            focusNode: _queryFocus,
                            onSubmitted: (_) => _search(),
                            decoration: const InputDecoration(
                              isDense: true,
                              labelText: '6 अंकों का PIN कोड या डाकघर / जिला का नाम',
                              prefixIcon: Icon(Icons.local_post_office_rounded),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton.icon(
                          onPressed: _loading ? null : _search,
                          icon: const Icon(Icons.search_rounded, size: 18),
                          label: Text(_loading ? 'खोज जारी...' : 'खोजें'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _offlineCount != null
                          ? '✓ संपूर्ण भारत ऑफ़लाइन डेटाबेस तैयार: $_offlineCount डाकघर (इंटरनेट बिना भी काम करेगा)'
                          : 'ऑफ़लाइन India Post डेटाबेस लोड हो रहा है...',
                      style: TextStyle(fontSize: 11.8, color: p.textSecondary),
                    ),
                  ],
                ),
              ),
              if (_sourceLabel.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  _sourceLabel,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.accent),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
              ],
              if (_searched && !_loading && _error == null && _results.isEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'कोई डाकघर / PIN कोड परिणाम नहीं मिला।',
                  style: TextStyle(color: p.textSecondary, fontSize: 13.5),
                ),
              ],
              const SizedBox(height: 12),
              ..._results.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.name,
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.textPrimary),
                              ),
                            ),
                            Text(
                              item.pincode,
                              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.accent),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'वॉल्ट में सेव करें',
                              icon: Icon(Icons.bookmark_add_rounded, size: 17, color: p.accent),
                              onPressed: () async {
                                await RecordsVault.add(
                                  category: 'pin_ifsc',
                                  title: '${item.name} (${item.pincode})',
                                  subtitle: '${item.district}, ${item.state}',
                                  details: 'ब्लॉक/तहसील: ${item.block} • डिवीजन: ${item.division} • ${item.deliveryStatus}',
                                );
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('डाकघर रिकॉर्ड वॉल्ट में सेव हुआ।')),
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${item.branchType} • ${item.deliveryStatus}',
                          style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'ब्लॉक/तहसील: ${item.block.isEmpty ? '-' : item.block} • जिला: ${item.district} • ${item.state}',
                          style: TextStyle(fontSize: 13, color: p.textPrimary),
                        ),
                        if (item.division.isNotEmpty)
                          Text(
                            'डिवीजन: ${item.division}',
                            style: TextStyle(fontSize: 12, color: p.textSecondary),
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
