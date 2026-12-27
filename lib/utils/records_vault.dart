/// Persistent local Saved Records Vault (Khatauni, Weather, Mandi, PIN/IFSC, Vaad, Notes).
/// Zero native DB dependencies so it runs identically on Windows desktop & flutter test.
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:up_bhulekh_windows/utils/windows_files.dart';

class VaultEntry {
  final String id;
  final String category; // khatauni | weather | mandi | pin_ifsc | vaad | note
  final String title;
  final String subtitle;
  final String details;
  final DateTime savedAt;

  const VaultEntry({
    required this.id,
    required this.category,
    required this.title,
    required this.subtitle,
    required this.details,
    required this.savedAt,
  });

  String get categoryLabelHi {
    switch (category) {
      case 'khatauni':
        return 'खतौनी';
      case 'weather':
        return 'मौसम';
      case 'mandi':
        return 'मंडी';
      case 'pin_ifsc':
        return 'PIN/IFSC';
      case 'vaad':
        return 'वाद';
      default:
        return 'नोट';
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category,
        'title': title,
        'subtitle': subtitle,
        'details': details,
        'savedAt': savedAt.toIso8601String(),
      };

  static VaultEntry fromJson(Map<String, dynamic> m) => VaultEntry(
        id: (m['id'] ?? '').toString(),
        category: (m['category'] ?? 'note').toString(),
        title: (m['title'] ?? '').toString(),
        subtitle: (m['subtitle'] ?? '').toString(),
        details: (m['details'] ?? '').toString(),
        savedAt: DateTime.tryParse((m['savedAt'] ?? '').toString()) ?? DateTime.now(),
      );
}

class RecordsVault {
  static const _prefsKey = 'up_info_hub_vault_v1';

  static Future<List<VaultEntry>> loadAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return [];
      final list = jsonDecode(raw) as List<dynamic>;
      final entries = list
          .whereType<Map<String, dynamic>>()
          .map(VaultEntry.fromJson)
          .toList();
      entries.sort((a, b) => b.savedAt.compareTo(a.savedAt));
      return entries;
    } catch (_) {
      return [];
    }
  }

  static Future<void> _saveAll(List<VaultEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode(entries.map((e) => e.toJson()).toList()),
    );
  }

  static Future<VaultEntry> add({
    required String category,
    required String title,
    String subtitle = '',
    String details = '',
  }) async {
    final all = await loadAll();
    final entry = VaultEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      category: category,
      title: title.trim(),
      subtitle: subtitle.trim(),
      details: details.trim(),
      savedAt: DateTime.now(),
    );
    all.insert(0, entry);
    await _saveAll(all);
    return entry;
  }

  static Future<void> deleteById(String id) async {
    final all = await loadAll();
    all.removeWhere((e) => e.id == id);
    await _saveAll(all);
  }

  static Future<String> exportJsonString() async {
    final all = await loadAll();
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'UP Info Hub (Windows)',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'count': all.length,
      'entries': all.map((e) => e.toJson()).toList(),
    });
  }

  static Future<String> exportCsvString() async {
    final all = await loadAll();
    final sb = StringBuffer('\uFEFF');
    sb.writeln('ID,श्रेणी,शीर्षक,उपशीर्षक,विवरण,सेव समय');
    String esc(String s) {
      final cleaned = s.replaceAll('\r', ' ').replaceAll('\n', ' | ');
      if (cleaned.contains(',') || cleaned.contains('"')) {
        return '"${cleaned.replaceAll('"', '""')}"';
      }
      return cleaned;
    }

    for (final e in all) {
      sb.writeln([
        esc(e.id),
        esc(e.categoryLabelHi),
        esc(e.title),
        esc(e.subtitle),
        esc(e.details),
        esc(e.savedAt.toIso8601String()),
      ].join(','));
    }
    return sb.toString();
  }

  static Future<File> saveBackupToDownloads({bool asCsv = false}) async {
    final dir = await WindowsFiles.getDownloadsDir();
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
    final name = asCsv ? 'UP_Info_Hub_Vault_$stamp.csv' : 'UP_Info_Hub_Vault_$stamp.json';
    final file = File(p.join(dir.path, name));
    final content = asCsv ? await exportCsvString() : await exportJsonString();
    return file.writeAsString(content, encoding: utf8);
  }

  static Future<int> importFromJsonString(String rawJson) async {
    final decoded = jsonDecode(rawJson);
    final List<dynamic> list;
    if (decoded is Map<String, dynamic> && decoded['entries'] is List) {
      list = decoded['entries'] as List<dynamic>;
    } else if (decoded is List<dynamic>) {
      list = decoded;
    } else {
      throw const FormatException('Invalid vault backup JSON format');
    }

    final existing = await loadAll();
    final seenIds = existing.map((e) => e.id).toSet();
    var added = 0;
    for (final item in list) {
      if (item is Map<String, dynamic>) {
        final entry = VaultEntry.fromJson(item);
        if (entry.title.isEmpty) continue;
        final id = entry.id.isEmpty ? DateTime.now().microsecondsSinceEpoch.toString() : entry.id;
        if (seenIds.contains(id)) continue;
        seenIds.add(id);
        existing.add(VaultEntry(
          id: id,
          category: entry.category,
          title: entry.title,
          subtitle: entry.subtitle,
          details: entry.details,
          savedAt: entry.savedAt,
        ));
        added++;
      }
    }
    existing.sort((a, b) => b.savedAt.compareTo(a.savedAt));
    await _saveAll(existing);
    return added;
  }
}
