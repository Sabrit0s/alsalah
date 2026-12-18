import 'package:alsalah/core/settings/settings_service.dart';
import 'package:alsalah/features/audio/presentation/listen_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    // الإعداد القديم كان بالساعات: كل ساعتين.
    SharedPreferences.setMockInitialValues({'notif_ayah_every_hours': 2});
    await SettingsService.init();
  });

  test('تذكير الآيات: الإعداد القديم بالساعات بيتحوّل لدقايق', () async {
    final s = SettingsService.instance;
    expect(s.ayahReminderMinutes, 120);
    await s.setAyahReminderMinutes(30);
    expect(s.ayahReminderMinutes, 30);
  });

  testWidgets('شاشة الاستماع بتعرض كل الشيوخ', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: ListenScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('الاستماع'), findsOneWidget);
    expect(find.byType(ListTile), findsNWidgets(5));
    expect(find.textContaining('الحصري'), findsWidgets);
  });
}
