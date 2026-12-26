import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/main.dart';
import 'package:up_bhulekh_windows/models/land_record_models.dart';
import 'package:up_bhulekh_windows/utils/app_store.dart';
import 'package:up_bhulekh_windows/utils/csv_export.dart';
import 'package:up_bhulekh_windows/utils/hindi_matcher.dart';

void main() {
  testWidgets('UpBhulekhApp renders home dashboard with global search bar and monitor tile',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const UpBhulekhApp());
    await tester.pump();
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.textContaining('UP भूलेख'), findsWidgets);
    expect(find.textContaining('पॉप-अप में खोजें'), findsOneWidget);
    expect(find.textContaining('मॉनिटर'), findsWidgets);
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
}
