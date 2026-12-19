import 'package:alsalah/core/settings/settings_service.dart';
import 'package:alsalah/features/zakat/presentation/zakat_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    try {
      await SettingsService.init();
    } catch (_) {}
  });

  testWidgets('حاسبة الزكاة بتحسب وبتحفظ', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
      home: Directionality(textDirection: TextDirection.rtl, child: ZakatScreen()),
    ));
    expect(find.text('اكتب سعر الدهب الأول'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'سعر جرام الدهب عيار 24'), '4000');
    await tester.enterText(find.widgetWithText(TextField, 'فلوس كاش وفي البنك'), '400000');
    await tester.pump();
    expect(find.text('الزكاة: 10,000 جنيه'), findsOneWidget);
    expect(SettingsService.instance.zakatJson, contains('400000'));
    expect(tester.takeException(), isNull);
  });
}
