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
    expect(find.textContaining('الحصري'), findsWidgets);

    // البحث بالاسم، حتى من غير همزة.
    await tester.enterText(find.byType(TextField), 'الدوسري');
    await tester.pumpAndSettle();
    expect(find.text('ياسر الدوسري'), findsOneWidget);
    // كارت قوايم التشغيل فوق، والباقي شيوخ (أيقونة المايك).
    expect(find.byIcon(Icons.mic_none), findsOneWidget);
    expect(find.text('قوايم التشغيل'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'المعيقلي');
    await tester.pumpAndSettle();
    expect(find.text('ماهر المعيقلي'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'مجود');
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.mic_none), findsNWidgets(3));

    await tester.enterText(find.byType(TextField), 'xyz');
    await tester.pumpAndSettle();
    expect(find.text('مفيش شيخ بالاسم ده'), findsOneWidget);
  });
}
