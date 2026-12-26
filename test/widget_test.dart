import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:up_bhulekh_windows/main.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';
import 'package:up_bhulekh_windows/utils/hindi_matcher.dart';

void main() {
  testWidgets('UpBhulekhApp renders home dashboard with global search bar', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const UpBhulekhApp());
    await tester.pump();
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.textContaining('UP भूलेख'), findsWidgets);
    expect(find.textContaining('पॉप-अप में खोजें'), findsOneWidget);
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
}
