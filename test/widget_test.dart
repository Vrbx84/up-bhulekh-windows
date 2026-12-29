import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/api/ecourts_api.dart';
import 'package:up_bhulekh_windows/api/mandi_api.dart';
import 'package:up_bhulekh_windows/api/ncert_api.dart';
import 'package:up_bhulekh_windows/api/officer_directory_api.dart';
import 'package:up_bhulekh_windows/main.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/screens/land_glossary_screen.dart';
import 'package:up_bhulekh_windows/screens/saved_pdfs_screen.dart';
import 'package:up_bhulekh_windows/utils/app_store.dart';
import 'package:up_bhulekh_windows/utils/csv_export.dart';
import 'package:up_bhulekh_windows/utils/district_land_units.dart';
import 'package:up_bhulekh_windows/utils/edistrict_status_helper.dart';
import 'package:up_bhulekh_windows/utils/hindi_matcher.dart';
import 'package:up_bhulekh_windows/utils/khatauni_pdf.dart';
import 'package:up_bhulekh_windows/utils/live_sync_engine.dart';
import 'package:up_bhulekh_windows/utils/offline_cache.dart';
import 'package:up_bhulekh_windows/utils/pinned_services.dart';
import 'package:up_bhulekh_windows/utils/records_vault.dart';
import 'package:up_bhulekh_windows/utils/up_guides_data.dart';
import 'package:up_bhulekh_windows/utils/windows_scheduler.dart';
import 'package:up_bhulekh_windows/utils/windows_toast.dart';

void main() {
  testWidgets('UpBhulekhApp renders UP Info Hub dashboard with category tabs and badges',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    LiveSyncEngine.disableAutoSyncForTest = true;
    addTearDown(() => LiveSyncEngine.disableAutoSyncForTest = false);
    await tester.pumpWidget(const UpBhulekhApp());
    await tester.pump();
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.text('UP Info Hub'), findsOneWidget);
    expect(find.text('नाम खोजें'), findsOneWidget);
    expect(find.textContaining('भूमि रिकॉर्ड'), findsOneWidget);
    expect(find.textContaining('मंडी व मौसम'), findsOneWidget);
    expect(find.textContaining('सरकारी पोर्टल'), findsOneWidget);
    expect(find.textContaining('शिक्षा व नौकरी'), findsOneWidget);
    expect(find.textContaining('रिज़ल्ट व यूनिवर्सिटी'), findsOneWidget);
    expect(find.textContaining('टूल्स व सेटिंग'), findsOneWidget);
    expect(find.text('Native'), findsWidgets);
    expect(find.text('Hybrid'), findsOneWidget);
    expect(find.text('Offline'), findsWidgets);
  });

  test('MandiApi parses Agmarknet JSON records and includes Uttar Pradesh', () {
    expect(MandiApi.states.any((s) => s.english == 'Uttar Pradesh'), isTrue);
    final res = MandiApi.parseResultJson(
      '{"total":1,"updated_date":"2026-12-27","records":[{"state":"Uttar Pradesh","district":"Pratapgarh","market":"Patti","commodity":"Wheat","variety":"Other","grade":"FAQ","arrival_date":"27/12/2026","min_price":"2300","max_price":"2450","modal_price":2400}]}',
      isSampleKey: true,
    );
    expect(res.total, 1);
    expect(res.records.first.commodity, 'Wheat');
    expect(res.records.first.minPrice, 2300);
    expect(res.records.first.modalPrice, 2400);
    expect(
      MandiApi.cacheKeyFor('Uttar Pradesh', district: ' Pratapgarh '),
      'mandi:uttar pradesh|pratapgarh|',
    );
  });

  test('District list contains all 75 UP districts including Pratapgarh', () {
    expect(BhulekhApi.districts.length, 75);
    expect(
      BhulekhApi.districts.any((d) => d.code == '173' && d.english == 'Pratapgarh'),
      isTrue,
    );
  });

  test('HindiMatcher matches English Roman queries against Devanagari names', () {
    expect(HindiMatcher.matches('Asgar Ali', 'असगर अली'), isTrue);
    expect(HindiMatcher.matches('Mo Moosa', 'मो० मूसा'), isTrue);
    expect(HindiMatcher.matches('Maqsood Ahmad', 'मकसूद अहमद'), isTrue);
    expect(HindiMatcher.matches('Abdul Rauf', 'अब्दुल रऊफ'), isTrue);
    expect(HindiMatcher.matches('Ram Kumar', 'राम कुमार'), isTrue);
    expect(HindiMatcher.matches('Kansapatti', 'कंसा पट्टी'), isTrue);
    expect(HindiMatcher.matches('असगर अली', 'असगर अली'), isTrue);
    expect(HindiMatcher.matches('Asgar Ali', 'राम प्रसाद'), isFalse);
  });

  test('AppStore detects khatauni monitor changes and persists favorites', () async {
    SharedPreferences.setMockInitialValues({});
    const d = District('173', 'प्रतापगढ', 'Pratapgarh');
    const t = Tehsil('00873', 'पट्टी', 'Patti');
    const v = Village('159132', 'कंसा पट्टी', 'Kansa Patti', 'पट्टी');
    const ror1 = RorDetail(
      khata: '00152',
      uniqueCode: '1591320551000012',
      khasras: [MapEntry('551', '0.603000')],
      owners: [RorOwner(name: 'अ० गफार', father: 'बाबू', address: '', share: '', hissa: '')],
      landTypes: ['1-क'],
      remarks: ['पुराना आदेश'],
      revenuePayable: '10.00',
      khasraDetails: [RorKhasra(khasra: '551', area: '0.603000', year: '1425')],
    );
    const ror2 = RorDetail(
      khata: '00152',
      uniqueCode: '1591320551000012',
      khasras: [MapEntry('551', '0.603000')],
      owners: [
        RorOwner(name: 'अ० गफार', father: 'बाबू', address: '', share: '', hissa: ''),
        RorOwner(name: 'नया वारिस', father: 'अ० गफार', address: '', share: '', hissa: ''),
      ],
      landTypes: ['1-क'],
      remarks: ['पुराना आदेश', 'नया वरासत आदेश'],
      revenuePayable: '10.00',
      khasraDetails: [RorKhasra(khasra: '551', area: '0.603000', year: '1425')],
      chargeTexts: ['बैंक बंधक'],
    );

    final added = await AppStore.addOrUpdateMonitored(
      district: d,
      tehsil: t,
      village: v,
      khata: '00152',
      uniqueCode: '1591320551000012',
      ownerLabel: 'अ० गफार',
      detail: ror1,
    );
    expect(added, isTrue);
    final list = await AppStore.loadMonitored();
    expect(list.length, 1);

    final diffs = AppStore.diffMonitored(list.first, ror2);
    expect(diffs.length, greaterThanOrEqualTo(3));
    expect(diffs.any((e) => e.contains('खातेदार')), isTrue);
    expect(diffs.any((e) => e.contains('बंधक')), isTrue);
    expect(diffs.any((e) => e.contains('आदेश')), isTrue);

    final fv = FavoriteVillage(district: d, tehsil: t, village: v);
    expect(await AppStore.toggleFavoriteVillage(fv), isTrue);
    expect((await AppStore.loadFavoriteVillages()).length, 1);
  });

  test('CsvExport prepends UTF-8 BOM for Hindi Excel compatibility', () {
    const d = District('173', 'प्रतापगढ', 'Pratapgarh');
    const t = Tehsil('00873', 'पट्टी', 'Patti');
    const v = Village('159132', 'कंसा पट्टी', 'Kansa Patti', 'पट्टी');
    final csv = CsvExport.buildOwnersCsv(
      district: d,
      tehsil: t,
      village: v,
      owners: const [Owner('असगर अली', 'मोहम्मद, खान')],
    );
    expect(csv.startsWith('\uFEFF'), isTrue);
    expect(csv.contains('असगर अली'), isTrue);
    expect(csv.contains('"मोहम्मद, खान"'), isTrue);
  });

  test('DistrictLandUnits covers all 75 UP districts and estimates stamp duty', () {
    expect(DistrictLandUnits.all.length, 75);
    final pratapgarh = DistrictLandUnits.byCode('173');
    expect(pratapgarh.districtEnglish, 'Pratapgarh');
    expect(pratapgarh.hectareToPuccaBigha, closeTo(3.9537, 0.01));
    expect(pratapgarh.hectareToKachchaBigha, closeTo(11.861, 0.05));

    final female = DistrictLandUnits.estimateStampDuty(
      marketValueInr: 1000000,
      femaleBuyer: true,
    );
    expect(female['stampRatePercent'], closeTo(6.0, 0.01));
    expect(female['stampDuty'], closeTo(60000, 1));
    expect(female['registrationFee'], closeTo(10000, 1));
    expect(female['total'], closeTo(70000, 1));
  });

  test('RecordsVault adds, exports JSON/CSV, imports, and deletes entries', () async {
    SharedPreferences.setMockInitialValues({});
    final saved = await RecordsVault.add(
      category: 'khatauni',
      title: 'गाटा 551 कंसा पट्टी',
      subtitle: 'खाता 00152',
      details: 'कुल क्षेत्रफल 0.6030 हेक्टेयर',
    );
    expect((await RecordsVault.loadAll()).length, 1);

    final jsonStr = await RecordsVault.exportJsonString();
    expect(jsonStr.contains('गाटा 551 कंसा पट्टी'), isTrue);

    final csvStr = await RecordsVault.exportCsvString();
    expect(csvStr.startsWith('\uFEFF'), isTrue);
    expect(csvStr.contains('खतौनी'), isTrue);

    await RecordsVault.deleteById(saved.id);
    expect((await RecordsVault.loadAll()).isEmpty, isTrue);

    final restored = await RecordsVault.importFromJsonString(jsonStr);
    expect(restored, 1);
    expect((await RecordsVault.loadAll()).length, 1);
  });

  test('UpGuidesData contains Hindi checklists and application drafts', () {
    expect(UpGuidesData.all.length, greaterThanOrEqualTo(8));
    for (final g in UpGuidesData.all) {
      expect(g.documents, isNotEmpty);
      expect(g.steps, isNotEmpty);
      expect(g.draftTemplate.trim(), isNotEmpty);
    }
  });

  test('OfflineCache supports put/get, LRU cap, stats, selective clear, and offline fallback', () async {
    var fakeNow = 1000000;
    final tmpDir = await Directory.systemTemp.createTemp('up_info_hub_cache_test_');
    addTearDown(() async {
      if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
    });

    final cache = OfflineCache(
      directoryOverride: tmpDir,
      maxBytes: 420,
      clockMs: () => fakeNow,
    );

    // Skips blank and captcha payloads
    expect(await cache.put('vaad', 'blank', '   '), isFalse);
    expect(await cache.put('captcha', 'k1', 'imgdata'), isFalse);
    expect(await cache.put('vaad', 'my_captcha_key', 'imgdata'), isFalse);

    // Put/Get + atomic write verification
    expect(await cache.put('weather', 'w1', 'payload-one', label: 'प्रतापगढ़'), isTrue);
    final got1 = await cache.get('w1');
    expect(got1, isNotNull);
    expect(got1!.payload, 'payload-one');
    expect(got1.label, 'प्रतापगढ़');

    // LRU eviction under byte cap
    fakeNow += 1000;
    await cache.put('weather', 'w2', 'X' * 120, label: 'लखनऊ');
    fakeNow += 1000;
    await cache.put('mandi', 'm1', 'Y' * 120, label: 'यूपी मंडी');
    // Accessing w1 makes it newer than w2
    fakeNow += 1000;
    await cache.get('w1', touch: true);
    fakeNow += 1000;
    await cache.put('mandi', 'm2', 'Z' * 120, label: 'प्रयागराज');

    final st = await cache.stats();
    expect(st.totalBytes, lessThanOrEqualTo(420));
    expect(st.byCategory.containsKey('mandi'), isTrue);

    // Selective clear removes only mandi entries
    final removed = await cache.clearCategory('mandi');
    expect(removed, greaterThanOrEqualTo(1));
    expect((await cache.stats()).byCategory.containsKey('mandi'), isFalse);

    // Stale-While-Revalidate returns expired cache when live fetch throws
    fakeNow = 5000000;
    await cache.put('vaad', 'swr_key', '{"ok":true}', label: 'वाद टेस्ट');
    fakeNow += 999999999; // well past freshMs and staleMs
    final swr = await cache.staleWhileRevalidate<bool>(
      category: 'vaad',
      key: 'swr_key',
      label: 'वाद टेस्ट',
      freshMs: 1000,
      staleMs: 5000,
      fetchRaw: () async => throw const SocketException('offline'),
      parse: (raw) => (jsonDecode(raw) as Map)['ok'] == true,
    );
    expect(swr.fromCache, isTrue);
    expect(swr.isStale, isTrue);
    expect(swr.data, isTrue);

    // Hindi helpers
    expect(OfflineCache.formatSizeHi(512), '512 B');
    expect(OfflineCache.formatSizeHi(2048), '2.0 KB');
    expect(OfflineCache.formatTimeAgoHi(10000, nowMs: 10000 + 30000), 'अभी');
    expect(OfflineCache.formatTimeAgoHi(10000, nowMs: 10000 + 5 * 60000), '5 मिनट पहले');
    expect(
      OfflineCache.offlinePillLabel(10000, nowMs: 10000 + 5 * 60000),
      'ऑफ़लाइन सेव डेटा • 5 मिनट पहले',
    );
  });

  test('LiveSyncEngine handles state transitions, offline, partial, duplicate guard, and SHA-256', () async {
    SharedPreferences.setMockInitialValues({});
    final tmpDir = await Directory.systemTemp.createTemp('up_info_hub_sync_test_');
    addTearDown(() async {
      if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
    });
    final logFile = File('${tmpDir.path}/sync.log');

    // Offline transition
    final offlineEngine = LiveSyncEngine(
      probeOverride: () async => false,
      logFileOverride: () async => logFile,
    );
    final offRes = await offlineEngine.syncAll(reason: 'test');
    expect(offRes.state, SyncState.offline);
    expect(offlineEngine.state, SyncState.offline);
    expect(offlineEngine.pillLabel(), 'ऑफ़लाइन मोड • कैश डेटा');

    // Interval persistence
    await offlineEngine.setIntervalMinutes(60);
    await offlineEngine.setAutoEnabled(false);
    final reloaded = LiveSyncEngine(logFileOverride: () async => logFile);
    await reloaded.loadPrefs();
    expect(reloaded.intervalMinutes, 60);
    expect(reloaded.autoEnabled, isFalse);

    // Partial state when one task fails
    final partialEngine = LiveSyncEngine(
      probeOverride: () async => true,
      logFileOverride: () async => logFile,
      taskOverrides: {
        'offlineDbs': () async => 'ok',
        'monitor': () async => throw StateError('boom'),
        'weather': () async => '30°C',
        'mandi': () async => '10',
        'favorites': () async => '0',
        'appUpdate': () async => 'latest',
      },
    );
    final partRes = await partialEngine.syncAll(reason: 'test_partial');
    expect(partRes.state, SyncState.partial);

    // Duplicate-sync guard
    final slowEngine = LiveSyncEngine(
      probeOverride: () async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        return true;
      },
      logFileOverride: () async => logFile,
      taskOverrides: {
        'offlineDbs': () async => 'ok',
        'monitor': () async => 'ok',
        'weather': () async => 'ok',
        'mandi': () async => 'ok',
        'favorites': () async => 'ok',
        'appUpdate': () async => 'ok',
      },
    );
    final first = slowEngine.syncAll(reason: 'first');
    final second = await slowEngine.syncAll(reason: 'second');
    expect(second.wasDuplicate, isTrue);
    final firstRes = await first;
    expect(firstRes.state, SyncState.idle);

    // SHA-256 verification helper
    final bytes = utf8.encode('hello-release');
    final digest = sha256.convert(bytes).toString();
    final sums = '$digest  UP-Bhulekh-Setup.exe\n';
    expect(LiveSyncEngine.verifySha256FromSums(sums, 'UP-Bhulekh-Setup.exe', bytes), isTrue);
    expect(LiveSyncEngine.verifySha256FromSums(sums, 'UP-Bhulekh-Setup.exe', utf8.encode('tampered')), isFalse);
  });

  test('OfficerDirectoryApi parses S3WaaS HTML tables and district slugs', () {
    expect(
      OfficerDirectoryApi.districtSlug(const District('187', 'महाराजगंज', 'Mahrajganj')),
      'maharajganj',
    );
    expect(
      OfficerDirectoryApi.districtSlug(const District('141', 'गौतम बुद्ध नगर', 'Gautam Buddha Nagar')),
      'gbnagar',
    );
    const html = '''
      <table>
        <tr><th>Name</th><th>Designation</th><th>Office Address</th><th>Contact No</th><th>Email</th></tr>
        <tr><td>Shri Test</td><td>District Magistrate</td><td>Collectorate</td><td>05342-220401 / 9454417501</td><td>dmprt [at] nic [dot] in</td></tr>
      </table>
    ''';
    final officers = OfficerDirectoryApi.parseDirectoryHtml(html);
    expect(officers.length, 1);
    expect(officers.first.name, 'Shri Test');
    expect(officers.first.designation, 'District Magistrate');
    expect(officers.first.phones, contains('05342-220401'));
    expect(officers.first.email, 'dmprt@nic.in');
  });

  test('NcertApi parses change1 JS catalog safely after stripping comments', () {
    const html = '''
      <script>
      function change1(sind) {
        // if ((document.test.tclass.value == 99) && (document.test.tsubject.options[sind].text == "Fake"))
        /* commented out block */
        if ((document.test.tclass.value == 10) && (document.test.tsubject.options[sind].text == "Mathematics")) {
          document.test.tbook.options[0].text = "..Select Book Title..";
          document.test.tbook.options[1].text = "Mathematics";
          document.test.tbook.options[1].value = "textbook.php?jemh1=0-14";
        }
      }
      </script>
    ''';
    final books = NcertApi.parseTextbookCatalog(html);
    expect(books.length, 1);
    expect(books.first.bookCode, 'jemh1');
    expect(books.first.endChapter, 14);
    expect(books.first.chapterPdfUrl(1), 'https://ncert.nic.in/textbook/pdf/jemh101.pdf');
    expect(books.first.prelimsPdfUrl, 'https://ncert.nic.in/textbook/pdf/jemh1ps.pdf');
  });

  test('EcourtsApi normalizes CNR and extracts token, captcha path, and case HTML', () {
    expect(EcourtsApi.normalizeCnr('uppt-01 001234-2024'), 'UPPT010012342024');
    expect(
      EcourtsApi.extractAppToken('<input id="app_token" value="abc123token" />'),
      'abc123token',
    );
    expect(
      EcourtsApi.extractCaptchaPath('<img src="/vendor/securimage/securimage_show.php?sid=9988" />'),
      'securimage_show.php?sid=9988',
    );
    final res = EcourtsApi.parseCaseHtml(
      '<table><tr><td>Case Status</td><td>Pending</td></tr></table>',
    );
    expect(res.notFound, isFalse);
    expect(res.pairs.first.key, 'Case Status');
    expect(res.pairs.first.value, 'Pending');
  });

  test('EdistrictStatusHelper maps Hindi labels and tracks recent SRNs', () {
    expect(EdistrictStatusHelper.mapStatusToHindi('Certificate Issued'), contains('प्रमाण-पत्र जारी'));
    expect(EdistrictStatusHelper.mapStatusToHindi('Forwarded to Tehsildar'), contains('तहसीलदार'));
    expect(EdistrictStatusHelper.mapStatusToHindi('Approved'), contains('स्वीकृत'));
    expect(EdistrictStatusHelper.mapStatusToHindi('Rejected'), contains('अस्वीकृत'));
    final recent = EdistrictStatusHelper.appendRecentSrn(
      ['241730010011111', '241730010022222'],
      '241730010011111',
    );
    expect(recent.first, '241730010011111');
    expect(recent.length, 2);
  });

  test('LandGlossary, PinnedServices, SavedPdfsScreen filter, and WindowsScheduler work', () {
    expect(LandGlossary.search('minjumla').any((t) => t.id == 'minjumla'), isTrue);
    expect(LandGlossary.search('वरासत').any((t) => t.id == 'varasat'), isTrue);

    final pins = PinnedServices.toggleId(['खतौनी'], 'मंडी भाव (दैनिक)');
    expect(pins.length, 2);
    expect(PinnedServices.decodeIds(PinnedServices.encodeIds(pins)), pins);
    expect(PinnedServices.toggleId(pins, 'खतौनी'), ['मंडी भाव (दैनिक)']);

    expect(isSavedDocumentFileName('Draft_धारा_38_1234.pdf'), isTrue);
    expect(isSavedDocumentFileName('Khatauni-00152.pdf'), isTrue);
    expect(isSavedDocumentFileName('RateList_173.pdf'), isTrue);
    expect(isSavedDocumentFileName('Naksha_551.png'), isTrue);
    expect(isSavedDocumentFileName('random_photo.jpg'), isFalse);

    final args = WindowsScheduler.buildCreateArgs(
      exePath: r'C:\App\up_bhulekh_windows.exe',
      intervalMinutes: 30,
    );
    expect(args, contains('UPInfoHubBackgroundSync'));
    expect(args.last, contains('--sync-only'));

    final toastScript = WindowsToast.buildPowerShellScript(
      title: 'UP Info Hub <Test>',
      message: 'बदलाव & अलर्ट',
    );
    expect(toastScript, contains('&lt;Test&gt;'));
    expect(toastScript, contains('&amp;'));
    expect(WindowsToast.encodeUtf16LeBase64('OK'), isNotEmpty);
  });

  test('KhatauniPdf official format helpers match OriginalKhatauniPdf.kt', () {
    expect(KhatauniPdf.krishiVarsh('2026-2027'), '01 जुलाई 2026 से 30 जून 2027');
    expect(KhatauniPdf.krishiVarsh('1433'), '1433');
    expect(KhatauniPdf.formatYearText('1413फ'), '1413फ०');
    expect(KhatauniPdf.formatYearText('1413फ०'), '1413फ०');
    expect(KhatauniPdf.formatRevenue('12.50'), '12.5');
    expect(KhatauniPdf.formatRevenue('25.00'), '25');
    expect(KhatauniPdf.maskLast4('123456789012'), '****9012');
    expect(KhatauniPdf.maskLast4('ABCDE1234F'), '****234F');
    expect(KhatauniPdf.maskLast4(''), '');
  });
}
