/// UP Police Citizen Services Hub (Hybrid: native helplines + in-app WebView2 portals).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:up_bhulekh_windows/screens/portal_browser_screen.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';

class _PoliceHelpline {
  final String number;
  final String label;
  final String desc;
  const _PoliceHelpline(this.number, this.label, this.desc);
}

class _PolicePortal {
  final String title;
  final String subtitle;
  final String url;
  const _PolicePortal(this.title, this.subtitle, this.url);
}

class UpPoliceScreen extends StatelessWidget {
  const UpPoliceScreen({super.key});

  static const List<_PoliceHelpline> _helplines = [
    _PoliceHelpline('112', 'UP 112 आपातकालीन सेवा', 'पुलिस, एम्बुलेंस व फायर सहायता'),
    _PoliceHelpline('1090', 'वीमेन पावर लाइन', 'महिला सुरक्षा व शिकायत'),
    _PoliceHelpline('1930', 'साइबर क्राइम हेल्पलाइन', 'ऑनलाइन ठगी / फ्रॉड रिपोर्ट'),
    _PoliceHelpline('1076', 'मुख्यमंत्री हेल्पलाइन', 'शिकायत व समस्या निस्तारण'),
    _PoliceHelpline('181', 'महिला हेल्पलाइन', '24x7 महिला सहायता'),
    _PoliceHelpline('1098', 'चाइल्डलाइन', 'बच्चों की सुरक्षा व मदद'),
    _PoliceHelpline('108', 'एम्बुलेंस सेवा', 'आपातकालीन चिकित्सा सेवा'),
  ];

  static const List<_PolicePortal> _portals = [
    _PolicePortal('UP Police आधिकारिक पोर्टल', 'uppolice.gov.in मुख्य वेबसाइट', 'https://uppolice.gov.in/'),
    _PolicePortal('e-FIR दर्ज करें', 'अज्ञात अपराध की ऑनलाइन FIR (CCTNS)', 'https://cctnsup.gov.in/eFIR/login.aspx?cd=MQA3ADAA'),
    _PolicePortal('FIR देखें (View FIR)', 'दर्ज FIR की कॉपी देखें', 'https://cctnsup.gov.in/citizenportal/login.aspx?cd=MQA3ADEA'),
    _PolicePortal('ऑनलाइन शिकायत', 'CCTNS शिकायत पंजीकरण', 'https://cctnsup.gov.in/citizenportal/login.aspx?cd=MQA3ADUA'),
    _PolicePortal('चरित्र प्रमाण-पत्र', 'Character Verification', 'https://cctnsup.gov.in/citizenportal/login.aspx?cd=NAA0ADEANgA%3D'),
    _PolicePortal('किरायेदार / PG सत्यापन', 'Tenant / PG Verification', 'https://cctnsup.gov.in/citizenportal/login.aspx?cd=NAA0ADEANwA%3D'),
    _PolicePortal('कर्मचारी सत्यापन', 'Employee Verification', 'https://cctnsup.gov.in/citizenportal/login.aspx?cd=NAA0ADEAOQA%3D'),
  ];

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return Scaffold(
      appBar: const GlassAppBar(title: 'UP पुलिस जनहित सेवाएं'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            children: [
              Text(
                'आपातकालीन व नागरिक हेल्पलाइन',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.accent),
              ),
              const SizedBox(height: 10),
              ..._helplines.map(
                (h) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${h.number} — ${h.label}',
                                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.textPrimary),
                              ),
                              Text(h.desc, style: TextStyle(fontSize: 12, color: p.textSecondary)),
                            ],
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: h.number));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('नंबर कॉपी किया गया: ${h.number}')),
                            );
                          },
                          icon: const Icon(Icons.copy_rounded, size: 15),
                          label: const Text('कॉपी'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'ऑनलाइन जनहित पोर्टल (In-App WebView2)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.accent),
              ),
              const SizedBox(height: 10),
              ..._portals.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GlassCard(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PortalBrowserScreen(title: item.title, url: item.url),
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.textPrimary),
                              ),
                              Text(item.subtitle, style: TextStyle(fontSize: 12, color: p.textSecondary)),
                            ],
                          ),
                        ),
                        const Icon(Icons.open_in_new_rounded, size: 18),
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
