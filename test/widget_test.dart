import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/api/mandi_api.dart';
import 'package:up_bhulekh_windows/main.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/utils/app_store.dart';
import 'package:up_bhulekh_windows/utils/csv_export.dart';
import 'package:up_bhulekh_windows/utils/district_land_units.dart';
import 'package:up_bhulekh_windows/utils/hindi_matcher.dart';
import 'package:up_bhulekh_windows/utils/records_vault.dart';
import 'package:up_bhulekh_windows/utils/up_guides_data.dart';

void main() {
  testWidgets('UpBhulekhApp renders UP Info Hub dashboard with category tabs and badges',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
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
}
