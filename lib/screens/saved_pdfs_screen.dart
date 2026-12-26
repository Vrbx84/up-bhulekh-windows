/// Saved PDFs & Maps screen — reads Khatauni-*.pdf, RateList_*.pdf, Naksha_*.png from Downloads.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/windows_files.dart';

class SavedPdfsScreen extends StatefulWidget {
  const SavedPdfsScreen({super.key});

  @override
  State<SavedPdfsScreen> createState() => _SavedPdfsScreenState();
}

class _SavedPdfsScreenState extends State<SavedPdfsScreen> {
  List<File> _files = [];
  bool _loading = true;
  String? _dirPath;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final dir = await getSafeDownloadsDir();
      final list = <File>[];
      await for (final ent in dir.list()) {
        if (ent is File) {
          final name = p.basename(ent.path).toLowerCase();
          if (name.startsWith('khatauni') ||
              name.startsWith('ratelist') ||
              name.startsWith('naksha')) {
            if (name.endsWith('.pdf') || name.endsWith('.png') || name.endsWith('.txt')) {
              list.add(ent);
            }
          }
        }
      }
      list.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
      if (mounted) {
        setState(() {
          _dirPath = dir.path;
          _files = list;
        });
      }
    } catch (_) {} finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pTheme = ThemeScope.paletteOf(context);
    return Scaffold(
      appBar: GlassAppBar(
        title: 'सेव्ड PDF व नक्शे',
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: pTheme.bannerContent, size: 20),
            onPressed: _load,
            tooltip: 'रिफ्रेश',
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 840),
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _files.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: GlassCard(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Downloads फ़ोल्डर में अभी कोई सेव्ड Khatauni / Circle Rate PDF नहीं है।',
                              style: TextStyle(color: pTheme.textPrimary, fontSize: 15),
                              textAlign: TextAlign.center,
                            ),
                            if (_dirPath != null) ...[
                              const SizedBox(height: 6),
                              Text(_dirPath!, style: TextStyle(color: pTheme.textSecondary, fontSize: 12)),
                            ],
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(20),
                      itemCount: _files.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final f = _files[i];
                        final name = p.basename(f.path);
                        final sizeKb = (f.lengthSync() / 1024).toStringAsFixed(1);
                        final isPdf = name.toLowerCase().endsWith('.pdf');
                        return GlassCard(
                          onTap: () => openLocalFile(f.path),
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Icon(
                                isPdf ? Icons.picture_as_pdf_rounded : Icons.image_rounded,
                                color: isPdf ? const Color(0xFFEF5350) : pTheme.accent,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: TextStyle(
                                        color: pTheme.textPrimary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                    Text(
                                      '$sizeKb KB',
                                      style: TextStyle(color: pTheme.textSecondary, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.folder_open_rounded),
                                tooltip: 'फ़ोल्डर में दिखाएं',
                                onPressed: () => revealInFolder(f.path),
                              ),
                              FilledButton.tonalIcon(
                                onPressed: () => openLocalFile(f.path),
                                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                                label: const Text('खोलें'),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
        ),
      ),
    );
  }
}
