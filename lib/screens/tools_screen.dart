/// Offline Area Calculator (75 UP Districts) + UP Stamp Duty & Registration Fee Estimator.
import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/district_land_units.dart';

class ToolsScreen extends StatefulWidget {
  const ToolsScreen({super.key});

  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends State<ToolsScreen> {
  final _ctrl = TextEditingController(text: '1.0');
  final _valueCtrl = TextEditingController(text: '500000');
  String _unit = 'हेक्टेयर (Hectare)';
  String _districtCode = '173'; // प्रतापगढ़ default
  String _buyerType = 'male'; // male | joint | female

  static const _units = [
    'हेक्टेयर (Hectare)',
    'पक्का बीघा (UP मानक)',
    'कच्चा बीघा (1/3 पक्का)',
    'एकड़ (Acre)',
    'वर्ग मीटर (Sq. Meter)',
    'वर्ग फुट (Sq. Feet)',
  ];

  DistrictLandUnitProfile get _profile => DistrictLandUnits.byCode(_districtCode);

  double get _hectares {
    final val = double.tryParse(_ctrl.text.trim()) ?? 0;
    switch (_unit) {
      case 'पक्का बीघा (UP मानक)':
        return _profile.bighaToHectare(val, kachcha: false);
      case 'कच्चा बीघा (1/3 पक्का)':
        return _profile.bighaToHectare(val, kachcha: true);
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
    _valueCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final prof = _profile;
    final ha = _hectares;
    final rows = [
      MapEntry('हेक्टेयर (Hectare)', ha.toStringAsFixed(6)),
      MapEntry('वर्ग मीटर (Sq. Meter)', AreaConverter.hectareToSqMeter(ha).toStringAsFixed(2)),
      MapEntry('वर्ग फुट (Sq. Feet)', AreaConverter.hectareToSqFeet(ha).toStringAsFixed(2)),
      MapEntry('एकड़ (Acre)', AreaConverter.hectareToAcre(ha).toStringAsFixed(4)),
      MapEntry('पक्का बीघा (${prof.districtHindi})', (ha * prof.hectareToPuccaBigha).toStringAsFixed(4)),
      MapEntry('कच्चा बीघा (1/3 पक्का)', (ha * prof.hectareToKachchaBigha).toStringAsFixed(4)),
      MapEntry('बिस्वा / कट्ठा (20/बीघा)', (ha * prof.hectareToBiswa).toStringAsFixed(2)),
      MapEntry('डिसमिल (Dismil)', (ha * prof.hectareToDismil).toStringAsFixed(2)),
    ];

    final marketVal = double.tryParse(_valueCtrl.text.replaceAll(',', '').trim()) ?? 0;
    final stamp = DistrictLandUnits.estimateStampDuty(
      marketValueInr: marketVal,
      femaleBuyer: _buyerType == 'female',
      jointMaleFemale: _buyerType == 'joint',
    );

    return Scaffold(
      appBar: const GlassAppBar(title: 'क्षेत्रफल व स्टाम्प कैलकुलेटर (75 जिले)'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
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
                        value: _districtCode,
                        isExpanded: true,
                        items: DistrictLandUnits.all
                            .map((d) => DropdownMenuItem(
                                  value: d.districtCode,
                                  child: Text('${d.districtHindi} (${d.districtEnglish})'),
                                ))
                            .toList(),
                        onChanged: (v) => setState(() => _districtCode = v ?? '173'),
                        decoration: const InputDecoration(labelText: 'UP जिला चुनें (ऑफ़लाइन 75 जिले)'),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'क्षेत्र: ${prof.region} • ${prof.localNote}',
                        style: TextStyle(fontSize: 12, color: p.textSecondary),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _unit,
                              isExpanded: true,
                              items: _units
                                  .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                                  .toList(),
                              onChanged: (v) => setState(() => _unit = v ?? _units.first),
                              decoration: const InputDecoration(labelText: 'इनपुट यूनिट चुनें'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _ctrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'क्षेत्रफल डालें',
                                hintText: 'जैसे 0.6030',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                ...rows.map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: GlassCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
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
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    'UP रजिस्ट्री स्टाम्प ड्यूटी व शुल्क अनुमानक (ऑफ़लाइन)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.accent),
                  ),
                ),
                GlassCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _valueCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'संपत्ति मूल्य / सर्किल रेट वैल्यू (₹)',
                          prefixIcon: Icon(Icons.currency_rupee_rounded),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('पुरुष (7%)'),
                            selected: _buyerType == 'male',
                            onSelected: (_) => setState(() => _buyerType = 'male'),
                          ),
                          ChoiceChip(
                            label: const Text('संयुक्त (6.5%)'),
                            selected: _buyerType == 'joint',
                            onSelected: (_) => setState(() => _buyerType = 'joint'),
                          ),
                          ChoiceChip(
                            label: const Text('महिला (6%)'),
                            selected: _buyerType == 'female',
                            onSelected: (_) => setState(() => _buyerType = 'female'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('स्टाम्प ड्यूटी (${stamp['stampRatePercent']!.toStringAsFixed(1)}%)',
                              style: TextStyle(color: p.textSecondary)),
                          Text('₹ ${stamp['stampDuty']!.toStringAsFixed(0)}',
                              style: TextStyle(fontWeight: FontWeight.w700, color: p.textPrimary)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('रजिस्ट्रेशन शुल्क (1%)', style: TextStyle(color: p.textSecondary)),
                          Text('₹ ${stamp['registrationFee']!.toStringAsFixed(0)}',
                              style: TextStyle(fontWeight: FontWeight.w700, color: p.textPrimary)),
                        ],
                      ),
                      const Divider(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('कुल अनुमानित खर्च',
                              style: TextStyle(fontWeight: FontWeight.w700, color: p.accent)),
                          SelectableText(
                            '₹ ${stamp['total']!.toStringAsFixed(0)}',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: p.accent,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'नोट: यह सामान्य मार्गदर्शन है; अंतिम शुल्क IGRSUP/SRO के लागू नियमों और महिला छूट सीमा के अनुसार बदल सकता है।',
                        style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                      ),
                    ],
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
