/// Settings screen — 8 Liquid Glass theme presets + cache clearing + info.
import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/app_store.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String? _status;
  bool _checkingUpdate = false;
  UpdateInfo? _update;

  @override
  Widget build(BuildContext context) {
    final controller = ThemeScope.of(context);
    final p = controller.palette;
    return Scaffold(
      appBar: const GlassAppBar(title: 'सेटिंग / थीम'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Liquid Glass थीम चुनें (8 प्रीसेट)',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: p.accent,
                  ),
                ),
                const SizedBox(height: 12),
                ...AppThemePreset.values.map((preset) {
                  final active = controller.preset == preset;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GlassCard(
                      onTap: () => controller.setPreset(preset),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [preset.previewStart, preset.previewEnd],
                              ),
                              border: Border.all(color: Colors.white54),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  preset.titleHi,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: p.textPrimary,
                                  ),
                                ),
                                Text(
                                  preset.subtitleHi,
                                  style: TextStyle(fontSize: 12, color: p.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          if (active)
                            Icon(Icons.check_circle_rounded, color: p.accent, size: 22),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 16),
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'कैश व ऐप जानकारी',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.cloud_done_rounded, color: p.accent),
                        title: Text('डेटा स्रोत (लाइव पोर्टल्स)', style: TextStyle(color: p.textPrimary)),
                        subtitle: Text(
                          'upbhulekh.gov.in (PublicBhuApi), igrsup.gov.in, vaad.up.gov.in, upbhunaksha.gov.in',
                          style: TextStyle(color: p.textSecondary, fontSize: 12),
                        ),
                      ),
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.info_outline_rounded, color: p.accent),
                        title: Text('वर्ज़न', style: TextStyle(color: p.textPrimary)),
                        subtitle: Text(
                          'UP Info Hub 1.1.$kCurrentAppBuild (Android Vrbx84/up-bhulekh से पोर्ट किया गया)',
                          style: TextStyle(color: p.textSecondary, fontSize: 12),
                        ),
                      ),
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.warning_amber_rounded, color: p.accent),
                        title: Text('डिस्क्लेमर', style: TextStyle(color: p.textPrimary)),
                        subtitle: Text(
                          'अनऑफिशियल ऐप। कोर्ट/बैंक/सरकारी काम के लिए तहसील/CSC से प्रमाणित प्रति लें।',
                          style: TextStyle(color: p.textSecondary, fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () async {
                              await BhulekhApi.instance.clearCache();
                              setState(() => _status = 'API कैश व JWT साफ़ कर दिया गया।');
                            },
                            icon: const Icon(Icons.delete_sweep_rounded),
                            label: const Text('API कैश साफ़ करें'),
                          ),
                          FilledButton.icon(
                            onPressed: _checkingUpdate
                                ? null
                                : () async {
                                    setState(() {
                                      _checkingUpdate = true;
                                      _status = 'GitHub से नया वर्ज़न चेक हो रहा है...';
                                    });
                                    final info = await AppStore.checkForAppUpdate();
                                    if (!mounted) return;
                                    setState(() {
                                      _checkingUpdate = false;
                                      _update = info;
                                      if (info == null) {
                                        _status = 'अपडेट चेक नहीं हो सका (इंटरनेट जांचें)।';
                                      } else if (info.isNewer) {
                                        _status = 'नया अपडेट उपलब्ध है: ${info.tagName}!';
                                      } else {
                                        _status = 'आप पहले से नवीनतम वर्ज़न (v$kCurrentAppBuild) पर हैं।';
                                      }
                                    });
                                  },
                            icon: _checkingUpdate
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.system_update_rounded, size: 18),
                            label: const Text('अपडेट चेक करें'),
                          ),
                        ],
                      ),
                      if (_update != null && _update!.isNewer) ...[
                        const SizedBox(height: 10),
                        TextButton.icon(
                          onPressed: () {
                            final url = _update!.setupDownloadUrl ?? _update!.releaseUrl;
                            launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
                          },
                          icon: const Icon(Icons.download_rounded),
                          label: Text('${_update!.tagName} Setup (.exe) डाउनलोड करें'),
                        ),
                      ],
                      if (_status != null) ...[
                        const SizedBox(height: 8),
                        Text(_status!, style: TextStyle(color: p.accent, fontSize: 13)),
                      ],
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
