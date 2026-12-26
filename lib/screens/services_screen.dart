/// eDistrict status & Revenue Officer contact screens (port of Services.kt).
import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/screens/portal_browser_screen.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';

class EdistrictStatusScreen extends StatefulWidget {
  const EdistrictStatusScreen({super.key});

  @override
  State<EdistrictStatusScreen> createState() => _EdistrictStatusScreenState();
}

class _EdistrictStatusScreenState extends State<EdistrictStatusScreen> {
  final _srnCtrl = TextEditingController();

  @override
  void dispose() {
    _srnCtrl.dispose();
    super.dispose();
  }

  void _openUrl(String title, String url) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PortalBrowserScreen(title: title, url: url),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return Scaffold(
      appBar: const GlassAppBar(title: 'आय/जाति/निवास (Status)'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: GlassCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'अपना आवेदन संख्या / SRN डालें। ब्राउज़र में पोर्टल पर सिर्फ कैप्चा भरना बाकी रहेगा।',
                    style: TextStyle(fontSize: 15, color: p.textPrimary),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _srnCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'आवेदन संख्या / SRN',
                      hintText: 'जैसे 241730010012345',
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: FilledButton.icon(
                      onPressed: _srnCtrl.text.trim().isEmpty
                          ? null
                          : () {
                              final encoded =
                                  Uri.encodeQueryComponent(_srnCtrl.text.trim());
                              _openUrl(
                                'आवेदन स्थिति (eDistrict)',
                                'https://edistrict.up.gov.in/edistrict/showStatushome.aspx?application_no=$encoded',
                              );
                            },
                      icon: const Icon(Icons.open_in_new_rounded),
                      label: const Text('स्थिति देखें (ऐप के अंदर)'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 42,
                    child: OutlinedButton(
                      onPressed: () => _openUrl('ई-डिस्ट्रिक्ट पोर्टल', 'https://edistrict.up.gov.in/'),
                      child: const Text('ई-डिस्ट्रिक्ट पोर्टल खोलें'),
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

String _districtNicSlug(District d) {
  if (d.english == 'Mahrajganj') return 'maharajganj';
  if (d.english == 'Gautam Buddha Nagar') return 'gbnagar';
  return d.english.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
}

class OfficerContactsScreen extends StatefulWidget {
  const OfficerContactsScreen({super.key});

  @override
  State<OfficerContactsScreen> createState() => _OfficerContactsScreenState();
}

class _OfficerContactsScreenState extends State<OfficerContactsScreen> {
  District? _district;

  void _openUrl(String title, String url) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PortalBrowserScreen(title: title, url: url),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return Scaffold(
      appBar: const GlassAppBar(title: 'राजस्व अधिकारी संपर्क सूची'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'जिला चुनें — उस जिले के अधिकारियों (DM, ADM, SDM, तहसीलदार) की NIC संपर्क सूची खुलेगी।',
                  style: TextStyle(fontSize: 15, color: p.textPrimary),
                ),
                const SizedBox(height: 14),
                SelectField(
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
                    if (picked != null) setState(() => _district = picked);
                  },
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: FilledButton.icon(
                    onPressed: _district == null
                        ? null
                        : () => _openUrl(
                              'अधिकारी संपर्क - ${_district!.hindi}',
                              'https://${_districtNicSlug(_district!)}.nic.in/contact-directory/',
                            ),
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: const Text('संपर्क सूची खोलें'),
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  'राज्य स्तर की सहायता',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: p.accent,
                  ),
                ),
                const SizedBox(height: 10),
                GlassCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'भूलेख कंप्यूटर सेल, राजस्व परिषद, लखनऊ',
                        style: TextStyle(fontWeight: FontWeight.w700, color: p.textPrimary),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        'फोन: 0522-2217144',
                        style: TextStyle(color: p.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                GlassCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'वाद (RCCMS) सहायता',
                        style: TextStyle(fontWeight: FontWeight.w700, color: p.textPrimary),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        'ईमेल: rccms-up@gov.in',
                        style: TextStyle(color: p.textSecondary),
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
