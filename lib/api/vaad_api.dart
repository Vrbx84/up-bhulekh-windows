/// vaad.up.gov.in (RCCMS revenue court) native client.
/// Direct 1:1 Dart port of Vrbx84/up-bhulekh Android VaadApi.kt.
///
/// ASP.NET WebForms client with cookie jar, __VIEWSTATE / __EVENTVALIDATION
/// postbacks, placeholder value preservation, truncation retry until </html>,
/// and 3 search modes: Case No, Gata-wise, and Party Name-wise.
import 'dart:convert';
import 'dart:io';

import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';

class VaadSession {
  final Map<String, String> _cookies = {};
  String _page = '';
  final Map<String, String> _placeholders = {};

  final Map<String, String> _gataSel = {
    '${VaadApi._p}ddl_district': '0',
    '${VaadApi._p}ddl_tehsil': '0',
    '${VaadApi._p}ddl_pargana': '0',
    '${VaadApi._p}ddl_village': '0',
  };

  String _partyLevel = '3';
  final Map<String, String> _partySel = {
    '${VaadApi._q}dropdown_mandal': '0',
    '${VaadApi._q}dropdown_dist': '0',
    '${VaadApi._q}DropDown_Tehsil': '0',
    '${VaadApi._q}Dropdown_Court': '',
  };

  void _saveCookies(List<Cookie> list) {
    for (final c in list) {
      _cookies[c.name] = c.value;
    }
  }

  String _cookieHeader() =>
      _cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');

  static String _encodeForm(Map<String, String> fields) => fields.entries
      .map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
      .join('&');

  void _notePlaceholders(String html, Iterable<String> names) {
    for (final name in names) {
      final opts = VaadApi.selectOptions(html, name);
      if (opts.isNotEmpty) {
        _placeholders[name] = opts.first.value;
      }
    }
  }

  String _placeholder(String name, String fallback) => _placeholders[name] ?? fallback;

  Future<String> _request(String url, Map<String, String>? fields) async {
    Object? lastError;
    for (int attempt = 0; attempt < 10; attempt++) {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      try {
        final uri = Uri.parse(url);
        final req = fields != null
            ? await client.postUrl(uri)
            : await client.getUrl(uri);
        req.headers.set(
          HttpHeaders.userAgentHeader,
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120 Safari/537.36',
        );
        req.headers.set(HttpHeaders.acceptHeader, 'text/html,application/xhtml+xml');
        req.headers.set('Accept-Language', 'hi-IN,hi;q=0.9,en;q=0.8');
        req.headers.set('Referer', VaadApi._base);
        if (_cookies.isNotEmpty) {
          req.headers.set(HttpHeaders.cookieHeader, _cookieHeader());
        }
        if (fields != null) {
          req.headers.set(
            HttpHeaders.contentTypeHeader,
            'application/x-www-form-urlencoded; charset=UTF-8',
          );
          final body = utf8.encode(_encodeForm(fields));
          req.contentLength = body.length;
          req.add(body);
        }
        final resp = await req.close().timeout(const Duration(seconds: 30));
        _saveCookies(resp.cookies);
        final text = await utf8.decoder.bind(resp).join();
        if (text.toLowerCase().contains('</html>') &&
            !text.contains('Something Bad Happened')) {
          _page = text;
          return text;
        }
      } catch (e) {
        lastError = e;
      } finally {
        client.close(force: true);
      }
      if (attempt < 9) {
        await Future<void>.delayed(const Duration(milliseconds: 600));
      }
    }
    throw lastError ?? StateError('vaad portal empty reply');
  }

  Map<String, String> _formFields(Map<String, String> overrides) {
    final fields = Map<String, String>.from(VaadApi.hiddenFields(_page));
    fields.putIfAbsent('__EVENTTARGET', () => '');
    fields.putIfAbsent('__EVENTARGUMENT', () => '');
    fields.addAll(overrides);
    return fields;
  }

  MapEntry<String, String> _submitButton() =>
      VaadApi.findSubmitButton(_page) ??
      const MapEntry('${VaadApi._p}btn_submit', 'प्रदर्शित करें');

  // ---------- 1) Case-number search ----------

  Future<VaadResult> searchByCaseNo(String caseNo) async {
    final clean = caseNo.trim();
    final key = 'vaad_case:${clean.toUpperCase()}';
    try {
      await _request('${VaadApi._base}Search_CaseAutoNo.aspx', null);
      final btn = _submitButton();
      final html = await _request(
        '${VaadApi._base}Search_CaseAutoNo.aspx',
        _formFields({
          '__EVENTTARGET': '',
          '__EVENTARGUMENT': '',
          '${VaadApi._p}txt_autono': clean,
          '${VaadApi._p}hdn_autono': '',
          btn.key: btn.value,
        }),
      );
      final result = VaadApi.parseResult(html);
      if (result.rows.isNotEmpty) {
        await OfflineCache.instance.put(
          'vaad',
          key,
          jsonEncode(result.toJson()),
          label: 'वाद: $clean',
        );
      }
      return result;
    } catch (_) {
      final cached = await OfflineCache.instance.get(key);
      if (cached != null) {
        try {
          return VaadResult.fromJson(
            Map<String, dynamic>.from(jsonDecode(cached.payload) as Map),
            fromCache: true,
            savedAtMs: cached.savedAtMs,
          );
        } catch (_) {}
      }
      rethrow;
    }
  }

  // ---------- 2) Gata-wise search ----------

  Future<List<VaadOption>> startGata() async {
    final html = await _request('${VaadApi._base}Search_Gata_Wise.aspx', null);
    _notePlaceholders(html, _gataSel.keys);
    for (final name in _gataSel.keys.toList()) {
      _gataSel[name] = VaadApi._selectedValue(VaadApi.selectOptions(html, name));
    }
    final districts = VaadApi._realOptions(
      VaadApi.selectOptions(html, '${VaadApi._p}ddl_district'),
    );
    if (districts.isEmpty) throw StateError('district list empty');
    return districts;
  }

  /// level: 0=district, 1=tehsil, 2=pargana, 3=village
  Future<List<VaadOption>> gataCascade(int level, String value) async {
    final names = _gataSel.keys.toList();
    _gataSel[names[level]] = value;
    for (int i = level + 1; i < names.length; i++) {
      _gataSel[names[i]] = _placeholder(names[i], _gataSel[names[i]] ?? '0');
    }
    final overrides = <String, String>{
      '__EVENTTARGET': names[level],
      '__EVENTARGUMENT': '',
      ..._gataSel,
      '${VaadApi._p}txt_gata_sankhya': '',
    };
    final html = await _request(
      '${VaadApi._base}Search_Gata_Wise.aspx',
      _formFields(overrides),
    );
    _notePlaceholders(html, names);
    for (final name in names) {
      final opts = VaadApi.selectOptions(html, name);
      if (opts.isNotEmpty) {
        _gataSel[name] = VaadApi._selectedValue(opts);
      }
    }
    if (level >= 3) return const [];
    final next = VaadApi._realOptions(VaadApi.selectOptions(html, names[level + 1]));
    if (next.isEmpty) throw StateError('cascade list empty');
    return next;
  }

  void setGataVillage(String value) {
    _gataSel['${VaadApi._p}ddl_village'] = value;
  }

  Future<VaadResult> searchByGata(String gataNo) async {
    final clean = gataNo.trim();
    final villageCode = _gataSel['${VaadApi._p}ddl_village'] ?? '0';
    final key = 'vaad_gata:$villageCode|$clean';
    try {
      final btn = _submitButton();
      final overrides = <String, String>{
        '__EVENTTARGET': '',
        '__EVENTARGUMENT': '',
        ..._gataSel,
        '${VaadApi._p}txt_gata_sankhya': clean,
        btn.key: btn.value,
      };
      final html = await _request(
        '${VaadApi._base}Search_Gata_Wise.aspx',
        _formFields(overrides),
      );
      final result = VaadApi.parseResult(html);
      if (result.rows.isNotEmpty) {
        await OfflineCache.instance.put(
          'vaad',
          key,
          jsonEncode(result.toJson()),
          label: 'गाटा वाद: $clean',
        );
      }
      return result;
    } catch (_) {
      final cached = await OfflineCache.instance.get(key);
      if (cached != null) {
        try {
          return VaadResult.fromJson(
            Map<String, dynamic>.from(jsonDecode(cached.payload) as Map),
            fromCache: true,
            savedAtMs: cached.savedAtMs,
          );
        } catch (_) {}
      }
      rethrow;
    }
  }

  // ---------- 3) Party-wise search ----------

  Future<MapEntry<List<VaadOption>, List<VaadOption>>> startParty({
    String level = '3',
  }) async {
    await _request('${VaadApi._base}Search_Party_Wise.aspx', null);
    final idx = VaadApi._radioDomOrder.indexOf(level);
    final html = await _partyPostback(
      target: '${VaadApi._q}Checkbox_Select_Level\$$idx',
      level: level,
    );
    final years = VaadApi.selectOptions(html, '${VaadApi._p}dropdown_caseyear')
        .map((it) => it.value == '0' ? const VaadOption('0', 'सभी वर्ष') : it)
        .toList();
    final mandals = VaadApi._realOptions(
      VaadApi.selectOptions(html, '${VaadApi._q}dropdown_mandal'),
    );
    if (mandals.isEmpty) throw StateError('mandal list empty');
    return MapEntry(mandals, years);
  }

  Future<List<VaadOption>> partyLevelChange(String level) async {
    for (final name in _partySel.keys.toList()) {
      _partySel[name] = _placeholder(name, _partySel[name] ?? '0');
    }
    final idx = VaadApi._radioDomOrder.indexOf(level);
    final html = await _partyPostback(
      target: '${VaadApi._q}Checkbox_Select_Level\$$idx',
      level: level,
    );
    final mandals = VaadApi._realOptions(
      VaadApi.selectOptions(html, '${VaadApi._q}dropdown_mandal'),
    );
    if (mandals.isEmpty) throw StateError('mandal list empty');
    return mandals;
  }

  /// level: 0=mandal, 1=district, 2=tehsil, 3=court
  Future<List<VaadOption>> partyCascade(int level, String value) async {
    final names = _partySel.keys.toList();
    _partySel[names[level]] = value;
    for (int i = level + 1; i < names.length; i++) {
      _partySel[names[i]] = _placeholder(names[i], _partySel[names[i]] ?? '0');
    }
    final html = await _partyPostback(target: names[level], level: _partyLevel);
    for (final name in names) {
      final opts = VaadApi.selectOptions(html, name);
      if (opts.isNotEmpty) {
        _partySel[name] = VaadApi._selectedValue(opts);
      }
    }
    if (level >= 3) return const [];
    final next = VaadApi._realOptions(VaadApi.selectOptions(html, names[level + 1]));
    if (next.isEmpty) throw StateError('cascade list empty');
    return next;
  }

  void setPartyCourt(String value) {
    _partySel['${VaadApi._q}Dropdown_Court'] = value;
  }

  Future<VaadResult> searchByParty({
    required String petType,
    required String caseYear,
    required String name,
  }) async {
    final clean = name.trim();
    final key = 'vaad_party:$_partyLevel|$petType|$caseYear|${clean.toLowerCase()}';
    try {
      final btn = _submitButton();
      final overrides = _partyFields(_partyLevel);
      overrides['__EVENTTARGET'] = '';
      overrides['__EVENTARGUMENT'] = '';
      overrides['${VaadApi._p}pet_type'] = petType;
      overrides['${VaadApi._p}dropdown_caseyear'] = caseYear;
      overrides['${VaadApi._p}txtname'] = clean;
      overrides[btn.key] = btn.value;
      final html = await _request(
        '${VaadApi._base}Search_Party_Wise.aspx',
        _formFields(overrides),
      );
      final result = VaadApi.parseResult(html);
      if (result.rows.isNotEmpty) {
        await OfflineCache.instance.put(
          'vaad',
          key,
          jsonEncode(result.toJson()),
          label: 'वाद नाम: $clean',
        );
      }
      return result;
    } catch (_) {
      final cached = await OfflineCache.instance.get(key);
      if (cached != null) {
        try {
          return VaadResult.fromJson(
            Map<String, dynamic>.from(jsonDecode(cached.payload) as Map),
            fromCache: true,
            savedAtMs: cached.savedAtMs,
          );
        } catch (_) {}
      }
      rethrow;
    }
  }

  Map<String, String> _partyFields(String level) => {
        '${VaadApi._q}Checkbox_Select_Level': level,
        ..._partySel,
        '${VaadApi._p}pet_type': 'P',
        '${VaadApi._p}dropdown_caseyear': '0',
        '${VaadApi._p}txtname': '',
      };

  Future<String> _partyPostback({required String target, required String level}) async {
    _partyLevel = level;
    final overrides = _partyFields(level);
    overrides['__EVENTTARGET'] = target;
    overrides['__EVENTARGUMENT'] = '';
    final html = await _request(
      '${VaadApi._base}Search_Party_Wise.aspx',
      _formFields(overrides),
    );
    _notePlaceholders(html, _partySel.keys);
    for (final name in _partySel.keys.toList()) {
      final opts = VaadApi.selectOptions(html, name);
      if (opts.isNotEmpty) {
        _partySel[name] = VaadApi._selectedValue(opts);
      }
    }
    return html;
  }

  // ---------- 4) Case detail ----------

  Future<VaadDetail> caseDetail(String detailUrl) async {
    final url = detailUrl.toLowerCase().startsWith('http')
        ? detailUrl
        : detailUrl.startsWith('/')
            ? 'https://vaad.up.gov.in$detailUrl'
            : '${VaadApi._base}$detailUrl';
    final key = 'vaad_detail:$url';
    try {
      final html = await _request(url, null);
      final detail = VaadApi.parseDetail(html);
      if (detail.pairs.isNotEmpty || detail.text.trim().isNotEmpty) {
        await OfflineCache.instance.put(
          'vaad_detail',
          key,
          jsonEncode(detail.toJson()),
          label: detail.pairs.isNotEmpty ? detail.pairs.first.value : 'वाद विवरण',
        );
      }
      return detail;
    } catch (_) {
      final cached = await OfflineCache.instance.get(key);
      if (cached != null) {
        try {
          return VaadDetail.fromJson(
            Map<String, dynamic>.from(jsonDecode(cached.payload) as Map),
          );
        } catch (_) {}
      }
      rethrow;
    }
  }
}

class VaadApi {
  VaadApi._();

  static const String _base = 'https://vaad.up.gov.in/';
  static const String _p = 'ctl00\$ContentPlaceHolder_revcourt\$';
  static const String _q = '${_p}loc_Details_ltrl\$';

  static const int modeCase = 0;
  static const int modeGata = 1;
  static const int modeParty = 2;

  static const List<VaadOption> partyLevels = [
    VaadOption('1', 'मण्डल स्तर'),
    VaadOption('2', 'जनपद स्तर'),
    VaadOption('3', 'तहसील स्तर'),
  ];

  static const List<String> _radioDomOrder = ['4', '5', '6', '7', '1', '2', '3'];

  static final RegExp _inputTag = RegExp(r'<input\b[^>]*>', caseSensitive: false);
  static final RegExp _attr = RegExp(r'(\w[\w-]*)\s*=\s*("[^"]*"|' "'" r"[^']*'" r'|[^\s>]+)');
  static final RegExp _scriptStyle = RegExp(
    r'<(script|style)\b[\s\S]*?</\1>',
    caseSensitive: false,
  );
  static final RegExp _tag = RegExp(r'<[^>]+>');
  static final RegExp _detailHref = RegExp(
    r'''href\s*=\s*["']([^"']*case_all_detail\.aspx[^"']*)["']''',
    caseSensitive: false,
  );
  static final RegExp _totalRe = RegExp(r'कुल\s*प्रविष्टि[याँ]*\s*[:\-]?\s*(\d+)');

  static Map<String, String> _attrs(String tag) {
    final map = <String, String>{};
    for (final m in _attr.allMatches(tag)) {
      final k = (m.group(1) ?? '').toLowerCase();
      var v = m.group(2) ?? '';
      if (v.length >= 2 &&
          ((v.startsWith('"') && v.endsWith('"')) ||
              (v.startsWith("'") && v.endsWith("'")))) {
        v = v.substring(1, v.length - 1);
      }
      map[k] = v;
    }
    return map;
  }

  static Map<String, String> hiddenFields(String html) {
    final fields = <String, String>{};
    for (final m in _inputTag.allMatches(html)) {
      final a = _attrs(m.group(0) ?? '');
      if ((a['type'] ?? '').toLowerCase() == 'hidden') {
        final name = a['name'];
        if (name == null) continue;
        fields[name] = decodeEntities(a['value'] ?? '');
      }
    }
    return fields;
  }

  static MapEntry<String, String>? findSubmitButton(String html) {
    MapEntry<String, String>? fallback;
    for (final m in _inputTag.allMatches(html)) {
      final a = _attrs(m.group(0) ?? '');
      if ((a['type'] ?? '').toLowerCase() != 'submit') continue;
      final name = a['name'];
      if (name == null) continue;
      final pair = MapEntry(name, decodeEntities(a['value'] ?? ''));
      final lower = name.toLowerCase();
      if (lower.contains('btn_submit') ||
          lower.contains('btn_search') ||
          lower.contains('btn_show') ||
          lower.contains('btn_display')) {
        return pair;
      }
      if (fallback == null && lower.contains('btn')) fallback = pair;
    }
    return fallback;
  }

  static List<VaadOption> selectOptions(String html, String selectName) {
    final esc = RegExp.escape(selectName);
    final selectRe = RegExp(
      '<select\\b[^>]*\\bname\\s*=\\s*["\']$esc["\'][^>]*>([\\s\\S]*?)</select>',
      caseSensitive: false,
    );
    final body = selectRe.firstMatch(html)?.group(1);
    if (body == null) return const [];
    final optionRe = RegExp(r'<option\b([^>]*)>([\s\S]*?)</option>', caseSensitive: false);
    return optionRe.allMatches(body).map((m) {
      final rawAttrs = m.group(1) ?? '';
      final a = _attrs('<option$rawAttrs>');
      final label = cleanText(m.group(2) ?? '');
      return VaadOption(
        decodeEntities(a['value'] ?? label),
        label,
        selected: a.containsKey('selected') ||
            rawAttrs.toLowerCase().contains('selected'),
      );
    }).toList();
  }

  static String _selectedValue(List<VaadOption> options) {
    for (final o in options) {
      if (o.selected) return o.value;
    }
    return options.isNotEmpty ? options.first.value : '';
  }

  static List<VaadOption> _realOptions(List<VaadOption> options) => options.where((it) {
        final l = it.label.toLowerCase();
        return it.value.trim().isNotEmpty &&
            it.value != '0' &&
            !it.label.contains('चुनें') &&
            !it.label.contains('चुने') &&
            !l.contains('select');
      }).toList();

  static String decodeEntities(String text) {
    var s = text
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&');
    s = s.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
      final code = int.tryParse(m.group(1) ?? '');
      return code != null ? String.fromCharCode(code) : m.group(0)!;
    });
    s = s.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
      final code = int.tryParse(m.group(1) ?? '', radix: 16);
      return code != null ? String.fromCharCode(code) : m.group(0)!;
    });
    return s;
  }

  static String cleanText(String fragment) => decodeEntities(
        fragment.replaceAll(_scriptStyle, ' ').replaceAll(_tag, ' '),
      ).replaceAll(RegExp(r'\s+'), ' ').trim();

  static String cleanLines(String html) {
    var s = html.replaceAll(_scriptStyle, ' ');
    s = s.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
    s = s.replaceAll(RegExp(r'</(tr|p|div|li|h[1-6]|table)>', caseSensitive: false), '\n');
    s = s.replaceAll(RegExp(r'</t[dh]>', caseSensitive: false), '  ');
    s = decodeEntities(s.replaceAll(_tag, ''));
    return s
        .split('\n')
        .map((line) => line.replaceAll(RegExp(r'[ \t]+'), ' ').trim())
        .where((line) => line.isNotEmpty)
        .join('\n');
  }

  static String _tableFragment(String html, int start) {
    final tagRe = RegExp(r'<table\b|</table>', caseSensitive: false);
    int depth = 0;
    for (final m in tagRe.allMatches(html, start)) {
      if ((m.group(0) ?? '').startsWith('</')) {
        depth--;
        if (depth == 0) return html.substring(start, m.end);
      } else {
        depth++;
      }
    }
    return html.substring(start);
  }

  static String? _gridFragment(String html) {
    final gridTable = RegExp(
      r'''<table\b[^>]*\bid\s*=\s*["'][^"']*(?:DBGrid|Grid)[^"']*["'][^>]*>''',
      caseSensitive: false,
    ).firstMatch(html);
    if (gridTable != null) return _tableFragment(html, gridTable.start);
    final tableStart = RegExp(r'<table\b[^>]*>', caseSensitive: false);
    for (final m in tableStart.allMatches(html)) {
      final fragment = _tableFragment(html, m.start);
      if (_detailHref.hasMatch(fragment)) return fragment;
    }
    return null;
  }

  static VaadResult parseResult(String html) {
    final text = cleanLines(html);
    final tm = _totalRe.firstMatch(text);
    final total = tm != null ? 'कुल प्रविष्टियाँ : ${tm.group(1)}' : null;
    if (text.contains('वाद संख्या मौजूद नहीं है')) {
      return VaadResult(
        headers: const [],
        rows: const [],
        totalText: total,
        message: 'वाद संख्या मौजूद नहीं है',
      );
    }
    final grid = _gridFragment(html);
    if (grid == null) {
      final body = _meaningfulText(text);
      return VaadResult(
        headers: const [],
        rows: const [],
        totalText: total,
        message: body.isEmpty ? 'कोई वाद नहीं मिला।' : body,
      );
    }
    final rowRe = RegExp(r'<tr\b[^>]*>([\s\S]*?)</tr>', caseSensitive: false);
    final cellRe = RegExp(r'<t[dh]\b[^>]*>([\s\S]*?)</t[dh]>', caseSensitive: false);
    List<String> headers = const [];
    final rows = <VaadRow>[];
    for (final rm in rowRe.allMatches(grid)) {
      final rowHtml = rm.group(1) ?? '';
      final cells = cellRe
          .allMatches(rowHtml)
          .map((cm) => cleanText(cm.group(1) ?? ''))
          .toList();
      if (cells.isEmpty || cells.every((c) => c.isEmpty)) continue;
      final dm = _detailHref.firstMatch(rowHtml);
      final detailUrl = dm != null ? decodeEntities(dm.group(1) ?? '') : null;
      final joined = cells.join(' ');
      if (joined.contains('कुल प्रविष्टि')) continue;
      if (cells.length == 1 &&
          detailUrl == null &&
          cells[0].replaceAll(RegExp(r'[\d\s.…]+'), '').isEmpty) {
        continue;
      }
      final hasDigit = cells.any((c) => RegExp(r'\d').hasMatch(c));
      final isHeaderRow = rowHtml.toLowerCase().contains('<th') ||
          (headers.isEmpty &&
              rows.isEmpty &&
              detailUrl == null &&
              cells.length >= 3 &&
              !hasDigit);
      if (isHeaderRow && headers.isEmpty) {
        headers = cells;
        continue;
      }
      rows.add(VaadRow(cells, detailUrl));
    }
    String? message;
    if (rows.isEmpty) {
      if (text.contains('कोई') &&
          (text.contains('नहीं') || text.contains('उपलब्ध नहीं'))) {
        final matchLine = _meaningfulText(text)
            .split('\n')
            .firstWhere((l) => l.contains('नहीं'), orElse: () => 'कोई वाद नहीं मिला।');
        message = matchLine;
      } else {
        message = 'कोई वाद नहीं मिला।';
      }
    }
    return VaadResult(
      headers: headers,
      rows: rows,
      totalText: total,
      message: message,
    );
  }

  static VaadDetail parseDetail(String html) {
    final rowRe = RegExp(r'<tr\b[^>]*>([\s\S]*?)</tr>', caseSensitive: false);
    final cellRe = RegExp(r'<t[dh]\b[^>]*>([\s\S]*?)</t[dh]>', caseSensitive: false);
    final pairs = <MapEntry<String, String>>[];
    for (final rm in rowRe.allMatches(html)) {
      final cells = cellRe
          .allMatches(rm.group(1) ?? '')
          .map((cm) => cleanText(cm.group(1) ?? ''))
          .where((c) => c.isNotEmpty)
          .toList();
      if (cells.length == 2) {
        final label = cells[0].replaceAll(RegExp(r':+$'), '').trim();
        final value = cells[1];
        if (label.length >= 2 && label.length <= 80 && value.isNotEmpty) {
          if (pairs.isEmpty ||
              pairs.last.key != label ||
              pairs.last.value != value) {
            pairs.add(MapEntry(label, value));
          }
        }
      }
    }
    return VaadDetail(
      pairs.take(200).toList(),
      _meaningfulText(cleanLines(html)),
    );
  }

  static String _meaningfulText(String text) {
    const chrome = [
      'राजस्व परिषद',
      'उत्तर प्रदेश',
      'Revenue Council',
      'Home',
      'मुख्य पृष्ठ',
      'Copyright',
      'सर्वाधिकार',
      'NIC',
      'Last Updated',
      'अंतिम अद्यतन',
    ];
    return text.split('\n').where((line) {
      if (line.length <= 2) return false;
      for (final c in chrome) {
        if (line == c || (line.startsWith('$c ') && line.length < 60)) {
          return false;
        }
      }
      return true;
    }).join('\n').trim();
  }
}
