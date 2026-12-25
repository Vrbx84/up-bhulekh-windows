/// Offline Area Calculator / Unit Converter (Hectare <-> Sq.m / Sq.ft / Acre / Bigha / Biswa).
import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';

class ToolsScreen extends StatefulWidget {
  const ToolsScreen({super.key});

  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends State<ToolsScreen> {
  final _ctrl = TextEditingController(text: '1.0');
  String _unit = 'हेक्टेयर (Hectare)';

  static const _units = [
    'हेक्टेयर (Hectare)',
    'बीघा (UP अनुमानित)',
    'एकड़ (Acre)',
    'वर्ग मीटर (Sq. Meter)',
    'वर्ग फुट (Sq. Feet)',
  ];

  double get _hectares {
    final val = double.tryParse(_ctrl.text.trim()) ?? 0;
    switch (_unit) {
      case 'बीघा (UP अनुमानित)':
        return AreaConverter.bighaToHectare(val);
      case 'एकड़ (Acre)':
        return AreaConverter.acreToHectare(val);
      case 'वर्ग मीटर (Sq. Meter)':
        return AreaConverter.sqMeterToHectare(val);
      case 'वर्ग फुट (Sq. Feet)':
        return AreaConverter.sqFeetToHectare(val);
      default:
        return val;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final ha = _hectares;
    final rows = [
      MapEntry('हेक्टेयर (Hectare)', ha.toStringAsFixed(6)),
      MapEntry('वर्ग मीटर (Sq. Meter)', AreaConverter.hectareToSqMeter(ha).toStringAsFixed(2)),
      MapEntry('वर्ग फुट (Sq. Feet)', AreaConverter.hectareToSqFeet(ha).toStringAsFixed(2)),
      MapEntry('एकड़ (Acre)', AreaConverter.hectareToAcre(ha).toStringAsFixed(4)),
      MapEntry('बीघा (UP अनुमानित)', AreaConverter.hectareToBigha(ha).toStringAsFixed(4)),
      MapEntry('बिस्वा (UP अनुमानित)', AreaConverter.hectareToBiswa(ha).toStringAsFixed(2)),
    ];

    return Scaffold(
      appBar: const GlassAppBar(title: 'क्षेत्रफल कैलकुलेटर / यूनिट कनवर्टर'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GlassCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DropdownButtonFormField<String>(
                        value: _unit,
                        items: _units
                            .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                            .toList(),
                        onChanged: (v) => setState(() => _unit = v ?? _units.first),
                        decoration: const InputDecoration(labelText: 'इनपुट यूनिट चुनें'),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _ctrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'क्षेत्रफल डालें',
                          hintText: 'जैसे 0.6030',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ...rows.map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GlassCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              r.key,
                              style: TextStyle(fontSize: 14, color: p.textSecondary),
                            ),
                          ),
                          SelectableText(
                            r.value,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'नोट: UP में 1 हेक्टेयर ≈ 3.95369 पक्का बीघा (जिले के अनुसार थोड़ा अंतर हो सकता है)।',
                  style: TextStyle(fontSize: 12, color: p.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
