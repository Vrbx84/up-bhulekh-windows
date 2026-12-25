import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:up_bhulekh_windows/main.dart';
import 'package:up_bhulekh_windows/api/bhulekh_api.dart';

void main() {
  testWidgets('UpBhulekhApp renders home dashboard', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const UpBhulekhApp());
    await tester.pump();
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.textContaining('UP भूलेख'), findsWidgets);
  });

  test('District list contains all 75 UP districts including Pratapgarh', () {
    expect(BhulekhApi.districts.length, 75);
    expect(
      BhulekhApi.districts.any((d) => d.code == '173' && d.english == 'Pratapgarh'),
      isTrue,
    );
  });
}
