/// RCCMS Varasat (rccms.up.gov.in/Varasat) live JSON client.
///
/// Verified live 2026-12-25 (no captcha required):
///  - GET /varasat_api/api/VarasatDraft/getApplicationDetail?caseno=<no>
///  - GET /varasat_api/api/VarasatDraft/getGataDetails?caseno=<no>
///  - GET /varasat_api/api/VarasatDraft/getWaisDetails?caseno=<no>
///
/// TLS note: rccms.up.gov.in serves a Let's Encrypt YR2 certificate chained
/// to ISRG Root YR. We load the official public ISRG Root YR PEM from
/// assets/isrg_root_yr.pem into a dedicated SecurityContext (keeping full
/// strict TLS verification enabled — never disabling certificate checks).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';

class VarasatApplication {
  final String caseNo;
  final String district;
  final String tehsil;
  final String village;
  final String lekhpalName;
  final String entryDate;
  final String applicantName;
  final String applicantRelationType;
  final String applicantFatherName;
  final String applicantMobile;
  final String applicantAddress;
  final String statusText;
  final String statusCode;
  final String gender;
  final String khatedarType;
  final String deceasedName;
  final String khatedarDateLabel;
  final String deathDate;
  final String khatedarFatherLabel;
  final String deceasedFatherName;
  final String propertySource;
  final String deceasedMandal;
  final String deceasedDistrict;
  final String deceasedTehsil;
  final String deceasedAddress;
  final String lekhpalStatus;
  final String riStatus;
  final String disputeReason;
  final String rejectId;
  final String rejectDate;
  final String rejectCaseNo;
  final String rejectReason;

  const VarasatApplication({
    required this.caseNo,
    required this.district,
    required this.tehsil,
    required this.village,
    required this.lekhpalName,
    required this.entryDate,
    required this.applicantName,
    required this.applicantRelationType,
    required this.applicantFatherName,
    required this.applicantMobile,
    required this.applicantAddress,
    required this.statusText,
    required this.statusCode,
    required this.gender,
    required this.khatedarType,
    required this.deceasedName,
    required this.khatedarDateLabel,
    required this.deathDate,
    required this.khatedarFatherLabel,
    required this.deceasedFatherName,
    required this.propertySource,
    required this.deceasedMandal,
    required this.deceasedDistrict,
    required this.deceasedTehsil,
    required this.deceasedAddress,
    required this.lekhpalStatus,
    required this.riStatus,
    required this.disputeReason,
    required this.rejectId,
    required this.rejectDate,
    required this.rejectCaseNo,
    required this.rejectReason,
  });

  Map<String, dynamic> toJson() => {
        'caseNo': caseNo,
        'district': district,
        'tehsil': tehsil,
        'village': village,
        'lekhpalName': lekhpalName,
        'entryDate': entryDate,
        'applicantName': applicantName,
        'applicantRelationType': applicantRelationType,
        'applicantFatherName': applicantFatherName,
        'applicantMobile': applicantMobile,
        'applicantAddress': applicantAddress,
        'statusText': statusText,
        'statusCode': statusCode,
        'gender': gender,
        'khatedarType': khatedarType,
        'deceasedName': deceasedName,
        'khatedarDateLabel': khatedarDateLabel,
        'deathDate': deathDate,
        'khatedarFatherLabel': khatedarFatherLabel,
        'deceasedFatherName': deceasedFatherName,
        'propertySource': propertySource,
        'deceasedMandal': deceasedMandal,
        'deceasedDistrict': deceasedDistrict,
        'deceasedTehsil': deceasedTehsil,
        'deceasedAddress': deceasedAddress,
        'lekhpalStatus': lekhpalStatus,
        'riStatus': riStatus,
        'disputeReason': disputeReason,
        'rejectId': rejectId,
        'rejectDate': rejectDate,
        'rejectCaseNo': rejectCaseNo,
        'rejectReason': rejectReason,
      };

  factory VarasatApplication.fromJson(Map<String, dynamic> m) => VarasatApplication(
        caseNo: m['caseNo']?.toString() ?? '',
        district: m['district']?.toString() ?? '',
        tehsil: m['tehsil']?.toString() ?? '',
        village: m['village']?.toString() ?? '',
        lekhpalName: m['lekhpalName']?.toString() ?? '',
        entryDate: m['entryDate']?.toString() ?? '',
        applicantName: m['applicantName']?.toString() ?? '',
        applicantRelationType: m['applicantRelationType']?.toString() ?? '',
        applicantFatherName: m['applicantFatherName']?.toString() ?? '',
        applicantMobile: m['applicantMobile']?.toString() ?? '',
        applicantAddress: m['applicantAddress']?.toString() ?? '',
        statusText: m['statusText']?.toString() ?? '',
        statusCode: m['statusCode']?.toString() ?? '',
        gender: m['gender']?.toString() ?? '',
        khatedarType: m['khatedarType']?.toString() ?? '',
        deceasedName: m['deceasedName']?.toString() ?? '',
        khatedarDateLabel: m['khatedarDateLabel']?.toString() ?? '',
        deathDate: m['deathDate']?.toString() ?? '',
        khatedarFatherLabel: m['khatedarFatherLabel']?.toString() ?? '',
        deceasedFatherName: m['deceasedFatherName']?.toString() ?? '',
        propertySource: m['propertySource']?.toString() ?? '',
        deceasedMandal: m['deceasedMandal']?.toString() ?? '',
        deceasedDistrict: m['deceasedDistrict']?.toString() ?? '',
        deceasedTehsil: m['deceasedTehsil']?.toString() ?? '',
        deceasedAddress: m['deceasedAddress']?.toString() ?? '',
        lekhpalStatus: m['lekhpalStatus']?.toString() ?? '',
        riStatus: m['riStatus']?.toString() ?? '',
        disputeReason: m['disputeReason']?.toString() ?? '',
        rejectId: m['rejectId']?.toString() ?? '',
        rejectDate: m['rejectDate']?.toString() ?? '',
        rejectCaseNo: m['rejectCaseNo']?.toString() ?? '',
        rejectReason: m['rejectReason']?.toString() ?? '',
      );
}

class VarasatGata {
  final String villageName;
  final String villageCode;
  final String khataNo;
  final String gataNo;
  final String partyName;
  final String fatherName;
  final String gataUniqueNo;
  final String gataArea;
  final String gataShare;
  final String khatauniUrl;

  const VarasatGata({
    required this.villageName,
    required this.villageCode,
    required this.khataNo,
    required this.gataNo,
    required this.partyName,
    required this.fatherName,
    required this.gataUniqueNo,
    required this.gataArea,
    required this.gataShare,
    required this.khatauniUrl,
  });

  Map<String, dynamic> toJson() => {
        'villageName': villageName,
        'villageCode': villageCode,
        'khataNo': khataNo,
        'gataNo': gataNo,
        'partyName': partyName,
        'fatherName': fatherName,
        'gataUniqueNo': gataUniqueNo,
        'gataArea': gataArea,
        'gataShare': gataShare,
        'khatauniUrl': khatauniUrl,
      };

  factory VarasatGata.fromJson(Map<String, dynamic> m) => VarasatGata(
        villageName: m['villageName']?.toString() ?? '',
        villageCode: m['villageCode']?.toString() ?? '',
        khataNo: m['khataNo']?.toString() ?? '',
        gataNo: m['gataNo']?.toString() ?? '',
        partyName: m['partyName']?.toString() ?? '',
        fatherName: m['fatherName']?.toString() ?? '',
        gataUniqueNo: m['gataUniqueNo']?.toString() ?? '',
        gataArea: m['gataArea']?.toString() ?? '',
        gataShare: m['gataShare']?.toString() ?? '',
        khatauniUrl: m['khatauniUrl']?.toString() ?? '',
      );
}

class VarasatWaris {
  final String name;
  final String guardianType;
  final String fatherName;
  final String age;
  final String address;
  final String relation;
  final String status;
  final String witnessDetail;

  const VarasatWaris({
    required this.name,
    required this.guardianType,
    required this.fatherName,
    required this.age,
    required this.address,
    required this.relation,
    required this.status,
    required this.witnessDetail,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'guardianType': guardianType,
        'fatherName': fatherName,
        'age': age,
        'address': address,
        'relation': relation,
        'status': status,
        'witnessDetail': witnessDetail,
      };

  factory VarasatWaris.fromJson(Map<String, dynamic> m) => VarasatWaris(
        name: m['name']?.toString() ?? '',
        guardianType: m['guardianType']?.toString() ?? '',
        fatherName: m['fatherName']?.toString() ?? '',
        age: m['age']?.toString() ?? '',
        address: m['address']?.toString() ?? '',
        relation: m['relation']?.toString() ?? '',
        status: m['status']?.toString() ?? '',
        witnessDetail: m['witnessDetail']?.toString() ?? '',
      );
}

class VarasatFullDetail {
  final VarasatApplication application;
  final List<VarasatGata> gatas;
  final List<VarasatWaris> waris;
  final bool fromCache;
  final int savedAtMs;

  const VarasatFullDetail({
    required this.application,
    required this.gatas,
    required this.waris,
    this.fromCache = false,
    this.savedAtMs = 0,
  });

  Map<String, dynamic> toJson() => {
        'application': application.toJson(),
        'gatas': gatas.map((e) => e.toJson()).toList(),
        'waris': waris.map((e) => e.toJson()).toList(),
      };

  factory VarasatFullDetail.fromJson(
    Map<String, dynamic> m, {
    bool fromCache = false,
    int savedAtMs = 0,
  }) =>
      VarasatFullDetail(
        application: VarasatApplication.fromJson(
          Map<String, dynamic>.from(m['application'] as Map),
        ),
        gatas: (m['gatas'] as List? ?? [])
            .whereType<Map>()
            .map((e) => VarasatGata.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        waris: (m['waris'] as List? ?? [])
            .whereType<Map>()
            .map((e) => VarasatWaris.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        fromCache: fromCache,
        savedAtMs: savedAtMs,
      );
}

class VarasatApi {
  VarasatApi._();
  static final VarasatApi instance = VarasatApi._();

  static const String _base = 'https://rccms.up.gov.in/varasat_api/api';
  static const String portalUrl =
      'https://rccms.up.gov.in/Varasat/searchApplication';
  static const String _ua =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120 Safari/537.36';

  HttpClient? _client;

  Future<HttpClient> _getClient() async {
    final existing = _client;
    if (existing != null) return existing;

    final ctx = SecurityContext(withTrustedRoots: true);
    try {
      final certData = await rootBundle.load('assets/isrg_root_yr.pem');
      ctx.setTrustedCertificatesBytes(
        certData.buffer.asUint8List(
          certData.offsetInBytes,
          certData.lengthInBytes,
        ),
      );
    } on TlsException {
      // Root may already be present in the OS/BoringSSL trust store.
    }

    final client = HttpClient(context: ctx)
      ..connectionTimeout = const Duration(seconds: 12)
      ..idleTimeout = const Duration(seconds: 15);
    _client = client;
    return client;
  }

  static String _str(Map<String, dynamic> map, String key) {
    final v = map[key];
    if (v == null) return '';
    return v.toString().trim();
  }

  static String _cleanHtml(String raw) {
    if (raw.trim().isEmpty) return '';
    var text = raw.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ' ');
    text = text.replaceAll(RegExp(r'<[^>]*>'), '');
    text = text
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('\u00A0', ' ');
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  Future<List<Map<String, dynamic>>> _getJsonList(
    String path,
    String caseNo,
  ) async {
    final client = await _getClient();
    final encoded = Uri.encodeQueryComponent(caseNo.trim());
    final uri = Uri.parse('$_base/$path?caseno=$encoded');
    final req = await client.getUrl(uri);
    req.headers.set(HttpHeaders.userAgentHeader, _ua);
    req.headers.set(
      HttpHeaders.acceptHeader,
      'application/json, text/plain, */*',
    );
    req.headers.set('Referer', portalUrl);

    final resp = await req.close().timeout(const Duration(seconds: 25));
    final body = (await resp.transform(utf8.decoder).join()).trim();
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw HttpException('Server error HTTP ${resp.statusCode}', uri: uri);
    }
    if (body.isEmpty || body == 'null') return const [];
    final decoded = jsonDecode(body);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  static String _searchCacheKey(String caseNo) =>
      'varasat:${caseNo.trim().toUpperCase()}';

  static String _detailCacheKey(String caseNo) =>
      'varasat_detail:${caseNo.trim().toUpperCase()}';

  Future<({List<VarasatApplication> rows, bool fromCache, int savedAtMs})>
      searchApplicationsWithCache(
    String caseNo, {
    bool forceRefresh = false,
  }) async {
    final clean = caseNo.trim();
    final key = _searchCacheKey(clean);
    final cached = await OfflineCache.instance.get(key);
    if (!forceRefresh && cached != null) {
      final age = DateTime.now().millisecondsSinceEpoch - cached.savedAtMs;
      if (age < 15 * 60 * 1000) {
        final decoded = _decodeApplications(cached.payload);
        if (decoded != null) {
          return (rows: decoded, fromCache: true, savedAtMs: cached.savedAtMs);
        }
      }
    }
    try {
      final live = await searchApplications(clean);
      final now = DateTime.now().millisecondsSinceEpoch;
      if (live.isNotEmpty) {
        await OfflineCache.instance.put(
          'varasat',
          key,
          jsonEncode(live.map((e) => e.toJson()).toList()),
          label: clean,
        );
      }
      return (rows: live, fromCache: false, savedAtMs: now);
    } catch (_) {
      if (cached != null) {
        final decoded = _decodeApplications(cached.payload);
        if (decoded != null) {
          return (rows: decoded, fromCache: true, savedAtMs: cached.savedAtMs);
        }
      }
      rethrow;
    }
  }

  List<VarasatApplication>? _decodeApplications(String raw) {
    try {
      final arr = jsonDecode(raw) as List<dynamic>;
      return arr
          .whereType<Map>()
          .map((e) => VarasatApplication.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<List<VarasatApplication>> searchApplications(String caseNo) async {
    final rows = await _getJsonList(
      'VarasatDraft/getApplicationDetail',
      caseNo,
    );
    return rows.map((o) {
      return VarasatApplication(
        caseNo: _str(o, 'case_auto_nogen_result'),
        district: _str(o, 'district'),
        tehsil: _str(o, 'tehsil'),
        village: _str(o, 'village'),
        lekhpalName: _str(o, 'lekhpal_name'),
        entryDate: _str(o, 'entry_dt'),
        applicantName: _str(o, 'applicant_name'),
        applicantRelationType: _str(o, 'pitapatitype'),
        applicantFatherName: _str(o, 'applicant_f_name'),
        applicantMobile: _str(o, 'aavedak_mobile_no'),
        applicantAddress: _str(o, 'address_a'),
        statusText: _cleanHtml(_str(o, 'status')),
        statusCode: _str(o, 'status_cd'),
        gender: _str(o, 'gender'),
        khatedarType: _str(o, 'khatedaartype'),
        deceasedName: _str(o, 'applicant_name_u'),
        khatedarDateLabel: _str(o, 'khatedar_tithi'),
        deathDate: _str(o, 'death_date_u'),
        khatedarFatherLabel: _str(o, 'khatedar_f_type'),
        deceasedFatherName: _str(o, 'applicant_f_name_u'),
        propertySource: _str(o, 'sampattishrot'),
        deceasedMandal: _str(o, 'mandal_u'),
        deceasedDistrict: _str(o, 'district_u'),
        deceasedTehsil: _str(o, 'tehsil_u'),
        deceasedAddress: _str(o, 'address_u'),
        lekhpalStatus: _str(o, 'lk_status'),
        riStatus: _str(o, 'ri_status'),
        disputeReason: _str(o, 'vivaditreason_rajsvnirikshak'),
        rejectId: _str(o, 'reject_id'),
        rejectDate: _str(o, 'reject_dt'),
        rejectCaseNo: _str(o, 'reject_caseno'),
        rejectReason: _str(o, 'reject_reason'),
      );
    }).toList();
  }

  Future<VarasatFullDetail> fetchFullDetail(
    VarasatApplication app, {
    bool forceRefresh = false,
  }) async {
    final key = _detailCacheKey(app.caseNo);
    final cached = await OfflineCache.instance.get(key);
    if (!forceRefresh && cached != null) {
      final age = DateTime.now().millisecondsSinceEpoch - cached.savedAtMs;
      if (age < 15 * 60 * 1000) {
        try {
          return VarasatFullDetail.fromJson(
            Map<String, dynamic>.from(jsonDecode(cached.payload) as Map),
            fromCache: true,
            savedAtMs: cached.savedAtMs,
          );
        } catch (_) {}
      }
    }
    try {
      final results = await Future.wait([
        _getJsonList('VarasatDraft/getGataDetails', app.caseNo),
        _getJsonList('VarasatDraft/getWaisDetails', app.caseNo),
      ]);
      final gatas = results[0].map((o) {
        final share = _str(o, 'gatahissa');
        return VarasatGata(
          villageName: _str(o, 'villagename'),
          villageCode: _str(o, 'villagecd'),
          khataNo: _str(o, 'khatano'),
          gataNo: _str(o, 'gatano'),
          partyName: _str(o, 'partyname'),
          fatherName: _str(o, 'fname'),
          gataUniqueNo: _str(o, 'gatauniqueno'),
          gataArea: _str(o, 'gataarea'),
          gataShare: share.isEmpty ? '0' : share,
          khatauniUrl: _str(o, 'khatauni_url'),
        );
      }).toList();

      final waris = results[1].map((o) {
        return VarasatWaris(
          name: _str(o, 'warisname'),
          guardianType: _str(o, 'pita_pati_sanrakshak'),
          fatherName: _str(o, 'warisfname'),
          age: _str(o, 'warisage'),
          address: _str(o, 'warisadd'),
          relation: _str(o, 'wariskhaatedarsesambandh'),
          status: _cleanHtml(_str(o, 'status')),
          witnessDetail: _str(o, 'gavaah_detail'),
        );
      }).toList();

      final full = VarasatFullDetail(
        application: app,
        gatas: gatas,
        waris: waris,
        fromCache: false,
        savedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      await OfflineCache.instance.put(
        'varasat_detail',
        key,
        jsonEncode(full.toJson()),
        label: app.caseNo,
      );
      return full;
    } catch (_) {
      if (cached != null) {
        try {
          return VarasatFullDetail.fromJson(
            Map<String, dynamic>.from(jsonDecode(cached.payload) as Map),
            fromCache: true,
            savedAtMs: cached.savedAtMs,
          );
        } catch (_) {}
      }
      rethrow;
    }
  }
}
