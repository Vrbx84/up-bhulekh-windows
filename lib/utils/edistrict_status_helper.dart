/// Pure Hindi status-label guide, SLA metadata, and recent SRN offline history
/// for UP eDistrict (edistrict.up.gov.in).
///
/// NOTE: Never fabricates or scrapes undocumented edistrict.up.gov.in endpoints.
import 'package:up_bhulekh_windows/utils/offline_cache.dart';

class EdistrictStageInfo {
  final String englishKey;
  final String hindiLabel;
  final String descriptionHi;

  const EdistrictStageInfo(this.englishKey, this.hindiLabel, this.descriptionHi);
}

class EdistrictStatusHelper {
  EdistrictStatusHelper._();

  static const String helplineNumber = '05222304706';
  static const String helplineDisplay = '0522-2304706';
  static const String statusPageUrl =
      'https://edistrict.up.gov.in/edistrict/showStatushome.aspx';
  static const String portalUrl = 'https://edistrict.up.gov.in/';
  static const String slaNoteHi =
      'जनहित गारंटी अधिनियम 2011 समय-सीमा: आय / जाति / निवास — 20 दिन • हैसियत / जन्म / मृत्यु — 30 दिन।';

  static const List<EdistrictStageInfo> standardStages = [
    EdistrictStageInfo('Submitted', 'आवेदन जमा हुआ', 'ऑनलाइन आवेदन सफलतापूर्वक दर्ज'),
    EdistrictStageInfo('Under Verification', 'सत्यापन प्रक्रिया में', 'दस्तावेज़ की प्रारंभिक जांच जारी'),
    EdistrictStageInfo('Lekhpal Report Awaited', 'लेखपाल रिपोर्ट लंबित', 'क्षेत्रीय लेखपाल जांच प्रतीक्षित'),
    EdistrictStageInfo('Forwarded to Tehsildar', 'तहसीलदार को अग्रेषित', 'अंतिम निर्णय हेतु तहसील स्तर पर'),
    EdistrictStageInfo('Approved', 'स्वीकृत (Approved)', 'सक्षम अधिकारी द्वारा आवेदन स्वीकृत'),
    EdistrictStageInfo('Certificate Issued', 'प्रमाण-पत्र जारी', 'डिजिटल प्रमाण-पत्र डाउनलोड हेतु तैयार'),
    EdistrictStageInfo('Rejected', 'अस्वीकृत (Rejected)', 'कारण देखकर पुनः आवेदन किया जा सकता है'),
    EdistrictStageInfo('Pending for Correction', 'संशोधन हेतु लंबित', 'दस्तावेज़/विवरण सुधार अपेक्षित'),
  ];

  static String mapStatusToHindi(String rawStatus) {
    final norm = rawStatus.trim().toLowerCase();
    if (norm.isEmpty) return 'स्थिति उपलब्ध नहीं';
    if (norm.contains('issued') ||
        norm.contains('certificate generated') ||
        norm.contains('delivered')) {
      return 'प्रमाण-पत्र जारी (Certificate Issued)';
    }
    if (norm.contains('approved') ||
        norm.contains('accepted') ||
        norm.contains('sanctioned')) {
      return 'स्वीकृत (Approved)';
    }
    if (norm.contains('rejected') ||
        norm.contains('denied') ||
        norm.contains('disapproved')) {
      return 'अस्वीकृत (Rejected)';
    }
    if (norm.contains('correction') ||
        norm.contains('revert') ||
        norm.contains('clarification') ||
        norm.contains('objection')) {
      return 'संशोधन हेतु लंबित (Pending for Correction)';
    }
    if (norm.contains('tehsildar') ||
        norm.contains('forwarded') ||
        norm.contains('sdm')) {
      return 'तहसीलदार को अग्रेषित (Forwarded to Tehsildar)';
    }
    if (norm.contains('lekhpal') ||
        norm.contains('field') ||
        norm.contains('report awaited')) {
      return 'लेखपाल रिपोर्ट लंबित (Lekhpal Report Awaited)';
    }
    if (norm.contains('under verification') ||
        norm.contains('under process') ||
        norm.contains('in progress') ||
        norm.contains('pending')) {
      return 'सत्यापन प्रक्रिया में (Under Verification)';
    }
    if (norm.contains('submitted') ||
        norm.contains('received') ||
        norm.contains('registered')) {
      return 'आवेदन जमा हुआ (Submitted)';
    }
    return rawStatus.trim();
  }

  static String normalizeSrn(String input) =>
      input.trim().replaceAll(RegExp(r'\s+'), '');

  static const String _recentSrnsKey = 'edistrict_recent_srns';
  static const int _maxRecentSrns = 8;

  static List<String> appendRecentSrn(
    List<String> existing,
    String newSrn, {
    int maxItems = _maxRecentSrns,
  }) {
    final clean = normalizeSrn(newSrn);
    if (clean.length < 4) return existing.take(maxItems).toList();
    final out = <String>[clean];
    for (final s in existing) {
      if (s != clean) out.add(s);
      if (out.length >= maxItems) break;
    }
    return out;
  }

  static Future<void> recordViewedSrn(String srn) async {
    final clean = normalizeSrn(srn);
    if (clean.length < 4) return;
    await OfflineCache.instance.put(
      'edistrict',
      'edistrict_srn:$clean',
      clean,
      label: 'SRN $clean',
    );
    final current = await recentSrns();
    final updated = appendRecentSrn(current, clean);
    await OfflineCache.instance.put(
      'edistrict',
      _recentSrnsKey,
      updated.join('\n'),
      label: 'हाल के SRN',
    );
  }

  static Future<List<String>> recentSrns() async {
    final entry = await OfflineCache.instance.get(_recentSrnsKey);
    if (entry == null || entry.payload.trim().isEmpty) return const [];
    final seen = <String>{};
    return entry.payload
        .split('\n')
        .map(normalizeSrn)
        .where((s) => s.length >= 4 && seen.add(s))
        .take(_maxRecentSrns)
        .toList();
  }
}
