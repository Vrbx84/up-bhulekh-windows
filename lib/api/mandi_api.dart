/// Native Agmarknet Daily Mandi Rate API client (data.gov.in).
/// Exact Dart port of Android MandiApi.kt — zero extra packages.
import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

class MandiState {
  final String hindi;
  final String english;
  const MandiState(this.hindi, this.english);
}

class MandiRecord {
  final String state;
  final String district;
  final String market;
  final String commodity;
  final String variety;
  final String grade;
  final String arrivalDate;
  final int minPrice;
  final int maxPrice;
  final int modalPrice;

  const MandiRecord({
    required this.state,
    required this.district,
    required this.market,
    required this.commodity,
    required this.variety,
    required this.grade,
    required this.arrivalDate,
    required this.minPrice,
    required this.maxPrice,
    required this.modalPrice,
  });

  Map<String, dynamic> toJson() => {
        'state': state,
        'district': district,
        'market': market,
        'commodity': commodity,
        'variety': variety,
        'grade': grade,
        'arrival_date': arrivalDate,
        'min_price': minPrice,
        'max_price': maxPrice,
        'modal_price': modalPrice,
      };

  factory MandiRecord.fromJson(Map<String, dynamic> r) => MandiRecord(
        state: r['state']?.toString() ?? '',
        district: r['district']?.toString() ?? '',
        market: r['market']?.toString() ?? '',
        commodity: r['commodity']?.toString() ?? '',
        variety: r['variety']?.toString() ?? '',
        grade: r['grade']?.toString() ?? '',
        arrivalDate: r['arrival_date']?.toString() ?? '',
        minPrice: MandiApi.parsePrice(r['min_price']),
        maxPrice: MandiApi.parsePrice(r['max_price']),
        modalPrice: MandiApi.parsePrice(r['modal_price']),
      );
}

class MandiResult {
  final List<MandiRecord> records;
  final int total;
  final String updatedDate;
  final bool isSampleKey;
  final int fetchedAtMillis;
  final bool fromCache;

  const MandiResult({
    required this.records,
    required this.total,
    required this.updatedDate,
    required this.isSampleKey,
    required this.fetchedAtMillis,
    this.fromCache = false,
  });
}

class MandiApi {
  MandiApi._();

  static const String _keyApiKey = 'mandi_api_key';
  static const String _keyCachePrefix = 'mandi_cache_';
  static const String _keyState = 'mandi_selected_state';

  // Official data.gov.in public sample key (limited to 10 records per query).
  static const String _publicSampleKey =
      '579b464db66ec23bdd000001cdd3946e44ce4aad7209ff7b23ac571b';

  static const List<MandiState> states = [
    MandiState('उत्तर प्रदेश', 'Uttar Pradesh'),
    MandiState('बिहार', 'Bihar'),
    MandiState('मध्य प्रदेश', 'Madhya Pradesh'),
    MandiState('राजस्थान', 'Rajasthan'),
    MandiState('हरियाणा', 'Haryana'),
    MandiState('पंजाब', 'Punjab'),
    MandiState('दिल्ली', 'NCT of Delhi'),
    MandiState('उत्तराखंड', 'Uttarakhand'),
    MandiState('झारखंड', 'Jharkhand'),
    MandiState('छत्तीसगढ़', 'Chhattisgarh'),
    MandiState('महाराष्ट्र', 'Maharashtra'),
    MandiState('गुजरात', 'Gujarat'),
    MandiState('पश्चिम बंगाल', 'West Bengal'),
    MandiState('ओडिशा', 'Odisha'),
    MandiState('असम', 'Assam'),
    MandiState('हिमाचल प्रदेश', 'Himachal Pradesh'),
    MandiState('जम्मू और कश्मीर', 'Jammu and Kashmir'),
    MandiState('आंध्र प्रदेश', 'Andhra Pradesh'),
    MandiState('तेलंगाना', 'Telangana'),
    MandiState('कर्नाटक', 'Karnataka'),
    MandiState('केरल', 'Kerala'),
    MandiState('तमिलनाडु', 'Tamil Nadu'),
    MandiState('गोवा', 'Goa'),
    MandiState('चंडीगढ़', 'Chandigarh'),
    MandiState('त्रिपुरा', 'Tripura'),
    MandiState('मेघालय', 'Meghalaya'),
    MandiState('मणिपुर', 'Manipur'),
    MandiState('नागालैंड', 'Nagaland'),
  ];

  static int parsePrice(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return double.tryParse(value.trim())?.toInt() ?? 0;
    return 0;
  }

  static MandiResult parseResultJson(
    String rawBody, {
    required bool isSampleKey,
    bool fromCache = false,
  }) {
    final map = jsonDecode(rawBody) as Map<String, dynamic>;
    final rawRecords = map['records'];
    final records = <MandiRecord>[];
    if (rawRecords is List) {
      for (final item in rawRecords) {
        if (item is Map) {
          records.add(MandiRecord.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return MandiResult(
      records: records,
      total: (map['total'] as num?)?.toInt() ?? records.length,
      updatedDate: map['updated_date']?.toString() ?? '',
      isSampleKey: isSampleKey,
      fetchedAtMillis:
          (map['fetched_at'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
      fromCache: fromCache,
    );
  }

  static Future<MandiState> loadSavedState() async {
    final prefs = await SharedPreferences.getInstance();
    final eng = prefs.getString(_keyState) ?? 'Uttar Pradesh';
    for (final s in states) {
      if (s.english.toLowerCase() == eng.toLowerCase()) return s;
    }
    return states.first;
  }

  static Future<void> saveSelectedState(MandiState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyState, state.english);
  }

  static Future<String> loadApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getString(_keyApiKey) ?? '').trim();
  }

  static Future<void> saveApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyApiKey, key.trim());
  }

  static Future<MandiResult?> loadCache(String state) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_keyCachePrefix${state.toLowerCase()}');
      if (raw == null || raw.isEmpty) return null;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final res = parseResultJson(
        raw,
        isSampleKey: map['is_sample_key'] == true,
        fromCache: true,
      );
      return res.records.isEmpty ? null : res;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _saveCache(String state, MandiResult result) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode({
        'total': result.total,
        'updated_date': result.updatedDate,
        'is_sample_key': result.isSampleKey,
        'fetched_at': result.fetchedAtMillis,
        'records': result.records.map((r) => r.toJson()).toList(),
      });
      await prefs.setString('$_keyCachePrefix${state.toLowerCase()}', encoded);
    } catch (_) {}
  }

  static Future<MandiResult> fetchRates({
    required String state,
    String district = '',
    String commodity = '',
  }) async {
    final userKey = await loadApiKey();
    final isSampleKey = userKey.isEmpty;
    final apiKey = isSampleKey ? _publicSampleKey : userKey;
    final limit = isSampleKey ? '10' : '100';

    final params = <String, String>{
      'api-key': apiKey,
      'format': 'json',
      'limit': limit,
    };
    if (state.trim().isNotEmpty) {
      params['filters[state.keyword]'] = state.trim();
    }
    if (district.trim().isNotEmpty) {
      params['filters[district]'] = district.trim();
    }
    if (commodity.trim().isNotEmpty) {
      params['filters[commodity]'] = commodity.trim();
    }

    final uri = Uri.https(
      'api.data.gov.in',
      '/resource/9ef84268-d588-465a-a308-a864a43d0070',
      params,
    );
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      req.headers.set(HttpHeaders.userAgentHeader, 'UPInfoHubWindows/1.1');
      final resp = await req.close().timeout(const Duration(seconds: 25));
      final body = await utf8.decoder.bind(resp).join();
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw StateError('HTTP ${resp.statusCode}: डेटा लोड नहीं हो पाया');
      }
      final result = parseResultJson(body, isSampleKey: isSampleKey, fromCache: false);
      if (district.trim().isEmpty && commodity.trim().isEmpty && result.records.isNotEmpty) {
        await _saveCache(state, result);
      }
      return result;
    } finally {
      client.close(force: true);
    }
  }
}
