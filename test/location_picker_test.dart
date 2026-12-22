import 'package:alsalah/core/settings/settings_service.dart';
import 'package:alsalah/features/onboarding/presentation/location_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// اختيار الموقع من غير GPS: المحافظة وبعدين المدينة أو المركز.
void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({
      'location_lat': 30.0444,
      'location_lng': 31.2357,
      'location_city': 'القاهرة',
    });
    await SettingsService.init();
  });

  testWidgets('المحافظة بتحفظ العاصمة وتسيب الاختيار مفتوح، والمدينة بتقفله', (tester) async {
    final s = SettingsService.instance;
    var saved = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: LocationPicker(onSaved: () => saved++),
        ),
      ),
    ));
    // ملف الأماكن بيتحمّل من الـ assets.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('gov-القاهرة')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الشرقية').last);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
    expect(s.cityName, 'الزقازيق');
    expect(saved, 0);

    await tester.tap(find.byKey(const ValueKey('city-الشرقية-الزقازيق')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بلبيس').last);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
    expect(s.cityName, 'بلبيس');
    expect(s.latitude, closeTo(30.42, 0.1));
    expect(saved, 1);
  });
}
