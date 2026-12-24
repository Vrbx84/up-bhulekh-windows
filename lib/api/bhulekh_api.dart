/// API क्लाइंट जो ऑफिशियल यूपी सरकारी पोर्टल्स से डेटा फेच करता है।
/// यह Android ऐप के BhulekhApi.kt, IgrsApi.kt, VaadApi.kt, NakshaApi.kt का विंडोज वर्ज़न है।
import 'package:dio/dio.dart';

class BhulekhApi {
  final Dio _dio = Dio();

  // बेस URLs (ऑफिशियल पोर्टल्स)
  static const String bhulekhBase = 'https://upbhulekh.gov.in';
  static const String igrsBase = 'https://igrsup.gov.in';
  static const String vaadBase = 'https://vaad.up.gov.in';
  static const String nakshaBase = 'https://upbhunaksha.gov.in';

  BhulekhApi() {
    _dio.options.connectTimeout = const Duration(seconds: 30);
    _dio.options.receiveTimeout = const Duration(seconds: 30);
    _dio.options.headers = {
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) UP-Bhulekh/1.0',
      'Accept': 'application/json, text/html, */*',
    };
  }

  /// जिलों की लिस्ट फेच करें
  Future<List<Map<String, dynamic>>> fetchDistricts() async {
    try {
      final response = await _dio.get('$bhulekhBase/api/districts');
      return List<Map<String, dynamic>>.from(response.data);
    } catch (e) {
      throw Exception('जिलों की लिस्ट लोड करने में त्रुटि: $e');
    }
  }

  /// तहसीलों की लिस्ट फेच करें जिले के आधार पर
  Future<List<Map<String, dynamic>>> fetchTehsils(String districtId) async {
    try {
      final response = await _dio.get('$bhulekhBase/api/tehsils?district=$districtId');
      return List<Map<String, dynamic>>.from(response.data);
    } catch (e) {
      throw Exception('तहसील लिस्ट लोड करने में त्रुटि: $e');
    }
  }

  /// ग्रामों की लिस्ट फेच करें तहसील के आधार पर
  Future<List<Map<String, dynamic>>> fetchVillages(String tehsilId) async {
    try {
      final response = await _dio.get('$bhulekhBase/api/villages?tehsil=$tehsilId');
      return List<Map<String, dynamic>>.from(response.data);
    } catch (e) {
      throw Exception('ग्राम लिस्ट लोड करने में त्रुटि: $e');
    }
  }

  /// खतौनी सर्च करें
  Future<Map<String, dynamic>> searchKhatauni({
    required String district,
    required String tehsil,
    required String village,
    required String query, // गाटा/खसरा/खाता/नाम
  }) async {
    try {
      final response = await _dio.post(
        '$bhulekhBase/api/search/khatauni',
        data: {
          'district': district,
          'tehsil': tehsil,
          'village': village,
          'query': query,
        },
      );
      return response.data;
    } catch (e) {
      throw Exception('खतौनी सर्च करने में त्रुटि: $e');
    }
  }

  /// PDF डाउनलोड URL प्राप्त करें
  Future<String> getKhatauniPdfUrl(String khatauniId) async {
    try {
      final response = await _dio.get('$bhulekhBase/api/khatauni/$khatauniId/pdf');
      return response.data['pdfUrl'] ?? '';
    } catch (e) {
      throw Exception('PDF URL प्राप्त करने में त्रुटि: $e');
    }
  }

  /// रजिस्ट्री सर्च करें (IGRS पोर्टल)
  Future<Map<String, dynamic>> searchRegistry({
    required String district,
    required String sro,
    required String village,
    required int year,
    String? captcha,
  }) async {
    try {
      final response = await _dio.post(
        '$igrsBase/api/search/registry',
        data: {
          'district': district,
          'sro': sro,
          'village': village,
          'year': year,
          'captcha': captcha,
        },
      );
      return response.data;
    } catch (e) {
      throw Exception('रजिस्ट्री सर्च करने में त्रुटि: $e');
    }
  }

  /// वाद सर्च करें (राजस्व न्यायालय)
  Future<Map<String, dynamic>> searchVaad({
    required String district,
    required String query, // वाद संख्या/गाटा/नाम
  }) async {
    try {
      final response = await _dio.post(
        '$vaadBase/api/search/vaad',
        data: {
          'district': district,
          'query': query,
        },
      );
      return response.data;
    } catch (e) {
      throw Exception('वाद सर्च करने में त्रुटि: $e');
    }
  }

  /// भू-नक्शा फेच करें गाटा के आधार पर
  Future<Map<String, dynamic>> fetchNaksha({
    required String district,
    required String tehsil,
    required String village,
    required String gataNumber,
  }) async {
    try {
      final response = await _dio.get(
        '$nakshaBase/api/naksha',
        queryParameters: {
          'district': district,
          'tehsil': tehsil,
          'village': village,
          'gata': gataNumber,
        },
      );
      return response.data;
    } catch (e) {
      throw Exception('नक्शा लोड करने में त्रुटि: $e');
    }
  }

  /// सर्कल रेट प्राप्त करें
  Future<Map<String, dynamic>> fetchCircleRate({
    required String district,
    required String tehsil,
    required String village,
  }) async {
    try {
      final response = await _dio.get(
        '$bhulekhBase/api/circle-rate',
        queryParameters: {
          'district': district,
          'tehsil': tehsil,
          'village': village,
        },
      );
      return response.data;
    } catch (e) {
      throw Exception('सर्कल रेट लोड करने में त्रुटि: $e');
    }
  }
}
