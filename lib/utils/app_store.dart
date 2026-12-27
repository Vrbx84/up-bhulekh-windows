/// Local app persistence hub:
///  - Pinned / Favorite Villages & Owners
///  - Khatauni Monitor Snapshots & Live Change Diffing
///  - GitHub Releases In-App Update Checker
///
/// Zero extra packages — uses SharedPreferences + dart:io HttpClient.
import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';

/// Current build number injected at CI time via `--dart-define=APP_BUILD=<run_number>`.
const int kCurrentAppBuild = int.fromEnvironment('APP_BUILD', defaultValue: 20);

class FavoriteVillage {
  final District district;
  final Tehsil tehsil;
  final Village village;

  const FavoriteVillage({
    required this.district,
    required this.tehsil,
    required this.village,
  });

  String get id => '${district.code}|${tehsil.code}|${village.code}';

  Map<String, dynamic> toJson() => {
        'district': district.toJson(),
        'tehsil': tehsil.toJson(),
        'village': village.toJson(),
      };

  factory FavoriteVillage.fromJson(Map<String, dynamic> json) => FavoriteVillage(
        district: District.fromJson(Map<String, dynamic>.from(json['district'] as Map)),
        tehsil: Tehsil.fromJson(Map<String, dynamic>.from(json['tehsil'] as Map)),
        village: Village.fromJson(Map<String, dynamic>.from(json['village'] as Map)),
      );
}

class FavoriteOwner {
  final District district;
  final Tehsil tehsil;
  final Village village;
  final String name;
  final String father;

  const FavoriteOwner({
    required this.district,
    required this.tehsil,
    required this.village,
    required this.name,
    required this.father,
  });

  String get id => '${village.code}|$name|$father';

  Map<String, dynamic> toJson() => {
        'district': district.toJson(),
        'tehsil': tehsil.toJson(),
        'village': village.toJson(),
        'name': name,
        'father': father,
      };

  factory FavoriteOwner.fromJson(Map<String, dynamic> json) => FavoriteOwner(
        district: District.fromJson(Map<String, dynamic>.from(json['district'] as Map)),
        tehsil: Tehsil.fromJson(Map<String, dynamic>.from(json['tehsil'] as Map)),
        village: Village.fromJson(Map<String, dynamic>.from(json['village'] as Map)),
        name: json['name']?.toString() ?? '',
        father: json['father']?.toString() ?? '',
      );
}

class MonitoredKhata {
  final District district;
  final Tehsil tehsil;
  final Village village;
  final String khata;
  final String uniqueCode;
  final String ownerLabel;
  final double totalArea;
  final int ownerCount;
  final int khasraCount;
  final int chargeCount;
  final int pendingCaseCount;
  final int remarkCount;
  final String snapshotSignature;
  final int checkedAtMs;
  final List<String> lastChanges;

  const MonitoredKhata({
    required this.district,
    required this.tehsil,
    required this.village,
    required this.khata,
    required this.uniqueCode,
    required this.ownerLabel,
    required this.totalArea,
    required this.ownerCount,
    required this.khasraCount,
    required this.chargeCount,
    required this.pendingCaseCount,
    required this.remarkCount,
    required this.snapshotSignature,
    required this.checkedAtMs,
    this.lastChanges = const [],
  });

  String get id => '${village.code}|$khata|$uniqueCode';

  MonitoredKhata copyWith({
    double? totalArea,
    int? ownerCount,
    int? khasraCount,
    int? chargeCount,
    int? pendingCaseCount,
    int? remarkCount,
    String? snapshotSignature,
    int? checkedAtMs,
    List<String>? lastChanges,
  }) =>
      MonitoredKhata(
        district: district,
        tehsil: tehsil,
        village: village,
        khata: khata,
        uniqueCode: uniqueCode,
        ownerLabel: ownerLabel,
        totalArea: totalArea ?? this.totalArea,
        ownerCount: ownerCount ?? this.ownerCount,
        khasraCount: khasraCount ?? this.khasraCount,
        chargeCount: chargeCount ?? this.chargeCount,
        pendingCaseCount: pendingCaseCount ?? this.pendingCaseCount,
        remarkCount: remarkCount ?? this.remarkCount,
        snapshotSignature: snapshotSignature ?? this.snapshotSignature,
        checkedAtMs: checkedAtMs ?? this.checkedAtMs,
        lastChanges: lastChanges ?? this.lastChanges,
      );

  Map<String, dynamic> toJson() => {
        'district': district.toJson(),
        'tehsil': tehsil.toJson(),
        'village': village.toJson(),
        'khata': khata,
        'uniqueCode': uniqueCode,
        'ownerLabel': ownerLabel,
        'totalArea': totalArea,
        'ownerCount': ownerCount,
        'khasraCount': khasraCount,
        'chargeCount': chargeCount,
        'pendingCaseCount': pendingCaseCount,
        'remarkCount': remarkCount,
        'snapshotSignature': snapshotSignature,
        'checkedAtMs': checkedAtMs,
        'lastChanges': lastChanges,
      };

  factory MonitoredKhata.fromJson(Map<String, dynamic> json) => MonitoredKhata(
        district: District.fromJson(Map<String, dynamic>.from(json['district'] as Map)),
        tehsil: Tehsil.fromJson(Map<String, dynamic>.from(json['tehsil'] as Map)),
        village: Village.fromJson(Map<String, dynamic>.from(json['village'] as Map)),
        khata: json['khata']?.toString() ?? '',
        uniqueCode: json['uniqueCode']?.toString() ?? '',
        ownerLabel: json['ownerLabel']?.toString() ?? '',
        totalArea: (json['totalArea'] as num?)?.toDouble() ?? 0,
        ownerCount: (json['ownerCount'] as num?)?.toInt() ?? 0,
        khasraCount: (json['khasraCount'] as num?)?.toInt() ?? 0,
        chargeCount: (json['chargeCount'] as num?)?.toInt() ?? 0,
        pendingCaseCount: (json['pendingCaseCount'] as num?)?.toInt() ?? 0,
        remarkCount: (json['remarkCount'] as num?)?.toInt() ?? 0,
        snapshotSignature: json['snapshotSignature']?.toString() ?? '',
        checkedAtMs: (json['checkedAtMs'] as num?)?.toInt() ?? 0,
        lastChanges: (json['lastChanges'] as List? ?? []).map((e) => e.toString()).toList(),
      );
}

class UpdateInfo {
  final int buildNumber;
  final String tagName;
  final String releaseUrl;
  final String? setupDownloadUrl;
  final String? zipDownloadUrl;
  final String notes;

  const UpdateInfo({
    required this.buildNumber,
    required this.tagName,
    required this.releaseUrl,
    this.setupDownloadUrl,
    this.zipDownloadUrl,
    this.notes = '',
  });

  bool get isNewer => buildNumber > kCurrentAppBuild;
}

class AppStore {
  AppStore._();

  static const String _favVillagesKey = 'fav_villages_v1';
  static const String _favOwnersKey = 'fav_owners_v1';
  static const String _monitorKey = 'monitor_khatas_v1';

  // ---- Favorite Villages ----

  static Future<List<FavoriteVillage>> loadFavoriteVillages() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_favVillagesKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final arr = jsonDecode(raw) as List<dynamic>;
      return arr
          .whereType<Map>()
          .map((m) => FavoriteVillage.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<bool> toggleFavoriteVillage(FavoriteVillage item) async {
    final list = await loadFavoriteVillages();
    final idx = list.indexWhere((e) => e.id == item.id);
    bool added;
    if (idx >= 0) {
      list.removeAt(idx);
      added = false;
    } else {
      list.insert(0, item);
      added = true;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_favVillagesKey, jsonEncode(list.map((e) => e.toJson()).toList()));
    return added;
  }

  // ---- Favorite Owners ----

  static Future<List<FavoriteOwner>> loadFavoriteOwners() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_favOwnersKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final arr = jsonDecode(raw) as List<dynamic>;
      return arr
          .whereType<Map>()
          .map((m) => FavoriteOwner.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<bool> toggleFavoriteOwner(FavoriteOwner item) async {
    final list = await loadFavoriteOwners();
    final idx = list.indexWhere((e) => e.id == item.id);
    bool added;
    if (idx >= 0) {
      list.removeAt(idx);
      added = false;
    } else {
      list.insert(0, item);
      added = true;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_favOwnersKey, jsonEncode(list.map((e) => e.toJson()).toList()));
    return added;
  }

  // ---- Khatauni Monitor ----

  static Future<List<MonitoredKhata>> loadMonitored() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_monitorKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final arr = jsonDecode(raw) as List<dynamic>;
      return arr
          .whereType<Map>()
          .map((m) => MonitoredKhata.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveMonitored(List<MonitoredKhata> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_monitorKey, jsonEncode(list.map((e) => e.toJson()).toList()));
  }

  static String signatureOf(RorDetail detail) {
    final ownerKey = detail.owners.map((o) => '${o.name}|${o.father}|${o.hissa}').join(';');
    final remarkKey = detail.remarks.join(';');
    final chargeKey = detail.chargeTexts.join(';');
    final pendingKey = detail.pendingCaseTexts.join(';');
    return '${detail.totalAreaHectare.toStringAsFixed(6)}#$ownerKey#$chargeKey#$pendingKey#$remarkKey';
  }

  /// Computes human-readable Hindi diffs between a previous snapshot and live ROR.
  static List<String> diffMonitored(MonitoredKhata prev, RorDetail live) {
    final diffs = <String>[];
    if ((live.totalAreaHectare - prev.totalArea).abs() > 0.000001) {
      diffs.add(
        'क्षेत्रफल बदला: ${prev.totalArea.toStringAsFixed(6)} → ${live.totalAreaHectare.toStringAsFixed(6)} हे.',
      );
    }
    if (live.owners.length != prev.ownerCount) {
      diffs.add('खातेदार संख्या बदली: ${prev.ownerCount} → ${live.owners.length}');
    }
    if (live.khasraDetails.length != prev.khasraCount) {
      diffs.add('गाटा संख्या बदली: ${prev.khasraCount} → ${live.khasraDetails.length}');
    }
    if (live.chargeTexts.length != prev.chargeCount) {
      diffs.add('बंधक/भार (18.1) बदले: ${prev.chargeCount} → ${live.chargeTexts.length}');
    }
    if (live.pendingCaseTexts.length != prev.pendingCaseCount) {
      diffs.add('विचाराधीन वाद (17) बदले: ${prev.pendingCaseCount} → ${live.pendingCaseTexts.length}');
    }
    if (live.remarks.length != prev.remarkCount) {
      diffs.add('टिप्पणी/आदेश बदले: ${prev.remarkCount} → ${live.remarks.length}');
    }
    if (diffs.isEmpty && signatureOf(live) != prev.snapshotSignature) {
      diffs.add('रिकॉर्ड के विवरण/हिस्से/आदेश टेक्स्ट में बदलाव मिला।');
    }
    return diffs;
  }

  static Future<bool> addOrUpdateMonitored({
    required District district,
    required Tehsil tehsil,
    required Village village,
    required String khata,
    required String uniqueCode,
    required String ownerLabel,
    required RorDetail detail,
  }) async {
    final list = await loadMonitored();
    final id = '${village.code}|$khata|$uniqueCode';
    final now = DateTime.now().millisecondsSinceEpoch;
    final entry = MonitoredKhata(
      district: district,
      tehsil: tehsil,
      village: village,
      khata: khata,
      uniqueCode: uniqueCode,
      ownerLabel: ownerLabel,
      totalArea: detail.totalAreaHectare,
      ownerCount: detail.owners.length,
      khasraCount: detail.khasraDetails.length,
      chargeCount: detail.chargeTexts.length,
      pendingCaseCount: detail.pendingCaseTexts.length,
      remarkCount: detail.remarks.length,
      snapshotSignature: signatureOf(detail),
      checkedAtMs: now,
    );
    final idx = list.indexWhere((e) => e.id == id);
    if (idx >= 0) {
      list[idx] = entry;
      await saveMonitored(list);
      return false;
    }
    list.insert(0, entry);
    await saveMonitored(list);
    return true;
  }

  static Future<void> removeMonitored(String id) async {
    final list = await loadMonitored();
    list.removeWhere((e) => e.id == id);
    await saveMonitored(list);
  }

  // ---- GitHub Release Update Checker ----

  static Future<UpdateInfo?> checkForAppUpdate() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(
        Uri.parse('https://api.github.com/repos/Vrbx84/up-info-hub-windows/releases/latest'),
      );
      req.headers.set(HttpHeaders.userAgentHeader, 'UPBhulekhWindows/$kCurrentAppBuild');
      req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      final resp = await req.close().timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return null;
      final body = await utf8.decoder.bind(resp).join();
      final map = jsonDecode(body) as Map<String, dynamic>;
      final tag = map['tag_name']?.toString() ?? '';
      final match = RegExp(r'(\d+)').firstMatch(tag);
      final buildNum = match != null ? (int.tryParse(match.group(1)!) ?? 0) : 0;
      String? setupUrl;
      String? zipUrl;
      final assets = map['assets'];
      if (assets is List) {
        for (final a in assets) {
          if (a is! Map) continue;
          final name = a['name']?.toString().toLowerCase() ?? '';
          final dl = a['browser_download_url']?.toString();
          if (name.endsWith('.exe')) setupUrl = dl;
          if (name.endsWith('.zip')) zipUrl = dl;
        }
      }
      return UpdateInfo(
        buildNumber: buildNum,
        tagName: tag,
        releaseUrl: map['html_url']?.toString() ??
            'https://github.com/Vrbx84/up-info-hub-windows/releases/latest',
        setupDownloadUrl: setupUrl,
        zipDownloadUrl: zipUrl,
        notes: map['body']?.toString() ?? '',
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
