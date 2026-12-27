/// Native India Post PIN Code & Post Office Lookup Screen.
import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/citizen_apis.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';

class PostalPinScreen extends StatefulWidget {
  const PostalPinScreen({super.key});

  @override
  State<PostalPinScreen> createState() => _PostalPinScreenState();
}

class _PostalPinScreenState extends State<PostalPinScreen> {
  final TextEditingController _queryCtrl = TextEditingController();
  List<PostOfficeItem> _results = [];
  bool _loading = false;
  bool _searched = false;
  String? _error;

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _queryCtrl.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _loading = true;
      _searched = true;
      _error = null;
    });
    try {
      final list = await PostalPinApi.search(q);
      if (!mounted) return;
      setState(() => _results = list);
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
    return Scaffold(
      appBar: const GlassAppBar(title: 'डाकघर / PIN कोड खोज'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            children: [
              GlassCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _queryCtrl,
                        onSubmitted: (_) => _search(),
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: '6 अंकों का PIN कोड या डाकघर का नाम',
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
              ),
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
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${item.branchType} • ${item.deliveryStatus}',
                          style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'ब्लॉक: ${item.block.isEmpty ? '-' : item.block} • जिला: ${item.district} • ${item.state}',
                          style: TextStyle(fontSize: 13, color: p.textPrimary),
                        ),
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
    );
  }
}
