/// Offline 75-district UP land unit conversion reference.
/// Covers regional Pucca Bigha (2529.29 sq.m standard, with Eastern/Western/Bundelkhand notes),
/// Kachcha Bigha (typically 1/3 Pucca Bigha), Biswa, Biswansi, Kattha, and Dismil.
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';

class DistrictLandUnitProfile {
  final String districtCode;
  final String districtHindi;
  final String districtEnglish;
  final String region;
  final double puccaBighaSqM;
  final double kachchaBighaRatio; // fraction of Pucca Bigha (e.g. 1/3)
  final double biswaPerBigha;
  final String localNote;

  const DistrictLandUnitProfile({
    required this.districtCode,
    required this.districtHindi,
    required this.districtEnglish,
    required this.region,
    required this.puccaBighaSqM,
    required this.kachchaBighaRatio,
    this.biswaPerBigha = 20.0,
    required this.localNote,
  });

  double get kachchaBighaSqM => puccaBighaSqM * kachchaBighaRatio;
  double get puccaBiswaSqM => puccaBighaSqM / biswaPerBigha;
  double get hectareToPuccaBigha => 10000.0 / puccaBighaSqM;
  double get hectareToKachchaBigha => 10000.0 / kachchaBighaSqM;
  double get hectareToBiswa => 10000.0 / puccaBiswaSqM;
  double get hectareToDismil => 10000.0 / 40.468564224;
  double get hectareToAcre => 10000.0 / 4046.8564224;
  double get hectareToKattha => 10000.0 / (puccaBighaSqM / 20.0);

  double bighaToHectare(double bigha, {bool kachcha = false}) =>
      (bigha * (kachcha ? kachchaBighaSqM : puccaBighaSqM)) / 10000.0;
}

class DistrictLandUnits {
  // Western UP districts commonly reference 2529.29 sq.m (Pucca) or 843.09 sq.m (Kachcha)
  static const _westCodes = {
    '132', '133', '134', '135', '136', '137', '138', '139', '140', '141',
    '142', '143', '144', '145', '146', '147', '148', '149', '150', '151',
    '201', '202', '203', '204', '205',
  };

  // Bundelkhand districts commonly use 2529.29 sq.m Pucca Bigha with 1/3 Kachcha variant
  static const _bundelkhandCodes = {
    '165', '166', '167', '168', '169', '170', '171',
  };

  // Eastern UP (Purvanchal / Awadh East) — standard revenue Pucca Bigha 2529.29 sq.m,
  // 20 Biswa = 1 Bigha (local Kattha/Biswa usage common)
  static const _eastCodes = {
    '172', '173', '174', '175', '176', '177', '178', '179', '180', '181',
    '182', '183', '184', '185', '186', '187', '188', '189', '190', '191',
    '192', '193', '194', '195', '196', '197', '198', '199', '200',
  };

  static final List<DistrictLandUnitProfile> all = BhulekhApi.districts.map(_buildFor).toList();

  static DistrictLandUnitProfile _buildFor(District d) {
    if (d.code == '173') {
      return DistrictLandUnitProfile(
        districtCode: d.code,
        districtHindi: d.hindi,
        districtEnglish: d.english,
        region: 'प्रयागराज / अवध (पूर्व-मध्य UP)',
        puccaBighaSqM: 2529.29,
        kachchaBighaRatio: 1.0 / 3.0,
        localNote: 'प्रतापगढ़ में 1 पक्का बीघा ≈ 2529.29 वर्ग मीटर (20 बिस्वा), 1 कच्चा बीघा ≈ 843.10 वर्ग मीटर।',
      );
    }
    if (_westCodes.contains(d.code)) {
      return DistrictLandUnitProfile(
        districtCode: d.code,
        districtHindi: d.hindi,
        districtEnglish: d.english,
        region: 'पश्चिमी UP',
        puccaBighaSqM: 2529.29,
        kachchaBighaRatio: 1.0 / 3.0,
        localNote: 'पश्चिमी UP में कच्चा बीघा (1/3 पक्का ≈ 843 वर्ग मी०) का व्यवहारिक उपयोग अधिक है।',
      );
    }
    if (_bundelkhandCodes.contains(d.code)) {
      return DistrictLandUnitProfile(
        districtCode: d.code,
        districtHindi: d.hindi,
        districtEnglish: d.english,
        region: 'बुंदेलखंड',
        puccaBighaSqM: 2529.29,
        kachchaBighaRatio: 1.0 / 3.0,
        localNote: 'बुंदेलखंड राजस्व अभिलेखों में हेक्टेयर के साथ पक्का बीघा (2529.29 वर्ग मी०) व एकड़ प्रचलित है।',
      );
    }
    if (_eastCodes.contains(d.code)) {
      return DistrictLandUnitProfile(
        districtCode: d.code,
        districtHindi: d.hindi,
        districtEnglish: d.english,
        region: 'पूर्वी UP / पूर्वांचल',
        puccaBighaSqM: 2529.29,
        kachchaBighaRatio: 1.0 / 3.0,
        localNote: 'पूर्वी UP में 1 पक्का बीघा = 20 बिस्वा / कट्ठा (≈ 2529.29 वर्ग मी०) व डिसमिल भी प्रचलित है।',
      );
    }
    return DistrictLandUnitProfile(
      districtCode: d.code,
      districtHindi: d.hindi,
      districtEnglish: d.english,
      region: 'मध्य UP / अवध',
      puccaBighaSqM: 2529.29,
      kachchaBighaRatio: 1.0 / 3.0,
      localNote: 'मध्य UP में मानक राजस्व पैमाना: 1 हेक्टेयर = 3.9537 पक्का बीघा (≈ 20 बिस्वा प्रति बीघा)।',
    );
  }

  static DistrictLandUnitProfile byCode(String code) {
    return all.firstWhere(
      (p) => p.districtCode == code,
      orElse: () => all.firstWhere((p) => p.districtCode == '173', orElse: () => all.first),
    );
  }

  /// Quick UP stamp duty & registration fee estimator (general guidance).
  static Map<String, double> estimateStampDuty({
    required double marketValueInr,
    required bool femaleBuyer,
    bool jointMaleFemale = false,
  }) {
    final stampRate = femaleBuyer ? 0.06 : (jointMaleFemale ? 0.065 : 0.07);
    final stampDuty = marketValueInr * stampRate;
    final registrationFee = marketValueInr * 0.01;
    return {
      'stampRatePercent': stampRate * 100.0,
      'stampDuty': stampDuty,
      'registrationFee': registrationFee,
      'total': stampDuty + registrationFee,
    };
  }
}
