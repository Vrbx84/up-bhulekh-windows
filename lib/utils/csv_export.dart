/// Excel-friendly UTF-8 BOM CSV exporter for UP Bhulekh Windows.
/// Ensures Hindi Devanagari characters open cleanly in Microsoft Excel.
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/utils/windows_files.dart';

class CsvExport {
  CsvExport._();

  static String escape(String? value) {
    final s = (value ?? '').replaceAll('\r\n', ' ').replaceAll('\n', ' ').trim();
    if (s.contains(',') || s.contains('"') || s.contains('\n')) {
      return '"${s.replaceAll('"', '""')}"';
    }
    return s;
  }

  static String _safeName(String input) {
    final cleaned = input
        .replaceAll(RegExp(r'[<>:"/\\|?*\s]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .trim();
    return cleaned.isEmpty ? 'export' : cleaned;
  }

  /// Builds CSV content (with UTF-8 BOM) for a village's full owner list.
  static String buildOwnersCsv({
    required District district,
    required Tehsil tehsil,
    required Village village,
    required List<Owner> owners,
  }) {
    final buf = StringBuffer('\uFEFF');
    buf.writeln('क्र.,जिला,तहसील,ग्राम,ग्राम कोड,खातेदार का नाम,पिता/पति का नाम');
    for (int i = 0; i < owners.length; i++) {
      final o = owners[i];
      buf.writeln([
        '${i + 1}',
        escape(district.hindi),
        escape(tehsil.hindi),
        escape(village.hindi),
        escape(village.code),
        escape(o.name),
        escape(o.father),
      ].join(','));
    }
    return buf.toString();
  }

  /// Builds detailed CSV content (with UTF-8 BOM) for an owner's records + ROR details.
  static String buildOwnerDetailsCsv({
    required District district,
    required Tehsil tehsil,
    required Village village,
    required String fasli,
    required String ownerName,
    required List<RecordRow> records,
    required Map<String, RorDetail> details,
  }) {
    final buf = StringBuffer('\uFEFF');
    buf.writeln(
      'जिला,तहसील,ग्राम,फसली वर्ष,खातेदार,पिता/पति,खाता संख्या,गाटा/खसरा,यूनीक कोड,क्षेत्रफल (हे.),बीघा (लगभग),भूमि श्रेणी,भू-राजस्व,बंधक/भार,विचाराधीन वाद,टिप्पणी/आदेश',
    );
    for (final r in records) {
      final d = details['${r.khata}|${r.uniqueCode}'];
      final areaHa = double.tryParse(r.area.trim()) ?? d?.totalAreaHectare ?? 0;
      buf.writeln([
        escape(district.hindi),
        escape(tehsil.hindi),
        escape(village.hindi),
        escape(fasli),
        escape(r.name ?? ownerName),
        escape(r.father ?? ''),
        escape(r.khata),
        escape(r.khasra),
        escape(r.uniqueCode),
        areaHa.toStringAsFixed(6),
        AreaConverter.hectareToBigha(areaHa).toStringAsFixed(3),
        escape(d?.landTypes.join(' | ') ?? ''),
        escape(d?.revenuePayable ?? ''),
        escape(d?.chargeTexts.join(' | ') ?? ''),
        escape(d?.pendingCaseTexts.join(' | ') ?? ''),
        escape(d?.remarks.join(' | ') ?? ''),
      ].join(','));
    }
    return buf.toString();
  }

  static Future<File> saveOwnersCsv({
    required District district,
    required Tehsil tehsil,
    required Village village,
    required List<Owner> owners,
  }) async {
    final dir = await getSafeDownloadsDir();
    final vPart = _safeName(village.english.isNotEmpty ? village.english : village.hindi);
    final file = File(p.join(dir.path, 'Bhulekh-Owners-$vPart.csv'));
    await file.writeAsString(
      buildOwnersCsv(district: district, tehsil: tehsil, village: village, owners: owners),
    );
    return file;
  }

  static Future<File> saveOwnerDetailsCsv({
    required District district,
    required Tehsil tehsil,
    required Village village,
    required String fasli,
    required String ownerName,
    required List<RecordRow> records,
    required Map<String, RorDetail> details,
  }) async {
    final dir = await getSafeDownloadsDir();
    final vPart = _safeName(village.english.isNotEmpty ? village.english : village.hindi);
    final oPart = _safeName(ownerName);
    final file = File(p.join(dir.path, 'Bhulekh-$vPart-$oPart.csv'));
    await file.writeAsString(
      buildOwnerDetailsCsv(
        district: district,
        tehsil: tehsil,
        village: village,
        fasli: fasli,
        ownerName: ownerName,
        records: records,
        details: details,
      ),
    );
    return file;
  }
}
