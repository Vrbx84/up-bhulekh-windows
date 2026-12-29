/// Hybrid Bank IFSC / Branch Lookup Screen.
/// Supports BOTH exact 11-char IFSC lookup AND offline search by bank/branch/district name!
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:up_bhulekh_windows/api/citizen_apis.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/offline_dbs.dart';
import 'package:up_bhulekh_windows/utils/records_vault.dart';

class IfscScreen extends StatefulWidget {
  const IfscScreen({super.key});

  @override
  State<IfscScreen> createState() => _IfscScreenState();
}

class _IfscScreenState extends State<IfscScreen> {
  final TextEditingController _codeCtrl = TextEditingController();
  final FocusNode _codeFocus = FocusNode();
  List<IfscInfo> _results = [];
  bool _loading = false;
  String? _error;
  String _sourceLabel = '';
  int? _offlineCount;

  @override
  void initState() {
    super.initState();
    OfflineIfscDb.count().then((c) {
      if (mounted) setState(() => _offlineCount = c);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    final q = _codeCtrl.text.trim();
    if (q.length < 2) {
      setState(() => _error = 'IFSC कोड या बैंक/शाखा/जिला का नाम लिखें।');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _results = [];
      _sourceLabel = '';
    });
    try {
      final isExactIfsc = q.length == 11 && RegExp(r'^[A-Za-z]{4}0[A-Za-z0-9]{6}$').hasMatch(q);
      if (isExactIfsc) {
        final local = await OfflineIfscDb.lookup(q);
        if (local != null) {
          if (!mounted) return;
          setState(() {
            _results = [local];
            _sourceLabel = 'ऑफ़लाइन बैंक डेटाबेस (0ms)';
          });
          return;
        }
        final live = await IfscApi.lookup(q);
        if (!mounted) return;
        setState(() {
          _results = [live];
          _sourceLabel = 'लाइव Razorpay IFSC API';
        });
        return;
      }

      // Multi-branch offline search by bank / branch / district
      final list = await OfflineIfscDb.search(q);
      if (!mounted) return;
      setState(() {
        _results = list;
        _sourceLabel = 'ऑफ़लाइन खोज (${list.length} शाखाएँ मिलीं)';
        if (list.isEmpty) {
          _error = 'इस नाम से कोई बैंक शाखा नहीं मिली।';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Bad state: ', ''));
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
            _codeFocus.requestFocus(),
      },
      child: Focus(
        autofocus: false,
        child: Scaffold(
          appBar: const GlassAppBar(title: 'बैंक IFSC / शाखा खोज (ऑफ़लाइन + लाइव)'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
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
                            controller: _codeCtrl,
                            focusNode: _codeFocus,
                            onSubmitted: (_) => _lookup(),
                            decoration: const InputDecoration(
                              isDense: true,
                              labelText: 'IFSC कोड या बैंक + जिला / शाखा नाम लिखें',
                              hintText: 'जैसे: SBIN0000123 या SBI Pratapgarh',
                              prefixIcon: Icon(Icons.account_balance_rounded),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton.icon(
                          onPressed: _loading ? null : _lookup,
                          icon: const Icon(Icons.search_rounded, size: 18),
                          label: Text(_loading ? 'खोज जारी...' : 'खोजें'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _offlineCount != null
                          ? '✓ संपूर्ण भारत बैंक डेटाबेस तैयार: $_offlineCount शाखाएँ (नाम व IFSC दोनों से ऑफ़लाइन खोजें)'
                          : 'ऑफ़लाइन बैंक IFSC डेटाबेस लोड हो रहा है...',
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
              const SizedBox(height: 12),
              ..._results.map((info) {
                final modes = <String>[
                  if (info.upi) 'UPI ✓',
                  if (info.imps) 'IMPS ✓',
                  if (info.neft) 'NEFT ✓',
                  if (info.rtgs) 'RTGS ✓',
                ];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                info.bank,
                                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: p.accent),
                              ),
                            ),
                            IconButton(
                              tooltip: 'वॉल्ट में सेव करें',
                              icon: Icon(Icons.bookmark_add_rounded, size: 18, color: p.accent),
                              onPressed: () async {
                                await RecordsVault.add(
                                  category: 'pin_ifsc',
                                  title: '${info.bank} (${info.ifsc})',
                                  subtitle: '${info.branch} • ${info.district}, ${info.state}',
                                  details: 'MICR: ${info.micr} • पता: ${info.address} • संपर्क: ${info.contact}',
                                );
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('बैंक IFSC रिकॉर्ड वॉल्ट में सेव हुआ।')),
                                  );
                                }
                              },
                            ),
                            IconButton(
                              tooltip: 'IFSC कॉपी करें',
                              icon: Icon(Icons.copy_rounded, size: 18, color: p.textSecondary),
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: info.ifsc));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('${info.ifsc} कॉपी हुआ।')),
                                );
                              },
                            ),
                          ],
                        ),
                        Text(
                          'शाखा: ${info.branch}',
                          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.textPrimary),
                        ),
                        const SizedBox(height: 4),
                        SelectableText(
                          'IFSC: ${info.ifsc}${info.micr.isNotEmpty ? '   •   MICR: ${info.micr}' : ''}',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.textPrimary),
                        ),
                        if (info.address.isNotEmpty)
                          Text('पता: ${info.address}', style: TextStyle(fontSize: 13, color: p.textPrimary)),
                        Text(
                          'जिला/राज्य: ${info.district}, ${info.state}',
                          style: TextStyle(fontSize: 12.8, color: p.textSecondary),
                        ),
                        if (info.contact.isNotEmpty)
                          Text('संपर्क: ${info.contact}', style: TextStyle(fontSize: 12.5, color: p.textSecondary)),
                        if (modes.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            modes.join('   •   '),
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.accent),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
        ),
      ),
    );
  }
}
