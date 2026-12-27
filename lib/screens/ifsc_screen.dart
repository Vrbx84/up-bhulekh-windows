/// Native Bank IFSC / Branch Lookup Screen (Razorpay Public API).
import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/citizen_apis.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';

class IfscScreen extends StatefulWidget {
  const IfscScreen({super.key});

  @override
  State<IfscScreen> createState() => _IfscScreenState();
}

class _IfscScreenState extends State<IfscScreen> {
  final TextEditingController _codeCtrl = TextEditingController();
  IfscInfo? _result;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.length != 11) {
      setState(() => _error = 'सही 11 अंकों का IFSC कोड दर्ज करें।');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });
    try {
      final info = await IfscApi.lookup(code);
      if (!mounted) return;
      setState(() => _result = info);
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
    final info = _result;
    final modes = <String>[
      if (info?.upi == true) 'UPI ✓',
      if (info?.imps == true) 'IMPS ✓',
      if (info?.neft == true) 'NEFT ✓',
      if (info?.rtgs == true) 'RTGS ✓',
    ];

    return Scaffold(
      appBar: const GlassAppBar(title: 'बैंक IFSC / शाखा खोज'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            children: [
              GlassCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _codeCtrl,
                        textCapitalization: TextCapitalization.characters,
                        maxLength: 11,
                        onSubmitted: (_) => _lookup(),
                        decoration: const InputDecoration(
                          isDense: true,
                          counterText: '',
                          labelText: '11 अंकों का IFSC कोड',
                          prefixIcon: Icon(Icons.account_balance_rounded),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      onPressed: _loading ? null : _lookup,
                      icon: const Icon(Icons.search_rounded, size: 18),
                      label: Text(_loading ? 'खोज जारी...' : 'विवरण देखें'),
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13)),
              ],
              if (info != null) ...[
                const SizedBox(height: 14),
                GlassCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        info.bank,
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.accent),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'शाखा: ${info.branch}',
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: p.textPrimary),
                      ),
                      const SizedBox(height: 6),
                      Text('IFSC: ${info.ifsc}', style: TextStyle(fontSize: 14, color: p.textPrimary)),
                      if (info.micr.isNotEmpty)
                        Text('MICR: ${info.micr}', style: TextStyle(fontSize: 13.5, color: p.textSecondary)),
                      if (info.address.isNotEmpty)
                        Text('पता: ${info.address}', style: TextStyle(fontSize: 13.5, color: p.textPrimary)),
                      Text(
                        'जिला/राज्य: ${info.district}, ${info.state}',
                        style: TextStyle(fontSize: 13.5, color: p.textSecondary),
                      ),
                      if (info.contact.isNotEmpty)
                        Text('संपर्क: ${info.contact}', style: TextStyle(fontSize: 13.5, color: p.textSecondary)),
                      if (modes.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          modes.join('   •   '),
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.accent),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
