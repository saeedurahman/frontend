import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/brand/app_brand.dart';

void main() {
  tearDown(AppBrand.reset);

  test('AppBrand.pakKhata exposes Pak Khata name and single placeholder id', () {
    expect(AppBrand.pakKhata.key, 'pakkhata');
    expect(AppBrand.pakKhata.appName, 'Pak Khata');
    expect(AppBrand.pakKhata.packageName, 'com.amanahtech.pakkhata');
    expect(AppBrand.pakKhata.receiptPoweredBy, 'Powered by Pak Khata');
  });

  test('AppBrand.fromKey resolves pakkhata and falls back to pakpos', () {
    expect(AppBrand.fromKey('pakkhata'), AppBrand.pakKhata);
    expect(AppBrand.fromKey('PAKKHATA'), AppBrand.pakKhata);
    expect(AppBrand.fromKey(null), AppBrand.pakPos);
  });

  testWidgets('Default brand switch updates AppBrand.current', (tester) async {
    AppBrand.use(AppBrand.pakKhata);
    await tester.pumpWidget(
      MaterialApp(home: Text(AppBrand.current.appName)),
    );
    expect(find.text('Pak Khata'), findsOneWidget);
  });
}
