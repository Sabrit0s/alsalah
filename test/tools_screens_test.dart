import 'package:alsalah/core/settings/settings_service.dart';
import 'package:alsalah/features/fasting/presentation/fasting_screen.dart';
import 'package:alsalah/features/tracker/presentation/prayer_tracker_screen.dart';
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

  Future<void> show(WidgetTester tester, Widget screen, double width) async {
    tester.view.physicalSize = Size(width * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Directionality(textDirection: TextDirection.rtl, child: screen),
    ));
    await tester.pump();
  }

  for (final width in [320.0, 900.0]) {
    testWidgets('متابعة الصلوات على عرض $width', (tester) async {
      await show(tester, const PrayerTrackerScreen(), width);
      expect(find.text('النهارده'), findsWidgets);
      expect(find.text('الفجر'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('صيام التطوع على عرض $width', (tester) async {
      await show(tester, const FastingScreen(), width);
      expect(find.text('الاتنين والخميس'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
