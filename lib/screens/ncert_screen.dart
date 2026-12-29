/// Native NCERT Textbooks Browser (Hybrid: dynamic catalog + official chapter PDFs).
import 'package:flutter/material.dart';
import 'package:up_bhulekh_windows/api/ncert_api.dart';
import 'package:up_bhulekh_windows/screens/portal_browser_screen.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:url_launcher/url_launcher.dart';

class NcertScreen extends StatefulWidget {
  const NcertScreen({super.key});

  @override
  State<NcertScreen> createState() => _NcertScreenState();
}

class _NcertScreenState extends State<NcertScreen> {
  List<NcertBook> _catalog = const [];
  bool _loading = false;
  bool _fromCache = false;
  int _savedAtMs = 0;
  String? _error;

  ({int value, String label})? _selectedClass;
  String? _selectedSubject;
  NcertBook? _selectedBook;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool force = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await NcertApi.fetchCatalogWithCache(forceRefresh: force);
      if (!mounted) return;
      setState(() {
        _catalog = res.books;
        _fromCache = res.fromCache;
        _savedAtMs = res.savedAtMs;
        if (_catalog.isEmpty) {
          _error = 'पुस्तक सूची नहीं पढ़ी जा सकी। नीचे "वेबसाइट खोलें" का उपयोग करें।';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'NCERT सूची लोड नहीं हुई: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openExternal(String url) {
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  void _openInApp(String title, String url) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PortalBrowserScreen(title: title, url: url),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final classMap = <int, String>{};
    for (final b in _catalog) {
      classMap[b.classValue] = b.classLabel;
    }
    final classOptions = classMap.entries
        .map((e) => (value: e.key, label: e.value))
        .toList()
      ..sort((a, b) => a.value.compareTo(b.value));

    final subjectOptions = _selectedClass == null
        ? const <String>[]
        : (_catalog
            .where((b) => b.classValue == _selectedClass!.value)
            .map((b) => b.subject)
            .toSet()
            .toList()
          ..sort());

    final bookOptions = (_selectedClass == null || _selectedSubject == null)
        ? const <NcertBook>[]
        : (_catalog
            .where((b) =>
                b.classValue == _selectedClass!.value &&
                b.subject == _selectedSubject)
            .toList()
          ..sort((a, b) => a.title.compareTo(b.title)));

    final book = _selectedBook;

    return Scaffold(
      appBar: GlassAppBar(
        title: 'NCERT किताबें (PDF)',
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: p.bannerContent, size: 20),
            tooltip: 'सूची रिफ्रेश करें',
            onPressed: _loading ? null : () => _load(force: true),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'कक्षा, विषय और किताब चुनें — हर अध्याय की आधिकारिक PDF सीधे ncert.nic.in से खुलेगी।',
                  style: TextStyle(fontSize: 13.5, color: p.textSecondary),
                ),
                if (_fromCache && _savedAtMs > 0) ...[
                  const SizedBox(height: 8),
                  OfflineDataBadge(
                    savedAtMs: _savedAtMs,
                    onRefresh: _loading ? null : () => _load(force: true),
                  ),
                ],
                const SizedBox(height: 12),
                if (_loading) const LoadingBanner(text: 'NCERT पुस्तक सूची लोड हो रही है...'),
                if (_error != null) ...[
                  ErrorBanner(message: _error!, onRetry: () => _load(force: true)),
                  const SizedBox(height: 10),
                ],
                GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      SelectField(
                        label: 'कक्षा (Class)',
                        valueText: _selectedClass?.label ?? 'कक्षा चुनें',
                        enabled: classOptions.isNotEmpty,
                        onTap: () async {
                          final picked = await showSearchablePicker<({int value, String label})>(
                            context: context,
                            title: 'कक्षा चुनें',
                            items: classOptions,
                            labelOf: (c) => c.label,
                          );
                          if (picked != null) {
                            setState(() {
                              _selectedClass = picked;
                              _selectedSubject = null;
                              _selectedBook = null;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      SelectField(
                        label: 'विषय (Subject)',
                        valueText: _selectedSubject ?? 'विषय चुनें',
                        enabled: subjectOptions.isNotEmpty,
                        onTap: () async {
                          final picked = await showSearchablePicker<String>(
                            context: context,
                            title: 'विषय चुनें',
                            items: subjectOptions,
                            labelOf: (s) => s,
                          );
                          if (picked != null) {
                            setState(() {
                              _selectedSubject = picked;
                              _selectedBook = null;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      SelectField(
                        label: 'किताब (Book Title)',
                        valueText: _selectedBook?.title ?? 'किताब चुनें',
                        enabled: bookOptions.isNotEmpty,
                        onTap: () async {
                          final picked = await showSearchablePicker<NcertBook>(
                            context: context,
                            title: 'किताब चुनें',
                            items: bookOptions,
                            labelOf: (b) => b.title,
                          );
                          if (picked != null) {
                            setState(() => _selectedBook = picked);
                          }
                        },
                      ),
                    ],
                  ),
                ),
                if (book != null) ...[
                  const SizedBox(height: 16),
                  GlassCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          book.title,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: p.accent,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${book.classLabel} • ${book.subject} • कोड: ${book.bookCode}',
                          style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _openInApp(
                                '${book.title} — Prelims (PDF)',
                                book.prelimsPdfUrl,
                              ),
                              icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
                              label: const Text('प्रारंभिक (PDF ऐप में)'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _openExternal(book.fullBookZipUrl),
                              icon: const Icon(Icons.folder_zip_rounded, size: 17),
                              label: const Text('पूरी किताब (ZIP डाउनलोड)'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _openInApp(book.title, book.portalUrl),
                              icon: const Icon(Icons.public_rounded, size: 17),
                              label: const Text('पोर्टल पर खोलें'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'अध्याय PDF (सीधे ऐप के अंदर ncert.nic.in से खुलेंगी):',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var ch = 1; ch <= book.endChapter; ch++)
                              FilledButton.tonal(
                                onPressed: () => _openInApp(
                                  '${book.title} — अध्याय $ch',
                                  book.chapterPdfUrl(ch),
                                ),
                                child: Text('अध्याय $ch'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _openInApp('NCERT', NcertApi.portalUrl),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('NCERT आधिकारिक वेबसाइट खोलें'),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'नोट: सभी PDF सीधे ncert.nic.in से खुलती हैं; ऐप के अंदर कोई PDF बंडल नहीं की गई है।',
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
