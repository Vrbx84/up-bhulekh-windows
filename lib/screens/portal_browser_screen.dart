/// Embedded Microsoft Edge WebView2 Browser + UP Government Portal Hub.
/// Lets any UP govt website run right inside the Windows app window,
/// with back/forward/reload, URL bar, and graceful external-browser fallback.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter_windows/webview_flutter_windows.dart';

class GovtPortal {
  final String title;
  final String subtitle;
  final String url;
  final IconData icon;

  const GovtPortal({
    required this.title,
    required this.subtitle,
    required this.url,
    required this.icon,
  });
}

const List<GovtPortal> upGovtPortals = [
  GovtPortal(
    title: 'PM-Kisan सम्मान निधि',
    subtitle: 'किसान किस्त व Beneficiary स्टेटस',
    url: 'https://pmkisan.gov.in/',
    icon: Icons.agriculture_rounded,
  ),
  GovtPortal(
    title: 'UP राशन कार्ड (FCS)',
    subtitle: 'राशन कार्ड सूची व पात्रता देखें',
    url: 'https://fcs.up.gov.in/',
    icon: Icons.rice_bowl_rounded,
  ),
  GovtPortal(
    title: 'जनसुनवाई / IGRS शिकायत',
    subtitle: 'ऑनलाइन शिकायत व निस्तारण स्थिति',
    url: 'https://jansunwai.up.nic.in/',
    icon: Icons.record_voice_over_rounded,
  ),
  GovtPortal(
    title: 'UP बिजली बिल (UPPCL)',
    subtitle: 'बिजली बिल देखें और भुगतान करें',
    url: 'https://uppcl.org/',
    icon: Icons.bolt_rounded,
  ),
  GovtPortal(
    title: 'eGramSwaraj / पंचायत',
    subtitle: 'ग्राम पंचायत कार्य व भुगतान रिपोर्ट',
    url: 'https://egramswaraj.gov.in/',
    icon: Icons.account_balance_rounded,
  ),
  GovtPortal(
    title: 'वोटर पोर्टल (ECI)',
    subtitle: 'मतदाता सूची, EPIC व फॉर्म स्थिति',
    url: 'https://voters.eci.gov.in/',
    icon: Icons.how_to_vote_rounded,
  ),
  GovtPortal(
    title: 'परिवार आईडी (Family ID)',
    subtitle: 'एक परिवार एक पहचान पंजीकरण व स्थिति',
    url: 'https://familyid.up.gov.in/',
    icon: Icons.family_restroom_rounded,
  ),
  GovtPortal(
    title: 'UP छात्रवृत्ति (Scholarship)',
    subtitle: 'छात्रवृत्ति आवेदन व भुगतान स्टेटस',
    url: 'https://scholarship.up.gov.in/',
    icon: Icons.school_rounded,
  ),
  GovtPortal(
    title: 'UP पेंशन पोर्टल (SSPY)',
    subtitle: 'वृद्धावस्था, विधवा व दिव्यांग पेंशन',
    url: 'https://sspy-up.gov.in/',
    icon: Icons.volunteer_activism_rounded,
  ),
  GovtPortal(
    title: 'UP रोजगार संगम (Sewayojan)',
    subtitle: 'सरकारी/प्राइवेट नौकरी व पंजीकरण',
    url: 'https://sewayojan.up.nic.in/',
    icon: Icons.work_rounded,
  ),
  GovtPortal(
    title: 'eDistrict / eSathi UP',
    subtitle: 'आय, जाति, निवास प्रमाण-पत्र सेवाएं',
    url: 'https://edistrict.up.gov.in/',
    icon: Icons.verified_user_rounded,
  ),
  GovtPortal(
    title: 'UP भूलेख (ऑफिशियल वेब)',
    subtitle: 'सीधा आधिकारिक पोर्टल खोलें',
    url: 'https://upbhulekh.gov.in/',
    icon: Icons.public_rounded,
  ),
];

class PortalBrowserScreen extends StatefulWidget {
  final String title;
  final String url;
  final String? hintBanner;

  const PortalBrowserScreen({
    super.key,
    required this.title,
    required this.url,
    this.hintBanner,
  });

  @override
  State<PortalBrowserScreen> createState() => _PortalBrowserScreenState();
}

class _PortalBrowserScreenState extends State<PortalBrowserScreen> {
  static bool _envInitialized = false;
  final WebviewController _controller = WebviewController();
  final List<StreamSubscription<dynamic>> _subs = [];
  bool _ready = false;
  bool _loading = true;
  String _currentUrl = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _currentUrl = widget.url;
    _init();
  }

  Future<void> _init() async {
    if (!Platform.isWindows) {
      if (mounted) {
        setState(() {
          _error = 'इन-ऐप WebView2 केवल Windows डेस्कटॉप पर उपलब्ध है।';
          _loading = false;
        });
      }
      return;
    }
    try {
      if (!_envInitialized) {
        try {
          final supportDir = await getApplicationSupportDirectory();
          final dataDir = Directory(p.join(supportDir.path, 'webview2_data'));
          if (!await dataDir.exists()) {
            await dataDir.create(recursive: true);
          }
          await WebviewController.initializeEnvironment(
            userDataPath: dataDir.path,
          );
        } catch (_) {
          // Environment may already be initialized or fall back to default path.
        }
        _envInitialized = true;
      }
      await _controller.initialize();
      await _controller.setBackgroundColor(Colors.white);
      await _controller.setPopupWindowPolicy(WebviewPopupWindowPolicy.allow);

      _subs.add(_controller.url.listen((u) {
        if (mounted && u.isNotEmpty) {
          setState(() => _currentUrl = u);
        }
      }));
      _subs.add(_controller.loadingState.listen((state) {
        if (!mounted) return;
        setState(() {
          _loading = state == LoadingState.loading;
        });
      }));

      await _controller.loadUrl(widget.url);
      if (!mounted) return;
      setState(() {
        _ready = true;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error =
            'इन-ऐप ब्राउज़र (Edge WebView2) लोड नहीं हो सका। आप इसे बाहरी ब्राउज़र में खोल सकते हैं।\n($e)';
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    if (_ready) {
      _controller.dispose();
    }
    super.dispose();
  }

  Future<void> _openExternal() async {
    final target = _currentUrl.isNotEmpty ? _currentUrl : widget.url;
    await launchUrl(Uri.parse(target), mode: LaunchMode.externalApplication);
  }

  Future<void> _printPage() async {
    if (!_ready) return;
    try {
      await _controller.executeScript('window.print();');
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyP, control: true): _printPage,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: GlassAppBar(
        title: widget.title,
        actions: [
          if (_ready) ...[
            IconButton(
              icon: Icon(Icons.arrow_back_ios_new_rounded, color: p.bannerContent, size: 16),
              tooltip: 'पीछे',
              onPressed: () => _controller.goBack(),
            ),
            IconButton(
              icon: Icon(Icons.arrow_forward_ios_rounded, color: p.bannerContent, size: 16),
              tooltip: 'आगे',
              onPressed: () => _controller.goForward(),
            ),
            IconButton(
              icon: Icon(Icons.refresh_rounded, color: p.bannerContent, size: 19),
              tooltip: 'रीलोड',
              onPressed: () => _controller.reload(),
            ),
            IconButton(
              icon: Icon(Icons.print_rounded, color: p.bannerContent, size: 19),
              tooltip: 'ओरिजिनल पेज प्रिंट / PDF सेव (Ctrl+P)',
              onPressed: _printPage,
            ),
          ],
          IconButton(
            icon: Icon(Icons.open_in_new_rounded, color: p.bannerContent, size: 18),
            tooltip: 'बाहरी ब्राउज़र में खोलें',
            onPressed: _openExternal,
          ),
        ],
      ),
      body: Column(
        children: [
          if (_loading)
            LinearProgressIndicator(minHeight: 2.5, color: p.accent),
          if (widget.hintBanner != null && widget.hintBanner!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.accent.withValues(alpha: 0.35)),
                ),
                child: SelectableText(
                  widget.hintBanner!,
                  style: TextStyle(fontSize: 12, color: p.textPrimary, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          if (_currentUrl.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: p.cardTop.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.fieldBorder.withValues(alpha: 0.4)),
                ),
                child: SelectableText(
                  _currentUrl,
                  maxLines: 1,
                  style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                ),
              ),
            ),
          Expanded(
            child: _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: GlassCard(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.web_asset_off_rounded, color: p.accent, size: 40),
                              const SizedBox(height: 12),
                              Text(
                                _error!,
                                style: TextStyle(color: p.textPrimary, fontSize: 13.5),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 10,
                                children: [
                                  FilledButton.icon(
                                    onPressed: _openExternal,
                                    icon: const Icon(Icons.open_in_new_rounded),
                                    label: const Text('ब्राउज़र में खोलें'),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () {
                                      setState(() {
                                        _error = null;
                                        _loading = true;
                                      });
                                      _init();
                                    },
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: const Text('फिर से कोशिश'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  )
                : !_ready
                    ? const Center(child: CircularProgressIndicator())
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Webview(_controller),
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

class PortalHubScreen extends StatelessWidget {
  const PortalHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    return Scaffold(
      appBar: const GlassAppBar(title: 'यूपी सरकारी पोर्टल हब (In-App)'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'सभी प्रमुख सरकारी पोर्टल्स — बिना अलग ब्राउज़र खोले सीधे ऐप के अंदर चलाएं (Edge WebView2):',
                  style: TextStyle(fontSize: 14, color: p.textSecondary),
                ),
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 780
                        ? 3
                        : constraints.maxWidth >= 480
                            ? 2
                            : 1;
                    const spacing = 12.0;
                    final cardW = (constraints.maxWidth - spacing * (cols - 1)) / cols;
                    return Wrap(
                      spacing: spacing,
                      runSpacing: spacing,
                      children: upGovtPortals.map((portal) {
                        return SizedBox(
                          width: cardW,
                          child: GlassCard(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => PortalBrowserScreen(
                                  title: portal.title,
                                  url: portal.url,
                                ),
                              ),
                            ),
                            padding: const EdgeInsets.all(15),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(11),
                                    color: p.accent.withValues(alpha: 0.14),
                                  ),
                                  child: Icon(portal.icon, color: p.accent, size: 21),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        portal.title,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        portal.subtitle,
                                        style: TextStyle(
                                          fontSize: 11.8,
                                          color: p.textSecondary,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
