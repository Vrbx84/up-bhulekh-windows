/// Saved PDFs & Maps screen — reads Khatauni-*.pdf, RateList_*.pdf, Naksha_*.png, Draft_*.pdf from Downloads.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';
import 'package:up_bhulekh_windows/utils/windows_files.dart';

/// Testable filter helper matching saved Khatauni, Circle Rate, Naksha, and Draft files.
bool isSavedDocumentFileName(String fileName) {
  final name = p.basename(fileName).toLowerCase();
  final hasPrefix = name.startsWith('khatauni') ||
      name.startsWith('ratelist') ||
      name.startsWith('naksha') ||
      name.startsWith('draft');
  final hasExt = name.endsWith('.pdf') || name.endsWith('.png') || name.endsWith('.txt');
  return hasPrefix && hasExt;
}

class _SavedFileItem {
  final File file;
  final String name;
  final int sizeBytes;
  final DateTime modified;

  const _SavedFileItem({
    required this.file,
    required this.name,
    required this.sizeBytes,
    required this.modified,
  });
}

class SavedPdfsScreen extends StatefulWidget {
  const SavedPdfsScreen({super.key});

  @override
  State<SavedPdfsScreen> createState() => _SavedPdfsScreenState();
}

class _SavedPdfsScreenState extends State<SavedPdfsScreen> {
  List<_SavedFileItem> _files = [];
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
      final list = <_SavedFileItem>[];
      await for (final ent in dir.list()) {
        if (ent is File) {
          final name = p.basename(ent.path);
          if (isSavedDocumentFileName(name)) {
            final stat = await ent.stat();
            list.add(_SavedFileItem(
              file: ent,
              name: name,
              sizeBytes: stat.size,
              modified: stat.modified,
            ));
          }
        }
      }
      list.sort((a, b) => b.modified.compareTo(a.modified));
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
        title: 'सेव्ड PDF, ड्राफ़्ट व नक्शे',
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
                              'Downloads फ़ोल्डर में अभी कोई सेव्ड Khatauni / Circle Rate / Draft PDF नहीं है।',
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
                        final item = _files[i];
                        final name = item.name;
                        final sizeLabel = OfflineCache.formatSizeHi(item.sizeBytes);
                        final isPdf = name.toLowerCase().endsWith('.pdf');
                        final isDraft = name.toLowerCase().startsWith('draft');
                        return GlassCard(
                          onTap: () => openLocalFile(item.file.path),
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Icon(
                                isPdf ? Icons.picture_as_pdf_rounded : Icons.image_rounded,
                                color: isDraft
                                    ? pTheme.accent
                                    : (isPdf ? const Color(0xFFEF5350) : pTheme.accent),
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
                                      '$sizeLabel • ${OfflineCache.formatTimeAgoHi(item.modified.millisecondsSinceEpoch)}',
                                      style: TextStyle(color: pTheme.textSecondary, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.folder_open_rounded),
                                tooltip: 'फ़ोल्डर में दिखाएं',
                                onPressed: () => revealInFolder(item.file.path),
                              ),
                              FilledButton.tonalIcon(
                                onPressed: () => openLocalFile(item.file.path),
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
