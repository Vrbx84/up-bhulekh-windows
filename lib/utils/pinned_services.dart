/// Quick-access pinned home service IDs (max 6) persisted in SharedPreferences.
/// Direct Dart port of Android PinnedServices.kt.
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class PinnedServices {
  PinnedServices._();

  static const String _keyIds = 'up_info_hub_pinned_service_ids';
  static const int maxPins = 6;

  static List<String> normalize(List<String> ids, {int maxCount = maxPins}) {
    final seen = <String>{};
    final out = <String>[];
    for (final raw in ids) {
      final clean = raw.trim();
      if (clean.isEmpty || !seen.add(clean)) continue;
      out.add(clean);
      if (out.length >= maxCount) break;
    }
    return out;
  }

  static String encodeIds(List<String> ids, {int maxCount = maxPins}) =>
      jsonEncode(normalize(ids, maxCount: maxCount));

  static List<String> decodeIds(String? raw, {int maxCount = maxPins}) {
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final arr = jsonDecode(raw);
      if (arr is! List) return const [];
      return normalize(
        arr.map((e) => e.toString()).toList(),
        maxCount: maxCount,
      );
    } catch (_) {
      return const [];
    }
  }

  static List<String> toggleId(
    List<String> current,
    String id, {
    int maxCount = maxPins,
  }) {
    final cleanId = id.trim();
    final norm = normalize(current, maxCount: maxCount);
    if (cleanId.isEmpty) return norm;
    if (norm.contains(cleanId)) {
      return norm.where((e) => e != cleanId).toList();
    }
    return normalize([...norm, cleanId], maxCount: maxCount);
  }

  static Future<List<String>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return decodeIds(prefs.getString(_keyIds));
    } catch (_) {
      return const [];
    }
  }

  static Future<void> save(List<String> ids) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyIds, encodeIds(ids));
    } catch (_) {}
  }

  static Future<List<String>> toggle(String id) async {
    final next = toggleId(await load(), id);
    await save(next);
    return next;
  }
}
