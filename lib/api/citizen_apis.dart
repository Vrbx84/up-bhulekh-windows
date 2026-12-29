/// Zero-dependency live citizen APIs for UP Info Hub (Windows):
///  - WeatherApi (Open-Meteo, 75 UP districts, current + 7-day forecast)
///  - PostalPinApi (api.postalpincode.in — PIN or Post Office name)
///  - IfscApi (ifsc.razorpay.com — Bank branch, MICR, UPI/IMPS/NEFT/RTGS)
import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';

class WeatherDistrict {
  final String hindi;
  final String english;
  final double lat;
  final double lon;
  const WeatherDistrict(this.hindi, this.english, this.lat, this.lon);
}

class WeatherDay {
  final String date;
  final int code;
  final double maxTemp;
  final double minTemp;
  final int rainProb;
  const WeatherDay({
    required this.date,
    required this.code,
    required this.maxTemp,
    required this.minTemp,
    required this.rainProb,
  });

  Map<String, dynamic> toJson() => {
        'date': date,
        'code': code,
        'maxTemp': maxTemp,
        'minTemp': minTemp,
        'rainProb': rainProb,
      };

  factory WeatherDay.fromJson(Map<String, dynamic> m) => WeatherDay(
        date: m['date']?.toString() ?? '',
        code: (m['code'] as num?)?.toInt() ?? 0,
        maxTemp: (m['maxTemp'] as num?)?.toDouble() ?? 0,
        minTemp: (m['minTemp'] as num?)?.toDouble() ?? 0,
        rainProb: (m['rainProb'] as num?)?.toInt() ?? 0,
      );
}

class WeatherResult {
  final WeatherDistrict district;
  final String observedTime;
  final double temp;
  final double feelsLike;
  final int humidity;
  final double precipitation;
  final double windKmh;
  final int code;
  final List<WeatherDay> days;
  final bool fromCache;
  final int savedAtMs;

  const WeatherResult({
    required this.district,
    required this.observedTime,
    required this.temp,
    required this.feelsLike,
    required this.humidity,
    required this.precipitation,
    required this.windKmh,
    required this.code,
    required this.days,
    this.fromCache = false,
    this.savedAtMs = 0,
  });

  WeatherResult copyWith({bool? fromCache, int? savedAtMs}) => WeatherResult(
        district: district,
        observedTime: observedTime,
        temp: temp,
        feelsLike: feelsLike,
        humidity: humidity,
        precipitation: precipitation,
        windKmh: windKmh,
        code: code,
        days: days,
        fromCache: fromCache ?? this.fromCache,
        savedAtMs: savedAtMs ?? this.savedAtMs,
      );

  Map<String, dynamic> toJson() => {
        'observedTime': observedTime,
        'temp': temp,
        'feelsLike': feelsLike,
        'humidity': humidity,
        'precipitation': precipitation,
        'windKmh': windKmh,
        'code': code,
        'days': days.map((d) => d.toJson()).toList(),
      };

  factory WeatherResult.fromJson(
    WeatherDistrict district,
    Map<String, dynamic> m, {
    bool fromCache = false,
    int savedAtMs = 0,
  }) =>
      WeatherResult(
        district: district,
        observedTime: m['observedTime']?.toString() ?? '',
        temp: (m['temp'] as num?)?.toDouble() ?? 0,
        feelsLike: (m['feelsLike'] as num?)?.toDouble() ?? 0,
        humidity: (m['humidity'] as num?)?.toInt() ?? 0,
        precipitation: (m['precipitation'] as num?)?.toDouble() ?? 0,
        windKmh: (m['windKmh'] as num?)?.toDouble() ?? 0,
        code: (m['code'] as num?)?.toInt() ?? 0,
        days: (m['days'] as List? ?? [])
            .whereType<Map>()
            .map((e) => WeatherDay.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        fromCache: fromCache,
        savedAtMs: savedAtMs,
      );
}

class WeatherApi {
  WeatherApi._();

  static const List<WeatherDistrict> districts = [
    WeatherDistrict('आगरा', 'Agra', 27.1767, 78.0081),
    WeatherDistrict('अलीगढ़', 'Aligarh', 27.8974, 78.0880),
    WeatherDistrict('अम्बेडकरनगर', 'Ambedkar Nagar', 26.4397, 82.5480),
    WeatherDistrict('अमेठी', 'Amethi', 26.1542, 81.8142),
    WeatherDistrict('अमरोहा', 'Amroha', 28.9044, 78.4673),
    WeatherDistrict('औरैया', 'Auraiya', 26.4648, 79.5122),
    WeatherDistrict('अयोध्या', 'Ayodhya', 26.7922, 82.1998),
    WeatherDistrict('आजमगढ़', 'Azamgarh', 26.0739, 83.1859),
    WeatherDistrict('बागपत', 'Baghpat', 28.9447, 77.2189),
    WeatherDistrict('बहराइच', 'Bahraich', 27.5706, 81.5977),
    WeatherDistrict('बलिया', 'Ballia', 25.7582, 84.1489),
    WeatherDistrict('बलरामपुर', 'Balrampur', 27.4290, 82.1806),
    WeatherDistrict('बाँदा', 'Banda', 25.4763, 80.3397),
    WeatherDistrict('बाराबंकी', 'Barabanki', 26.9268, 81.1834),
    WeatherDistrict('बरेली', 'Bareilly', 28.3670, 79.4304),
    WeatherDistrict('बस्ती', 'Basti', 26.8140, 82.7630),
    WeatherDistrict('भदोही', 'Bhadohi', 25.3939, 82.5706),
    WeatherDistrict('बिजनौर', 'Bijnor', 29.3724, 78.1358),
    WeatherDistrict('बदायूँ', 'Budaun', 28.0362, 79.1260),
    WeatherDistrict('बुलन्दशहर', 'Bulandshahr', 28.4070, 77.8498),
    WeatherDistrict('चन्दौली', 'Chandauli', 25.2582, 83.2683),
    WeatherDistrict('चित्रकूट', 'Chitrakoot', 25.2028, 80.9163),
    WeatherDistrict('देवरिया', 'Deoria', 26.5024, 83.7791),
    WeatherDistrict('एटा', 'Etah', 27.5588, 78.6657),
    WeatherDistrict('इटावा', 'Etawah', 26.7855, 79.0149),
    WeatherDistrict('फर्रूखाबाद', 'Farrukhabad', 27.3906, 79.5801),
    WeatherDistrict('फतेहपुर', 'Fatehpur', 25.9283, 80.8139),
    WeatherDistrict('फिरोजाबाद', 'Firozabad', 27.1591, 78.3957),
    WeatherDistrict('गौतम बुद्ध नगर', 'Gautam Buddha Nagar', 28.5355, 77.3910),
    WeatherDistrict('गाजियाबाद', 'Ghaziabad', 28.6692, 77.4538),
    WeatherDistrict('गाजीपुर', 'Ghazipur', 25.5878, 83.5783),
    WeatherDistrict('गोण्डा', 'Gonda', 27.1340, 81.9619),
    WeatherDistrict('गोरखपुर', 'Gorakhpur', 26.7606, 83.3732),
    WeatherDistrict('हमीरपुर', 'Hamirpur', 25.9564, 80.1510),
    WeatherDistrict('हापुड़', 'Hapur', 28.7306, 77.7759),
    WeatherDistrict('हरदोई', 'Hardoi', 27.3942, 80.1310),
    WeatherDistrict('हाथरस', 'Hathras', 27.5955, 78.0510),
    WeatherDistrict('जालौन', 'Jalaun', 26.1430, 79.3360),
    WeatherDistrict('जौनपुर', 'Jaunpur', 25.7464, 82.6837),
    WeatherDistrict('झांसी', 'Jhansi', 25.4484, 78.5685),
    WeatherDistrict('कन्नौज', 'Kannauj', 27.0514, 79.9136),
    WeatherDistrict('कानपुर देहात', 'Kanpur Dehat', 26.3510, 79.9540),
    WeatherDistrict('कानपुर नगर', 'Kanpur Nagar', 26.4499, 80.3319),
    WeatherDistrict('कासगंज', 'Kasganj', 27.8087, 78.6458),
    WeatherDistrict('कौशाम्बी', 'Kaushambi', 25.5316, 81.3752),
    WeatherDistrict('लखीमपुर खीरी', 'Lakhimpur Kheri', 27.9462, 80.7787),
    WeatherDistrict('कुशीनगर', 'Kushinagar', 26.7399, 83.8889),
    WeatherDistrict('ललितपुर', 'Lalitpur', 24.6912, 78.4138),
    WeatherDistrict('लखनऊ', 'Lucknow', 26.8467, 80.9462),
    WeatherDistrict('महराजगंज', 'Maharajganj', 27.1449, 83.5620),
    WeatherDistrict('महोबा', 'Mahoba', 25.2921, 79.8726),
    WeatherDistrict('मैनपुरी', 'Mainpuri', 27.2286, 79.0258),
    WeatherDistrict('मथुरा', 'Mathura', 27.4924, 77.6737),
    WeatherDistrict('मऊ', 'Mau', 25.9417, 83.5611),
    WeatherDistrict('मेरठ', 'Meerut', 28.9845, 77.7064),
    WeatherDistrict('मिर्जापुर', 'Mirzapur', 25.1337, 82.5644),
    WeatherDistrict('मुरादाबाद', 'Moradabad', 28.8386, 78.7733),
    WeatherDistrict('मुजफ्फरनगर', 'Muzaffarnagar', 29.4727, 77.7085),
    WeatherDistrict('पीलीभीत', 'Pilibhit', 28.6312, 79.8044),
    WeatherDistrict('प्रतापगढ़', 'Pratapgarh', 25.8972, 81.9453),
    WeatherDistrict('प्रयागराज', 'Prayagraj', 25.4358, 81.8463),
    WeatherDistrict('रायबरेली', 'Raebareli', 26.2345, 81.2409),
    WeatherDistrict('रामपुर', 'Rampur', 28.7983, 79.0220),
    WeatherDistrict('सहारनपुर', 'Saharanpur', 29.9680, 77.5510),
    WeatherDistrict('संभल', 'Sambhal', 28.5847, 78.5718),
    WeatherDistrict('सन्त कबीर नगर', 'Sant Kabir Nagar', 26.7820, 83.0736),
    WeatherDistrict('शाहजहाँपुर', 'Shahjahanpur', 27.8837, 79.9122),
    WeatherDistrict('शामली', 'Shamli', 29.4500, 77.3100),
    WeatherDistrict('श्रावस्ती', 'Shravasti', 27.5060, 82.0550),
    WeatherDistrict('सिद्धार्थनगर', 'Siddharthnagar', 27.2720, 82.8210),
    WeatherDistrict('सीतापुर', 'Sitapur', 27.5706, 80.6820),
    WeatherDistrict('सोनभद्र', 'Sonbhadra', 24.6889, 83.0616),
    WeatherDistrict('सुल्तानपुर', 'Sultanpur', 26.2648, 82.0727),
    WeatherDistrict('उन्नाव', 'Unnao', 26.5393, 80.4878),
    WeatherDistrict('वाराणसी', 'Varanasi', 25.3176, 82.9739),
  ];

  static String weatherLabelHi(int code) {
    if (code == 0) return 'साफ़ आसमान';
    if (code == 1 || code == 2) return 'हल्के बादल';
    if (code == 3) return 'घने बादल';
    if (code == 45 || code == 48) return 'कोहरा / धुंध';
    if (code >= 51 && code <= 57) return 'हल्की बूंदाबांदी';
    if (code >= 61 && code <= 67) return 'बारिश';
    if (code >= 71 && code <= 77) return 'बर्फबारी';
    if (code >= 80 && code <= 82) return 'तेज़ बौछारें';
    if (code >= 95) return 'आंधी / गरज के साथ बारिश';
    return 'सामान्य मौसम';
  }

  static const String _prefDistrictKey = 'weather_selected_district_en';
  static const String _cacheCategory = 'weather';
  static const int _freshMs = 30 * 60 * 1000;

  static String _cacheKey(WeatherDistrict d) => 'weather:${d.english.toLowerCase()}';

  static Future<WeatherDistrict> loadSavedDistrict() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final eng = prefs.getString(_prefDistrictKey);
      if (eng != null && eng.isNotEmpty) {
        for (final d in districts) {
          if (d.english.toLowerCase() == eng.toLowerCase()) return d;
        }
      }
    } catch (_) {}
    return districts.firstWhere(
      (d) => d.english == 'Pratapgarh',
      orElse: () => districts.first,
    );
  }

  static Future<void> saveSelectedDistrict(WeatherDistrict d) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefDistrictKey, d.english);
    } catch (_) {}
  }

  static Future<WeatherResult?> loadCachedForecast(WeatherDistrict d) async {
    final entry = await OfflineCache.instance.get(_cacheKey(d));
    if (entry == null) return null;
    try {
      final map = jsonDecode(entry.payload) as Map<String, dynamic>;
      return WeatherResult.fromJson(
        d,
        map,
        fromCache: true,
        savedAtMs: entry.savedAtMs,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<WeatherResult> fetchForecastWithCache(
    WeatherDistrict district, {
    bool forceRefresh = false,
  }) async {
    final key = _cacheKey(district);
    final cached = await loadCachedForecast(district);
    if (!forceRefresh && cached != null) {
      final age = DateTime.now().millisecondsSinceEpoch - cached.savedAtMs;
      if (age < _freshMs) return cached;
    }
    try {
      final live = await fetchForecast(district);
      final now = DateTime.now().millisecondsSinceEpoch;
      await OfflineCache.instance.put(
        _cacheCategory,
        key,
        jsonEncode(live.toJson()),
        label: '${district.hindi} मौसम',
      );
      return live.copyWith(fromCache: false, savedAtMs: now);
    } catch (_) {
      if (cached != null) return cached;
      rethrow;
    }
  }

  static Future<WeatherResult> fetchForecast(WeatherDistrict district) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': district.lat.toString(),
      'longitude': district.lon.toString(),
      'current':
          'temperature_2m,relative_humidity_2m,apparent_temperature,precipitation,weather_code,wind_speed_10m',
      'daily': 'weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max',
      'timezone': 'Asia/Kolkata',
      'forecast_days': '7',
    });
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final resp = await req.close().timeout(const Duration(seconds: 20));
      final body = await utf8.decoder.bind(resp).join();
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw StateError('HTTP ${resp.statusCode}');
      }
      final json = jsonDecode(body) as Map<String, dynamic>;
      final cur = json['current'] as Map<String, dynamic>;
      final daily = json['daily'] as Map<String, dynamic>;
      final times = daily['time'] as List;
      final codes = daily['weather_code'] as List;
      final maxArr = daily['temperature_2m_max'] as List;
      final minArr = daily['temperature_2m_min'] as List;
      final rainArr = daily['precipitation_probability_max'] as List;
      final days = <WeatherDay>[];
      for (var i = 0; i < times.length; i++) {
        days.add(
          WeatherDay(
            date: times[i].toString(),
            code: (codes[i] as num?)?.toInt() ?? 0,
            maxTemp: (maxArr[i] as num?)?.toDouble() ?? 0,
            minTemp: (minArr[i] as num?)?.toDouble() ?? 0,
            rainProb: (rainArr[i] as num?)?.toInt() ?? 0,
          ),
        );
      }
      return WeatherResult(
        district: district,
        observedTime: cur['time']?.toString() ?? '',
        temp: (cur['temperature_2m'] as num?)?.toDouble() ?? 0,
        feelsLike: (cur['apparent_temperature'] as num?)?.toDouble() ?? 0,
        humidity: (cur['relative_humidity_2m'] as num?)?.toInt() ?? 0,
        precipitation: (cur['precipitation'] as num?)?.toDouble() ?? 0,
        windKmh: (cur['wind_speed_10m'] as num?)?.toDouble() ?? 0,
        code: (cur['weather_code'] as num?)?.toInt() ?? 0,
        days: days,
      );
    } finally {
      client.close(force: true);
    }
  }
}

class PostOfficeItem {
  final String name;
  final String branchType;
  final String deliveryStatus;
  final String block;
  final String district;
  final String division;
  final String state;
  final String pincode;

  const PostOfficeItem({
    required this.name,
    required this.branchType,
    required this.deliveryStatus,
    required this.block,
    required this.district,
    required this.division,
    required this.state,
    required this.pincode,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'branchType': branchType,
        'deliveryStatus': deliveryStatus,
        'block': block,
        'district': district,
        'division': division,
        'state': state,
        'pincode': pincode,
      };

  factory PostOfficeItem.fromJson(Map<String, dynamic> m) => PostOfficeItem(
        name: m['name']?.toString() ?? '',
        branchType: m['branchType']?.toString() ?? '',
        deliveryStatus: m['deliveryStatus']?.toString() ?? '',
        block: m['block']?.toString() ?? '',
        district: m['district']?.toString() ?? '',
        division: m['division']?.toString() ?? '',
        state: m['state']?.toString() ?? '',
        pincode: m['pincode']?.toString() ?? '',
      );
}

class PostalPinApi {
  PostalPinApi._();

  static Future<List<PostOfficeItem>> search(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) return [];
    final key = 'postal_pin:${clean.toLowerCase()}';
    final isPin = clean.length == 6 && RegExp(r'^\d{6}$').hasMatch(clean);
    final path = isPin ? '/pincode/$clean' : '/postoffice/${Uri.encodeComponent(clean)}';
    final uri = Uri.parse('https://api.postalpincode.in$path');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final resp = await req.close().timeout(const Duration(seconds: 20));
      final body = await utf8.decoder.bind(resp).join();
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw StateError('HTTP ${resp.statusCode}');
      }
      final arr = jsonDecode(body);
      if (arr is! List || arr.isEmpty) return [];
      final first = arr.first;
      if (first is! Map || first['Status'] != 'Success') return [];
      final offices = first['PostOffice'];
      if (offices is! List) return [];
      final items = offices.whereType<Map>().map((o) {
        return PostOfficeItem(
          name: o['Name']?.toString() ?? '',
          branchType: o['BranchType']?.toString() ?? '',
          deliveryStatus: o['DeliveryStatus']?.toString() ?? '',
          block: o['Block']?.toString() ?? '',
          district: o['District']?.toString() ?? '',
          division: o['Division']?.toString() ?? '',
          state: o['State']?.toString() ?? '',
          pincode: o['Pincode']?.toString() ?? '',
        );
      }).toList();
      if (items.isNotEmpty) {
        await OfflineCache.instance.put(
          'postal_pin',
          key,
          jsonEncode(items.map((e) => e.toJson()).toList()),
          label: 'PIN: $clean',
        );
      }
      return items;
    } catch (_) {
      final cached = await OfflineCache.instance.get(key);
      if (cached != null) {
        try {
          final arr = jsonDecode(cached.payload) as List<dynamic>;
          return arr
              .whereType<Map>()
              .map((e) => PostOfficeItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        } catch (_) {}
      }
      rethrow;
    } finally {
      client.close(force: true);
    }
  }
}

class IfscInfo {
  final String ifsc;
  final String bank;
  final String branch;
  final String address;
  final String city;
  final String district;
  final String state;
  final String micr;
  final String contact;
  final bool upi;
  final bool imps;
  final bool neft;
  final bool rtgs;

  const IfscInfo({
    required this.ifsc,
    required this.bank,
    required this.branch,
    required this.address,
    required this.city,
    required this.district,
    required this.state,
    required this.micr,
    required this.contact,
    required this.upi,
    required this.imps,
    required this.neft,
    required this.rtgs,
  });

  Map<String, dynamic> toJson() => {
        'IFSC': ifsc,
        'BANK': bank,
        'BRANCH': branch,
        'ADDRESS': address,
        'CITY': city,
        'DISTRICT': district,
        'STATE': state,
        'MICR': micr,
        'CONTACT': contact,
        'UPI': upi,
        'IMPS': imps,
        'NEFT': neft,
        'RTGS': rtgs,
      };

  factory IfscInfo.fromJson(Map<String, dynamic> o, {String fallbackIfsc = ''}) => IfscInfo(
        ifsc: o['IFSC']?.toString() ?? fallbackIfsc,
        bank: o['BANK']?.toString() ?? '',
        branch: o['BRANCH']?.toString() ?? '',
        address: o['ADDRESS']?.toString() ?? '',
        city: o['CITY']?.toString() ?? '',
        district: o['DISTRICT']?.toString() ?? '',
        state: o['STATE']?.toString() ?? '',
        micr: o['MICR']?.toString() ?? '',
        contact: o['CONTACT']?.toString() ?? '',
        upi: o['UPI'] == true,
        imps: o['IMPS'] == true,
        neft: o['NEFT'] == true,
        rtgs: o['RTGS'] == true,
      );
}

class IfscApi {
  IfscApi._();

  static Future<IfscInfo> lookup(String ifscCode) async {
    final clean = ifscCode.trim().toUpperCase();
    if (clean.length != 11) {
      throw StateError('सही 11 अंकों का IFSC कोड दर्ज करें।');
    }
    final key = 'ifsc:$clean';
    final uri = Uri.https('ifsc.razorpay.com', '/$clean');
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final resp = await req.close().timeout(const Duration(seconds: 20));
      final body = await utf8.decoder.bind(resp).join();
      if (resp.statusCode == 404) {
        throw StateError('यह IFSC कोड नहीं मिला। कृपया कोड दोबारा जांचें।');
      }
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw StateError('HTTP ${resp.statusCode}');
      }
      final o = jsonDecode(body) as Map<String, dynamic>;
      final info = IfscInfo.fromJson(o, fallbackIfsc: clean);
      await OfflineCache.instance.put(
        'ifsc',
        key,
        jsonEncode(info.toJson()),
        label: '$clean (${info.bank})',
      );
      return info;
    } catch (_) {
      final cached = await OfflineCache.instance.get(key);
      if (cached != null) {
        try {
          final o = jsonDecode(cached.payload) as Map<String, dynamic>;
          return IfscInfo.fromJson(o, fallbackIfsc: clean);
        } catch (_) {}
      }
      rethrow;
    } finally {
      client.close(force: true);
    }
  }
}
