/// Data models — 1:1 Dart port of Vrbx84/up-bhulekh Android data models.

class District {
  final String code;
  final String hindi;
  final String english;

  const District(this.code, this.hindi, this.english);

  Map<String, dynamic> toJson() => {
        'code': code,
        'hindi': hindi,
        'english': english,
      };

  factory District.fromJson(Map<String, dynamic> json) => District(
        json['code']?.toString() ?? '',
        json['hindi']?.toString() ?? '',
        json['english']?.toString() ?? '',
      );
}

class Tehsil {
  final String code;
  final String hindi;
  final String english;

  const Tehsil(this.code, this.hindi, this.english);

  Map<String, dynamic> toJson() => {
        'code': code,
        'hindi': hindi,
        'english': english,
      };

  factory Tehsil.fromJson(Map<String, dynamic> json) => Tehsil(
        json['code']?.toString() ?? '',
        json['hindi']?.toString() ?? '',
        json['english']?.toString() ?? '',
      );
}

class Village {
  final String code;
  final String hindi;
  final String english;
  final String pargana;

  const Village(this.code, this.hindi, this.english, this.pargana);

  Map<String, dynamic> toJson() => {
        'code': code,
        'hindi': hindi,
        'english': english,
        'pargana': pargana,
      };

  factory Village.fromJson(Map<String, dynamic> json) => Village(
        json['code']?.toString() ?? '',
        json['hindi']?.toString() ?? '',
        json['english']?.toString() ?? '',
        json['pargana']?.toString() ?? '',
      );
}

class Owner {
  final String name;
  final String father;

  const Owner(this.name, this.father);
}

class RecordRow {
  final String? name;
  final String? father;
  final String khata;
  final String khasra;
  final String area;
  final String uniqueCode;

  const RecordRow({
    required this.name,
    required this.father,
    required this.khata,
    required this.khasra,
    required this.area,
    required this.uniqueCode,
  });
}

class RorOwner {
  final String name;
  final String father;
  final String address;
  final String share;
  final String hissa;
  final String caste;
  final String aadhar;
  final String pan;
  final String dob;

  const RorOwner({
    required this.name,
    required this.father,
    required this.address,
    required this.share,
    required this.hissa,
    this.caste = '',
    this.aadhar = '',
    this.pan = '',
    this.dob = '',
  });
}

class RorKhasra {
  final String khasra;
  final String area;
  final String year;

  const RorKhasra({
    required this.khasra,
    required this.area,
    required this.year,
  });
}

class RorCommencement {
  final String designation;
  final String orderNo;
  final String orderDate;
  final String transferDesc;

  const RorCommencement({
    required this.designation,
    required this.orderNo,
    required this.orderDate,
    required this.transferDesc,
  });
}

class RorMutationSide {
  final String name;
  final String father;
  final String address;
  final String hissa;
  final String orderNo;

  const RorMutationSide({
    required this.name,
    required this.father,
    required this.address,
    required this.hissa,
    required this.orderNo,
  });
}

class RorDetail {
  final String khata;
  final String uniqueCode;
  final List<MapEntry<String, String>> khasras;
  final List<RorOwner> owners;
  final List<String> landTypes;
  final List<String> remarks;
  final String revenuePayable;
  final List<RorKhasra> khasraDetails;
  final List<RorCommencement> commencement;
  final List<RorMutationSide> mutationRemoved;
  final List<RorMutationSide> mutationAdded;
  final List<String> chargeTexts;
  final List<String> dechargeTexts;
  final List<String> abhyukti;
  final List<String> oldOrders;
  final List<String> pendingCaseTexts;

  const RorDetail({
    required this.khata,
    required this.uniqueCode,
    required this.khasras,
    required this.owners,
    required this.landTypes,
    required this.remarks,
    required this.revenuePayable,
    this.khasraDetails = const [],
    this.commencement = const [],
    this.mutationRemoved = const [],
    this.mutationAdded = const [],
    this.chargeTexts = const [],
    this.dechargeTexts = const [],
    this.abhyukti = const [],
    this.oldOrders = const [],
    this.pendingCaseTexts = const [],
  });

  double get totalAreaHectare {
    double total = 0;
    for (final k in khasras) {
      total += double.tryParse(k.value.trim()) ?? 0;
    }
    return total;
  }
}

class SroOffice {
  final String code;
  final String name;

  const SroOffice(this.code, this.name);

  Map<String, dynamic> toJson() => {'code': code, 'name': name};

  factory SroOffice.fromJson(Map<String, dynamic> json) => SroOffice(
        json['code']?.toString() ?? '',
        json['name']?.toString() ?? '',
      );
}

class IgrsVillage {
  final String code;
  final String name;

  const IgrsVillage(this.code, this.name);

  Map<String, dynamic> toJson() => {'code': code, 'name': name};

  factory IgrsVillage.fromJson(Map<String, dynamic> json) => IgrsVillage(
        json['code']?.toString() ?? '',
        json['name']?.toString() ?? '',
      );
}

class RegistryRow {
  final List<String> cells;

  const RegistryRow(this.cells);

  Map<String, dynamic> toJson() => {'cells': cells};

  factory RegistryRow.fromJson(Map<String, dynamic> json) => RegistryRow(
        (json['cells'] as List? ?? []).map((e) => e.toString()).toList(),
      );
}

class RateDoc {
  final String label;
  final String districtCode;
  final String sroCode;
  final String fromDate;
  final String toDate;
  final String url;

  const RateDoc({
    required this.label,
    this.districtCode = '',
    this.sroCode = '',
    this.fromDate = '',
    this.toDate = '',
    this.url = '',
  });

  Map<String, dynamic> toJson() => {
        'label': label,
        'districtCode': districtCode,
        'sroCode': sroCode,
        'fromDate': fromDate,
        'toDate': toDate,
        'url': url,
      };

  factory RateDoc.fromJson(Map<String, dynamic> json) => RateDoc(
        label: json['label']?.toString() ?? '',
        districtCode: json['districtCode']?.toString() ?? '',
        sroCode: json['sroCode']?.toString() ?? '',
        fromDate: json['fromDate']?.toString() ?? '',
        toDate: json['toDate']?.toString() ?? '',
        url: json['url']?.toString() ?? '',
      );
}

class NakshaPlace {
  final String code;
  final String name;
  final String nameEn;

  const NakshaPlace(this.code, this.name, this.nameEn);

  Map<String, dynamic> toJson() => {
        'code': code,
        'name': name,
        'nameEn': nameEn,
      };

  factory NakshaPlace.fromJson(Map<String, dynamic> json) => NakshaPlace(
        json['code']?.toString() ?? '',
        json['name']?.toString() ?? '',
        json['nameEn']?.toString() ?? '',
      );
}

class VaadOption {
  final String value;
  final String label;
  final bool selected;

  const VaadOption(this.value, this.label, {this.selected = false});
}

class VaadRow {
  final List<String> cells;
  final String? detailUrl;

  const VaadRow(this.cells, this.detailUrl);

  Map<String, dynamic> toJson() => {
        'cells': cells,
        'detailUrl': detailUrl,
      };

  factory VaadRow.fromJson(Map<String, dynamic> json) => VaadRow(
        (json['cells'] as List? ?? []).map((e) => e.toString()).toList(),
        json['detailUrl']?.toString(),
      );
}

class VaadResult {
  final List<String> headers;
  final List<VaadRow> rows;
  final String? totalText;
  final String? message;
  final bool fromCache;
  final int savedAtMs;

  const VaadResult({
    required this.headers,
    required this.rows,
    this.totalText,
    this.message,
    this.fromCache = false,
    this.savedAtMs = 0,
  });

  Map<String, dynamic> toJson() => {
        'headers': headers,
        'rows': rows.map((r) => r.toJson()).toList(),
        'totalText': totalText,
        'message': message,
      };

  factory VaadResult.fromJson(
    Map<String, dynamic> json, {
    bool fromCache = false,
    int savedAtMs = 0,
  }) =>
      VaadResult(
        headers: (json['headers'] as List? ?? []).map((e) => e.toString()).toList(),
        rows: (json['rows'] as List? ?? [])
            .whereType<Map>()
            .map((e) => VaadRow.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        totalText: json['totalText']?.toString(),
        message: json['message']?.toString(),
        fromCache: fromCache,
        savedAtMs: savedAtMs,
      );
}

class VaadDetail {
  final List<MapEntry<String, String>> pairs;
  final String text;

  const VaadDetail(this.pairs, this.text);

  Map<String, dynamic> toJson() => {
        'pairs': pairs.map((e) => {'k': e.key, 'v': e.value}).toList(),
        'text': text,
      };

  factory VaadDetail.fromJson(Map<String, dynamic> json) => VaadDetail(
        (json['pairs'] as List? ?? [])
            .whereType<Map>()
            .map((e) => MapEntry(e['k']?.toString() ?? '', e['v']?.toString() ?? ''))
            .toList(),
        json['text']?.toString() ?? '',
      );
}

/// Area conversion utility (UP approximate Bigha = 3.95369 per hectare).
class AreaConverter {
  static double hectareToSqMeter(double hectare) => hectare * 10000;
  static double hectareToSqFeet(double hectare) => hectare * 107639.104;
  static double hectareToAcre(double hectare) => hectare * 2.47105;
  static double hectareToBigha(double hectare) => hectare * 3.95369;
  static double hectareToBiswa(double hectare) => hectare * 3.95369 * 20;
  static double bighaToHectare(double bigha) => bigha / 3.95369;
  static double acreToHectare(double acre) => acre / 2.47105;
  static double sqMeterToHectare(double sqm) => sqm / 10000;
  static double sqFeetToHectare(double sqft) => sqft / 107639.104;
}
