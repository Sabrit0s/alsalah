// تجربة التطبيق على موبايل حقيقي أو محاكي (مش اختبار وحدات).
// التشغيل: flutter test integration_test
// بتفتح كل شاشة من الرئيسية وترجع، وبتتأكد إن الإشعارات بتتجدول على الجهاز.
import 'package:alsalah/core/notifications/notification_service.dart';
import 'package:alsalah/main.dart' as app;
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> wait(WidgetTester tester, [int seconds = 2]) async {
  // الرئيسية فيها ساعة بتتحدث كل ثانية، فمش بنستنى pumpAndSettle.
  for (var i = 0; i < seconds * 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// اللي على الشاشة، عشان لو التجربة وقعت نعرف كانت فين.
String onScreen(WidgetTester tester) {
  final screens = tester.allWidgets
      .map((w) => w.runtimeType.toString())
      .where((n) => n.endsWith('Screen'))
      .toSet();
  final texts = tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
      .take(20)
      .join(' | ');
  return 'الشاشات: $screens. النصوص: $texts';
}

// المربعات تحت الكروت، والـ ListView مش بيبني اللي برا الشاشة، فبننزل لحد ما يبان.
Future<void> show(WidgetTester tester, String label) async {
  // بنستنى الرئيسية تظهر (لحد 20 ثانية)، ولو ما ظهرتش بنكتب اللي على الشاشة.
  for (var i = 0; i < 20 && find.byType(Scrollable).evaluate().isEmpty; i++) {
    await wait(tester, 1);
  }
  if (find.byType(Scrollable).evaluate().isEmpty) {
    fail('الرئيسية ما ظهرتش. ${onScreen(tester)}');
  }
  // بننزل لحد ما النص يتبني (find.text(...).first بيوقع لو مفيش نتايج،
  // فمش بنستخدم scrollUntilVisible).
  final list = find.byType(Scrollable).first;
  for (var i = 0; i < 30 && find.text(label).evaluate().isEmpty; i++) {
    await tester.drag(list, const Offset(0, -200));
    await wait(tester, 1);
  }
  if (find.text(label).evaluate().isEmpty) {
    fail('"$label" مش على الرئيسية. ${onScreen(tester)}');
  }
  await tester.ensureVisible(find.text(label).first);
  await wait(tester, 1);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('كل شاشات الرئيسية بتفتح والإشعارات بتتجدول', (tester) async {
    // مستخدم خلّص الترحيب وموقعه القاهرة.
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'user_name': 'أحمد',
      'location_lat': 30.0444,
      'location_lng': 31.2357,
      'location_city': 'القاهرة',
      'notif_dhikr_every_minutes': 60,
    });

    await app.main();
    await wait(tester, 6);
    await show(tester, 'المصحف');
    expect(find.text('المصحف'), findsWidgets);

    // القبلة بتطلب إذن الكاميرا من النظام، فبنجربها في اختبارات الوحدات بس.
    for (final label in ['المصحف', 'الاستماع', 'الأذكار', 'المواقيت', 'الإعدادات']) {
      await show(tester, label);
      await tester.tap(find.text(label).first);
      await wait(tester, 3);
      expect(tester.takeException(), isNull, reason: label);
      // زرار الرجوع بتاع الموبايل (pageBack بيدوّر على زرار flutter/material بس).
      await tester.binding.handlePopRoute();
      await wait(tester);
      expect(find.byType(Scrollable), findsWidgets, reason: 'رجوع من $label');
    }

    await NotificationService.instance.rescheduleAll();
    final pending = await FlutterLocalNotificationsPlugin()
        .pendingNotificationRequests();
    expect(pending, isNotEmpty);
    // الأذان + أذكار الصباح والمساء + تذكير الذكر.
    expect(pending.any((n) => n.payload == kPayloadMorning), isTrue);
    expect(pending.any((n) => (n.payload ?? '').startsWith(kPayloadTasbihPrefix)),
        isTrue);
  });
}
