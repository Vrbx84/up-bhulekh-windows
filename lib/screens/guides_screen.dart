/// Offline UP Government Guides, Checklists & Copyable Hindi Application Drafts Screen.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:up_bhulekh_windows/screens/portal_browser_screen.dart';
import 'package:up_bhulekh_windows/theme/app_theme.dart';
import 'package:up_bhulekh_windows/theme/glass.dart';
import 'package:up_bhulekh_windows/utils/hindi_matcher.dart';
import 'package:up_bhulekh_windows/utils/records_vault.dart';
import 'package:up_bhulekh_windows/utils/up_guides_data.dart';

class GuidesScreen extends StatefulWidget {
  const GuidesScreen({super.key});

  @override
  State<GuidesScreen> createState() => _GuidesScreenState();
}

class _GuidesScreenState extends State<GuidesScreen> {
  final _searchCtrl = TextEditingController();
  String _selectedCat = 'सभी';

  static const _cats = ['सभी', 'भूमि रिकॉर्ड', 'शिकायत व RTI', 'प्रमाण-पत्र', 'पुलिस व सुरक्षा'];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<UpGuideItem> get _filtered {
    final q = _searchCtrl.text.trim();
    return UpGuidesData.all.where((g) {
      if (_selectedCat != 'सभी' && g.category != _selectedCat) return false;
      if (q.isEmpty) return true;
      return HindiMatcher.matches(q, g.title) ||
          HindiMatcher.matches(q, g.subtitle) ||
          HindiMatcher.matches(q, g.category) ||
          g.documents.any((d) => HindiMatcher.matches(q, d));
    }).toList();
  }

  void _openDetail(UpGuideItem g) {
    final p = ThemeScope.paletteOf(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700, maxHeight: 720),
          child: GlassCard(
            radius: 20,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            g.category,
                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.accent),
                          ),
                          Text(
                            g.title,
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.textPrimary),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: p.textPrimary),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const Divider(height: 18),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('ज़रूरी कागज़ात (Checklist)',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.accent)),
                        const SizedBox(height: 6),
                        ...g.documents.map((d) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text('• $d', style: TextStyle(fontSize: 13, color: p.textPrimary)),
                            )),
                        const SizedBox(height: 14),
                        Text('प्रक्रिया (Step-by-Step)',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.accent)),
                        const SizedBox(height: 6),
                        ...g.steps.asMap().entries.map((e) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text('${e.key + 1}. ${e.value}',
                                  style: TextStyle(fontSize: 13, color: p.textPrimary)),
                            )),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Text('प्रार्थना-पत्र ड्राफ़्ट (कॉपी करके भरें)',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.accent)),
                            ),
                            TextButton.icon(
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: g.draftTemplate));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('ड्राफ़्ट क्लिपबोर्ड पर कॉपी हो गया।')),
                                );
                              },
                              icon: const Icon(Icons.copy_rounded, size: 16),
                              label: const Text('कॉपी'),
                            ),
                          ],
                        ),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: p.fieldFill,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: p.fieldBorder),
                          ),
                          child: SelectableText(
                            g.draftTemplate,
                            style: TextStyle(fontSize: 12.8, height: 1.5, color: p.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () async {
                        await RecordsVault.add(
                          category: 'note',
                          title: g.title,
                          subtitle: g.category,
                          details: g.draftTemplate,
                        );
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('ड्राफ़्ट आपके सेव्ड रिकॉर्ड्स वॉल्ट में सेव हो गया।')),
                          );
                        }
                      },
                      icon: const Icon(Icons.inventory_2_rounded, size: 16),
                      label: const Text('वॉल्ट में सेव करें'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => PortalBrowserScreen(title: g.portalLabel, url: g.portalUrl),
                        ));
                      },
                      icon: const Icon(Icons.public_rounded, size: 16),
                      label: Text('${g.portalLabel} खोलें'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = ThemeScope.paletteOf(context);
    final items = _filtered;

    return Scaffold(
      appBar: const GlassAppBar(title: 'सरकारी गाइड व प्रार्थना-पत्र ड्राफ़्ट (ऑफ़लाइन)'),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 940),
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
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: 'गाइड या ड्राफ़्ट खोजें (खतौनी, वरासत, RTI, 1930...)',
                          prefixIcon: Icon(Icons.search_rounded, color: p.accent),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: _cats
                            .map((c) => ChoiceChip(
                                  label: Text(c),
                                  selected: _selectedCat == c,
                                  onSelected: (_) => setState(() => _selectedCat = c),
                                ))
                            .toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final g = items[i];
                      return GlassCard(
                        padding: const EdgeInsets.all(15),
                        onTap: () => _openDetail(g),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                color: p.accent.withOpacity(0.15),
                              ),
                              child: Icon(Icons.menu_book_rounded, color: p.accent, size: 22),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    g.title,
                                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.textPrimary),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    g.subtitle,
                                    style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${g.category} • ${g.documents.length} कागज़ात • तैयार ड्राफ़्ट',
                                    style: TextStyle(fontSize: 11.5, color: p.accent, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.chevron_right_rounded, color: p.textSecondary),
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
    );
  }
}
