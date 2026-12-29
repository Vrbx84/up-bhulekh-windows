/// Native client for UP S3WaaS WordPress district contact directories (`*.nic.in`).
/// Direct Dart port of verified Android OfficerDirectoryApi.kt.
///
/// Probes `contact-directory/`, `about-district/whos-who/`, `directory/`, `contact-us/`
/// and parses officer tables dynamically using header keywords.
/// Persists fetched directories in `OfflineCache`.
import 'dart:convert';
import 'dart:io';

import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';

class OfficerContact {
  final String name;
  final String designation;
  final String address;
  final List<String> phones;
  final String email;

  const OfficerContact({
    required this.name,
    required this.designation,
    required this.address,
    required this.phones,
    required this.email,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'designation': designation,
        'address': address,
        'phones': phones,
        'email': email,
      };

  factory OfficerContact.fromJson(Map<String, dynamic> m) => OfficerContact(
        name: m['name']?.toString() ?? '',
        designation: m['designation']?.toString() ?? '',
        address: m['address']?.toString() ?? '',
        phones: (m['phones'] as List? ?? []).map((e) => e.toString()).toList(),
        email: m['email']?.toString() ?? '',
      );
}

class OfficerDirectoryResult {
  final String districtSlug;
  final String sourceUrl;
  final List<OfficerContact> officers;
  final int fetchedAtMs;
  final bool fromCache;

  const OfficerDirectoryResult({
    required this.districtSlug,
    required this.sourceUrl,
    required this.officers,
    required this.fetchedAtMs,
    this.fromCache = false,
  });

  Map<String, dynamic> toJson() => {
        'slug': districtSlug,
        'sourceUrl': sourceUrl,
        'fetchedAtMs': fetchedAtMs,
        'officers': officers.map((o) => o.toJson()).toList(),
      };

  factory OfficerDirectoryResult.fromJson(
    Map<String, dynamic> m, {
    required String fallbackSlug,
    bool fromCache = true,
    int fallbackSavedAtMs = 0,
  }) {
    final arr = (m['officers'] as List? ?? [])
        .whereType<Map>()
        .map((e) => OfficerContact.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return OfficerDirectoryResult(
      districtSlug: m['slug']?.toString() ?? fallbackSlug,
      sourceUrl: m['sourceUrl']?.toString() ?? '',
      officers: arr,
      fetchedAtMs: (m['fetchedAtMs'] as num?)?.toInt() ?? fallbackSavedAtMs,
      fromCache: fromCache,
    );
  }
}

class OfficerDirectoryApi {
  OfficerDirectoryApi._();

  static const String _ua =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120.0.0.0 Safari/537.36';

  static String districtSlug(District district) {
    if (district.english == 'Mahrajganj') return 'maharajganj';
    if (district.english == 'Gautam Buddha Nagar') return 'gbnagar';
    return district.english.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
  }

  static List<String> candidateUrls(String slug) => [
        'https://$slug.nic.in/contact-directory/',
        'https://$slug.nic.in/about-district/whos-who/',
        'https://$slug.nic.in/directory/',
        'https://$slug.nic.in/contact-us/',
      ];

  static Future<OfficerDirectoryResult?> loadCache(String slug) async {
    final entry = await OfflineCache.instance.get('officers:${slug.toLowerCase()}');
    if (entry == null) return null;
    try {
      final decoded = jsonDecode(entry.payload) as Map<String, dynamic>;
      final res = OfficerDirectoryResult.fromJson(
        decoded,
        fallbackSlug: slug,
        fromCache: true,
        fallbackSavedAtMs: entry.savedAtMs,
      );
      return res.officers.isEmpty ? null : res;
    } catch (_) {
      return null;
    }
  }

  static Future<OfficerDirectoryResult> fetchDirectory(
    District district, {
    bool forceRefresh = false,
  }) async {
    final slug = districtSlug(district);
    final cached = await loadCache(slug);
    if (!forceRefresh && cached != null) {
      final age = DateTime.now().millisecondsSinceEpoch - cached.fetchedAtMs;
      if (age < 7 * 24 * 60 * 60 * 1000) {
        return cached;
      }
    }

    final urls = candidateUrls(slug);
    var lastUrl = urls.first;
    for (final url in urls) {
      lastUrl = url;
      final html = await _tryFetch(url);
      if (html == null) continue;
      final officers = parseDirectoryHtml(html);
      if (officers.isNotEmpty) {
        final result = OfficerDirectoryResult(
          districtSlug: slug,
          sourceUrl: url,
          officers: officers,
          fetchedAtMs: DateTime.now().millisecondsSinceEpoch,
          fromCache: false,
        );
        await OfflineCache.instance.put(
          'officers',
          'officers:${slug.toLowerCase()}',
          jsonEncode(result.toJson()),
          label: district.hindi,
        );
        return result;
      }
    }

    if (cached != null) return cached;
    return OfficerDirectoryResult(
      districtSlug: slug,
      sourceUrl: lastUrl,
      officers: const [],
      fetchedAtMs: DateTime.now().millisecondsSinceEpoch,
      fromCache: false,
    );
  }

  static Future<String?> _tryFetch(String url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set(HttpHeaders.userAgentHeader, _ua);
      req.headers.set(HttpHeaders.acceptHeader, 'text/html,application/xhtml+xml');
      final resp = await req.close().timeout(const Duration(seconds: 18));
      if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
      return await utf8.decoder.bind(resp).join();
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Parses S3WaaS WordPress HTML tables into structured [OfficerContact] entries.
  static List<OfficerContact> parseDirectoryHtml(String html) {
    final tableRe = RegExp(r'<table\b[^>]*>([\s\S]*?)</table>', caseSensitive: false);
    final rowRe = RegExp(r'<tr\b[^>]*>([\s\S]*?)</tr>', caseSensitive: false);
    final cellRe = RegExp(r'<t[dh]\b[^>]*>([\s\S]*?)</t[dh]>', caseSensitive: false);

    final allOfficers = <OfficerContact>[];
    final seen = <String>{};

    for (final tm in tableRe.allMatches(html)) {
      final rows = rowRe
          .allMatches(tm.group(1) ?? '')
          .map((rm) => cellRe
              .allMatches(rm.group(1) ?? '')
              .map((cm) => _cleanCell(cm.group(1) ?? ''))
              .toList())
          .where((cells) => cells.any((c) => c.trim().isNotEmpty))
          .toList();

      if (rows.length < 2) continue;

      final headerIdx = rows.indexWhere((row) {
        final joined = row.join(' ').toLowerCase();
        return joined.contains('designation') ||
            joined.contains('officer') ||
            joined.contains('contact') ||
            joined.contains('phone') ||
            joined.contains('mobile') ||
            joined.contains('पदनाम') ||
            joined.contains('अधिकारी');
      });
      if (headerIdx < 0) continue;

      final headers = rows[headerIdx].map((e) => e.toLowerCase()).toList();
      final nameCol = headers.indexWhere((h) =>
          h.contains('name') ||
          h.contains('officer') ||
          h.contains('नाम') ||
          h.contains('अधिकारी'));
      final desigCol = headers.indexWhere((h) =>
          h.contains('designation') || h.contains('post') || h.contains('पद'));
      final addrCol = headers.indexWhere((h) =>
          h.contains('address') ||
          h.contains('office') ||
          h.contains('पता') ||
          h.contains('कार्यालय'));
      final phoneCol = headers.indexWhere((h) =>
          h.contains('contact') ||
          h.contains('phone') ||
          h.contains('mobile') ||
          h.contains('c.u.g') ||
          h.contains('cug') ||
          h.contains('दूरभाष') ||
          h.contains('मोबाइल') ||
          h.contains('फ़ोन') ||
          h.contains('फोन'));
      final emailCol = headers.indexWhere((h) =>
          h.contains('email') || h.contains('e-mail') || h.contains('ईमेल'));

      if (phoneCol < 0 && emailCol < 0 && desigCol < 0 && nameCol < 0) continue;

      for (final r in rows.skip(headerIdx + 1)) {
        final rawName = (nameCol >= 0 && nameCol < r.length) ? r[nameCol] : '';
        final rawDesig = (desigCol >= 0 && desigCol < r.length) ? r[desigCol] : '';
        final rawAddr = (addrCol >= 0 && addrCol < r.length) ? r[addrCol] : '';
        final rawPhone = (phoneCol >= 0 && phoneCol < r.length) ? r[phoneCol] : '';
        final rawEmail = (emailCol >= 0 && emailCol < r.length) ? r[emailCol] : '';

        final name = rawName.trim().isNotEmpty ? rawName : rawDesig;
        final desig = rawName.trim().isEmpty ? '' : rawDesig;
        final phones = extractPhones(rawPhone);
        final email = normalizeEmail(rawEmail);

        if (name.trim().isEmpty && phones.isEmpty && email.isEmpty) continue;
        final nLow = name.trim().toLowerCase();
        if (nLow == 'designation' || nLow == 'name') continue;

        final key = '$name|$desig|${phones.join(',')}|$email';
        if (!seen.add(key)) continue;

        allOfficers.add(OfficerContact(
          name: name,
          designation: desig,
          address: rawAddr,
          phones: phones,
          email: email,
        ));
      }
    }
    return allOfficers;
  }

  static List<String> extractPhones(String raw) {
    if (raw.trim().isEmpty) return const [];
    final re = RegExp(r'(?:\+91[\s-]?)?0?\d{2,5}[\s-]?\d{5,8}|\b\d{6,11}\b');
    final out = <String>[];
    final seen = <String>{};
    for (final m in re.allMatches(raw)) {
      final cleaned = m.group(0)!.trim().replaceAll(RegExp(r'\s+'), '');
      final digits = cleaned.replaceAll(RegExp(r'\D'), '');
      if (digits.length >= 6 && seen.add(cleaned)) {
        out.add(cleaned);
      }
    }
    return out;
  }

  static String normalizeEmail(String raw) {
    if (raw.trim().isEmpty) return '';
    final decoded = raw
        .replaceAll(RegExp(r'\s*\[\s*at\s*\]\s*', caseSensitive: false), '@')
        .replaceAll(RegExp(r'\s*\[\s*dot\s*\]\s*', caseSensitive: false), '.')
        .replaceAll(RegExp(r'\s*\(\s*at\s*\)\s*', caseSensitive: false), '@')
        .replaceAll(RegExp(r'\s*\(\s*dot\s*\)\s*', caseSensitive: false), '.')
        .replaceAll(RegExp(r'\s+'), '')
        .trim();
    return (decoded.contains('@') && decoded.contains('.')) ? decoded : '';
  }

  static String _cleanCell(String raw) => raw
      .replaceAll(RegExp(r'<script[^>]*>[\s\S]*?</script>', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ' / ')
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&#160;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
