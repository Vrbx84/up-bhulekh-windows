/// डेटा मॉडल्स — Android ऐप के डेटा मॉडल्स का विंडोज वर्ज़न

class District {
  final String id;
  final String name;
  District({required this.id, required this.name});
  factory District.fromJson(Map<String, dynamic> json) =>
      District(id: json['id']?.toString() ?? '', name: json['name'] ?? '');
}

class Tehsil {
  final String id;
  final String name;
  Tehsil({required this.id, required this.name});
  factory Tehsil.fromJson(Map<String, dynamic> json) =>
      Tehsil(id: json['id']?.toString() ?? '', name: json['name'] ?? '');
}

class Village {
  final String id;
  final String name;
  Village({required this.id, required this.name});
  factory Village.fromJson(Map<String, dynamic> json) =>
      Village(id: json['id']?.toString() ?? '', name: json['name'] ?? '');
}

class Khatedar {
  final String name;
  final String fatherName;
  final double areaHectare;
  final String gataNumber;
  final String khataNumber;
  final bool isOwner;
  Khatedar({
    required this.name,
    required this.fatherName,
    required this.areaHectare,
    required this.gataNumber,
    required this.khataNumber,
    this.isOwner = false,
  });
  factory Khatedar.fromJson(Map<String, dynamic> json) => Khatedar(
        name: json['name'] ?? '',
        fatherName: json['father_name'] ?? '',
        areaHectare: (json['area_hectare'] ?? 0).toDouble(),
        gataNumber: json['gata_number'] ?? '',
        khataNumber: json['khata_number'] ?? '',
        isOwner: json['is_owner'] ?? false,
      );
}

class KhatauniRecord {
  final String villageName;
  final List<Khatedar> khatedars;
  final double totalAreaHectare;
  final String? pdfUrl;
  KhatauniRecord({
    required this.villageName,
    required this.khatedars,
    required this.totalAreaHectare,
    this.pdfUrl,
  });
  factory KhatauniRecord.fromJson(Map<String, dynamic> json) => KhatauniRecord(
        villageName: json['village_name'] ?? '',
        khatedars: (json['khatedars'] as List? ?? [])
            .map((e) => Khatedar.fromJson(e))
            .toList(),
        totalAreaHectare: (json['total_area_hectare'] ?? 0).toDouble(),
        pdfUrl: json['pdf_url'],
      );
}

class RegistryRecord {
  final String registrationNumber;
  final String date;
  final String buyerName;
  final String sellerName;
  final double area;
  final String village;
  RegistryRecord({
    required this.registrationNumber,
    required this.date,
    required this.buyerName,
    required this.sellerName,
    required this.area,
    required this.village,
  });
  factory RegistryRecord.fromJson(Map<String, dynamic> json) => RegistryRecord(
        registrationNumber: json['registration_number'] ?? '',
        date: json['date'] ?? '',
        buyerName: json['buyer_name'] ?? '',
        sellerName: json['seller_name'] ?? '',
        area: (json['area'] ?? 0).toDouble(),
        village: json['village'] ?? '',
      );
}

class VaadRecord {
  final String caseNumber;
  final String caseType;
  final String petitioner;
  final String respondent;
  final String status;
  final String court;
  VaadRecord({
    required this.caseNumber,
    required this.caseType,
    required this.petitioner,
    required this.respondent,
    required this.status,
    required this.court,
  });
  factory VaadRecord.fromJson(Map<String, dynamic> json) => VaadRecord(
        caseNumber: json['case_number'] ?? '',
        caseType: json['case_type'] ?? '',
        petitioner: json['petitioner'] ?? '',
        respondent: json['respondent'] ?? '',
        status: json['status'] ?? '',
        court: json['court'] ?? '',
      );
}

class CircleRate {
  final String village;
  final double ratePerBigha;
  final double ratePerHectare;
  final String category;
  CircleRate({
    required this.village,
    required this.ratePerBigha,
    required this.ratePerHectare,
    required this.category,
  });
  factory CircleRate.fromJson(Map<String, dynamic> json) => CircleRate(
        village: json['village'] ?? '',
        ratePerBigha: (json['rate_per_bigha'] ?? 0).toDouble(),
        ratePerHectare: (json['rate_per_hectare'] ?? 0).toDouble(),
        category: json['category'] ?? '',
      );
}

/// क्षेत्रफल कन्वर्ज़न यूटिलिटी
class AreaConverter {
  static double hectareToSquareMeter(double hectare) => hectare * 10000;
  static double hectareToAcre(double hectare) => hectare * 2.47105;
  static double hectareToBigha(double hectare) => hectare * 3.95369; // यूपी अनुमानित
  static double bighaToHectare(double bigha) => bigha / 3.95369;
}
