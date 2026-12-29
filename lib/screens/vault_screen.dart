/// Local Saved Records Vault Screen — Search, Filter, Add Note, Backup/Restore (.json / .csv).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/hindi_matcher.dart';
import 'package:up_bhulekh_windows/utils/records_vault.dart';
import 'package:up_bhulekh_windows/utils/windows_files.dart';

class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  List<VaultEntry> _entries = [];
  String _selectedCat = 'all';
  bool _loading = true;

  static const _categories = [
    MapEntry('all', 'सभी'),
    MapEntry('khatauni', 'खतौनी'),
    MapEntry('weather', 'मौसम'),
    MapEntry('mandi', 'मंडी'),
    MapEntry('pin_ifsc', 'PIN/IFSC'),
    MapEntry('vaad', 'वाद'),
    MapEntry('note', 'नोट'),
  ];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final data = await RecordsVault.loadAll();
    if (!mounted) return;
    setState(() {
      _entries = data;
      _loading = false;
    });
  }

  List<VaultEntry> get _filtered {
    final q = _searchCtrl.text.trim();
    return _entries.where((e) {
      if (_selectedCat != 'all' && e.category != _selectedCat) return false;
      if (q.isEmpty) return true;
      return HindiMatcher.matches(q, e.title) ||
          HindiMatcher.matches(q, e.subtitle) ||
          HindiMatcher.matches(q, e.details) ||
          HindiMatcher.matches(q, e.categoryLabelHi);
    }).toList();
  }

  Future<void> _addNoteDialog() async {
    final titleCtrl = TextEditingController();
    final subCtrl = TextEditingController();
    final detailCtrl = TextEditingController();
    String cat = 'note';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('नया रिकॉर्ड / नोट सेव करें'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: cat,
                    decoration: const InputDecoration(labelText: 'श्रेणी'),
                    items: _categories
                        .where((c) => c.key != 'all')
                        .map((c) => DropdownMenuItem(value: c.key, child: Text(c.value)))
                        .toList(),
                    onChanged: (v) => setD(() => cat = v ?? 'note'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'शीर्षक (ज़रूरी)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: subCtrl,
                    decoration: const InputDecoration(labelText: 'गाँव / खाता / संदर्भ'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: detailCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'विवरण / नोट्स'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('रद्द')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('सेव करें')),
          ],
        ),
      ),
    );

    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      await RecordsVault.add(
        category: cat,
        title: titleCtrl.text,
        subtitle: subCtrl.text,
        details: detailCtrl.text,
      );
      await _reload();
    }
    titleCtrl.dispose();
    subCtrl.dispose();
    detailCtrl.dispose();
  }

  Future<void> _importDialog() async {
    final jsonCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('बैकअप रीस्टोर (JSON पेस्ट करें)'),
        content: SizedBox(
          width: 460,
          child: TextField(
            controller: jsonCtrl,
            maxLines: 8,
            decoration: const InputDecoration(
              labelText: 'UP Info Hub Vault JSON',
              hintText: '{"entries": [...]}',
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('रद्द')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('इम्पोर्ट')),
        ],
      ),
    );

    if (ok == true && jsonCtrl.text.trim().isNotEmpty) {
      try {
        final added = await RecordsVault.importFromJsonString(jsonCtrl.text);
        await _reload();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$added नए रिकॉर्ड सफलतापूर्वक रीस्टोर हुए।')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('JSON त्रुटि: $e')),
          );
        }
      }
    }
    jsonCtrl.dispose();
  }

  Future<void> _exportBackup({required bool asCsv}) async {
    try {
      final file = await RecordsVault.saveBackupToDownloads(asCsv: asCsv);
      await revealInFolder(file.path);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('बैकअप सेव हुआ: ${file.path}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('बैकअप त्रुटि: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final items = _filtered;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
            _searchFocus.requestFocus(),
      },
      child: Focus(
        autofocus: false,
        child: Scaffold(
          appBar: GlassAppBar(
        title: 'सेव्ड रिकॉर्ड्स वॉल्ट (${_entries.length})',
        actions: [
          IconButton(
            tooltip: 'JSON बैकअप डाउनलोड',
            icon: Icon(Icons.download_rounded, color: p.bannerContent),
            onPressed: () => _exportBackup(asCsv: false),
          ),
          IconButton(
            tooltip: 'Excel CSV एक्सपोर्ट',
            icon: Icon(Icons.table_chart_rounded, color: p.bannerContent),
            onPressed: () => _exportBackup(asCsv: true),
          ),
          IconButton(
            tooltip: 'JSON रीस्टोर / इम्पोर्ट',
            icon: Icon(Icons.upload_rounded, color: p.bannerContent),
            onPressed: _importDialog,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addNoteDialog,
        icon: const Icon(Icons.add_rounded),
        label: const Text('नया रिकॉर्ड'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GlassCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _searchCtrl,
                        focusNode: _searchFocus,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: 'वॉल्ट में खोजें (हिंदी या English)',
                          prefixIcon: Icon(Icons.search_rounded, color: p.accent),
                          suffixIcon: _searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded),
                                  onPressed: () => setState(() => _searchCtrl.clear()),
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: _categories.map((c) {
                          final sel = _selectedCat == c.key;
                          return ChoiceChip(
                            label: Text(c.value),
                            selected: sel,
                            onSelected: (_) => setState(() => _selectedCat = c.key),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : items.isEmpty
                          ? Center(
                              child: GlassCard(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  'अभी कोई रिकॉर्ड सेव नहीं है।\n"नया रिकॉर्ड" दबाकर खतौनी, वाद, मौसम या नोट्स जोड़ें।',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: p.textSecondary, fontSize: 14),
                                ),
                              ),
                            )
                          : ListView.separated(
                              itemCount: items.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 10),
                              itemBuilder: (context, i) {
                                final e = items[i];
                                return GlassCard(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: p.accent.withValues(alpha: 0.16),
                                              borderRadius: BorderRadius.circular(50),
                                            ),
                                            child: Text(
                                              e.categoryLabelHi,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: p.accent,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              e.title,
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: p.textPrimary,
                                              ),
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: 'कॉपी करें',
                                            icon: Icon(
                                              Icons.copy_rounded,
                                              size: 18,
                                              color: p.textSecondary,
                                            ),
                                            onPressed: () {
                                              Clipboard.setData(
                                                ClipboardData(
                                                  text: '${e.title}\n${e.subtitle}\n${e.details}',
                                                ),
                                              );
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                const SnackBar(content: Text('क्लिपबोर्ड पर कॉपी हुआ।')),
                                              );
                                            },
                                          ),
                                          IconButton(
                                            tooltip: 'हटाएं',
                                            icon: const Icon(
                                              Icons.delete_outline_rounded,
                                              size: 19,
                                              color: Colors.redAccent,
                                            ),
                                            onPressed: () async {
                                              await RecordsVault.deleteById(e.id);
                                              await _reload();
                                            },
                                          ),
                                        ],
                                      ),
                                      if (e.subtitle.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          e.subtitle,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: p.textSecondary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                      if (e.details.isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        SelectableText(
                                          e.details,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: p.textPrimary,
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 6),
                                      Text(
                                        'सेव: ${e.savedAt.day}/${e.savedAt.month}/${e.savedAt.year} '
                                        '${e.savedAt.hour.toString().padLeft(2, '0')}:${e.savedAt.minute.toString().padLeft(2, '0')}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                ),
              ],
            ),
          ),
        ),
      ),
        ),
      ),
    );
  }
}
