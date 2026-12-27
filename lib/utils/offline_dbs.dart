/// Zero-dependency Offline Databases for UP Info Hub (Windows):
///  - OfflinePostalDb: All-India Post Office & PIN Code directory (`assets/data/pincode_in.tsv.gz`)
///  - OfflineIfscDb: All-India Bank IFSC/MICR/Branch directory (`assets/data/ifsc_in.tsv.gz`)
/// Decompressed lazily once in-memory using built-in dart:io gzip.decode.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:up_bhulekh_windows/api/citizen_apis.dart';

class OfflinePostalDb {
  OfflinePostalDb._();

  static List<String>? _lines;

  static Future<List<String>> _ensureLoaded() async {
    if (_lines != null) return _lines!;
    final data = await rootBundle.load('assets/data/pincode_in.tsv.gz');
    final bytes = gzip.decode(data.buffer.asUint8List());
    final text = utf8.decode(bytes, allowMalformed: true);
    _lines = text.split('\n').where((l) => l.isNotEmpty).toList(growable: false);
    return _lines!;
  }

  /// Columns: pincode\tname\ttaluk\tdistrict\tstate\tdivision\tdelivery
  static Future<List<PostOfficeItem>> search(String query, {int limit = 80}) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [];
    final isPin = q.length == 6 && RegExp(r'^\d{6}$').hasMatch(q);
    final lines = await _ensureLoaded();
    final out = <PostOfficeItem>[];

    for (final line in lines) {
      final matched = isPin ? line.startsWith('$q\t') : line.toLowerCase().contains(q);
      if (!matched) continue;
      final parts = line.split('\t');
      if (parts.length < 5) continue;
      out.add(PostOfficeItem(
        pincode: parts[0],
        name: parts[1],
        block: parts.length > 2 ? parts[2] : '',
        district: parts.length > 3 ? parts[3] : '',
        state: parts.length > 4 ? parts[4] : '',
        division: parts.length > 5 ? parts[5] : '',
        deliveryStatus: parts.length > 6 ? parts[6] : 'Offline',
        branchType: 'Post Office (Offline DB)',
      ));
      if (out.length >= limit) break;
    }
    return out;
  }

  static Future<int> count() async => (await _ensureLoaded()).length;
}

class OfflineIfscDb {
  OfflineIfscDb._();

  static List<String>? _lines;

  static Future<List<String>> _ensureLoaded() async {
    if (_lines != null) return _lines!;
    final data = await rootBundle.load('assets/data/ifsc_in.tsv.gz');
    final bytes = gzip.decode(data.buffer.asUint8List());
    final text = utf8.decode(bytes, allowMalformed: true);
    _lines = text.split('\n').where((l) => l.isNotEmpty).toList(growable: false);
    return _lines!;
  }

  /// Columns: ifsc\tbank\tbranch\taddress\tcity\tdistrict\tstate\tmicr\tcontact\tflags
  /// flags: 4 chars e.g. "1111" for UPI,IMPS,NEFT,RTGS
  static IfscInfo? _parseLine(String line) {
    final parts = line.split('\t');
    if (parts.length < 7) return null;
    final flags = parts.length > 9 ? parts[9] : '0000';
    return IfscInfo(
      ifsc: parts[0],
      bank: parts[1],
      branch: parts[2],
      address: parts[3],
      city: parts[4],
      district: parts[5],
      state: parts[6],
      micr: parts.length > 7 ? parts[7] : '',
      contact: parts.length > 8 ? parts[8] : '',
      upi: flags.isNotEmpty && flags[0] == '1',
      imps: flags.length > 1 && flags[1] == '1',
      neft: flags.length > 2 && flags[2] == '1',
      rtgs: flags.length > 3 && flags[3] == '1',
    );
  }

  static Future<IfscInfo?> lookup(String ifscCode) async {
    final clean = ifscCode.trim().toUpperCase();
    if (clean.length != 11) return null;
    final lines = await _ensureLoaded();
    for (final line in lines) {
      if (line.startsWith('$clean\t')) {
        return _parseLine(line);
      }
    }
    return null;
  }

  static Future<List<IfscInfo>> search(String query, {int limit = 60}) async {
    final q = query.trim().toLowerCase();
    if (q.length < 2) return [];
    final tokens = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    final lines = await _ensureLoaded();
    final out = <IfscInfo>[];
    for (final line in lines) {
      final low = line.toLowerCase();
      var ok = true;
      for (final tok in tokens) {
        if (!low.contains(tok)) {
          ok = false;
          break;
        }
      }
      if (!ok) continue;
      final info = _parseLine(line);
      if (info != null) {
        out.add(info);
        if (out.length >= limit) break;
      }
    }
    return out;
  }

  static Future<int> count() async => (await _ensureLoaded()).length;
}
