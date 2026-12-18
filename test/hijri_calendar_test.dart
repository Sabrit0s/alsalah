import 'package:alsalah/core/settings/settings_service.dart';
import 'package:alsalah/features/hijri/domain/hijri_date.dart';
import 'package:alsalah/features/hijri/presentation/hijri_calendar_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('التحويل بتقويم أم القرى', () {
    // تواريخ معروفة في تقويم أم القرى.
    final known = <DateTime, HijriDate>{
      DateTime(2025, 3, 1): const HijriDate(1446, 9, 1),
      DateTime(2025, 3, 30): const HijriDate(1446, 10, 1),
      DateTime(2025, 6, 5): const HijriDate(1446, 12, 9),
      DateTime(2025, 6, 6): const HijriDate(1446, 12, 10),
      DateTime(2026, 2, 18): const HijriDate(1447, 9, 1),
    };

    test('من ميلادي لهجري', () {
      known.forEach((g, h) => expect(hijriFromGregorian(g), h, reason: '$g'));
    });

    test('من هجري لميلادي', () {
      known.forEach((g, h) =>
          expect(gregorianFromHijri(h.year, h.month, h.day), g, reason: '$h'));
    });

    test('التظبيط بيحرّك التاريخ والتحويل العكسي بيرجع لنفس اليوم', () {
      final day = DateTime(2025, 3, 1);
      expect(hijriFromGregorian(day, adjust: 1), const HijriDate(1446, 9, 2));
      expect(hijriFromGregorian(day, adjust: -1).month, 8);
      for (var a = -kHijriAdjustRange; a <= kHijriAdjustRange; a++) {
        final g = gregorianFromHijri(1447, 9, 1, adjust: a);
        expect(hijriFromGregorian(g, adjust: a), const HijriDate(1447, 9, 1));
      }
    });

    test('التظبيط مش بيعدّي يومين', () {
      expect(clampHijriAdjust(5), 2);
      expect(clampHijriAdjust(-9), -2);
      final day = DateTime(2025, 3, 1);
      expect(hijriFromGregorian(day, adjust: 7),
          hijriFromGregorian(day, adjust: 2));
    });

    test('طول الشهر = الفرق بين أول يوم فيه وأول يوم في اللي بعده', () {
      for (var m = 1; m <= 12; m++) {
        final (ny, nm) = shiftHijriMonth(1447, m, 1);
        final days = gregorianFromHijri(ny, nm, 1)
            .difference(gregorianFromHijri(1447, m, 1))
            .inDays;
        expect(hijriMonthLength(1447, m), days, reason: 'month $m');
        expect(days, inInclusiveRange(29, 30));
      }
    });

    test('التنقل بين الشهور مش بيخرج برا الجداول', () {
      expect(shiftHijriMonth(1447, 12, 1), (1448, 1));
      expect(shiftHijriMonth(1447, 1, -1), (1446, 12));
      expect(shiftHijriMonth(kHijriMaxYear, 12, 1), (kHijriMaxYear, 12));
      expect(shiftHijriMonth(kHijriMinYear, 1, -1), (kHijriMinYear, 1));
    });
  });

  test('المناسبات', () {
    expect(hijriOccasion(const HijriDate(1447, 9, 1)), 'أول رمضان');
    expect(hijriOccasion(const HijriDate(1447, 10, 1)), 'عيد الفطر');
    expect(hijriOccasion(const HijriDate(1447, 12, 9)), 'يوم عرفة');
    expect(hijriOccasion(const HijriDate(1447, 12, 10)), 'عيد الأضحى');
    expect(hijriOccasion(const HijriDate(1447, 9, 2)), isNull);
    expect(isRamadan(const HijriDate(1447, 9, 15)), isTrue);
  });

  test('التنسيق والأسبوع بيبدأ بالسبت', () {
    expect(formatHijri(const HijriDate(1447, 9, 1)), '١ رمضان ١٤٤٧ هـ');
    expect(formatGregorian(DateTime(2026, 2, 18)), '١٨ فبراير ٢٠٢٦');
    expect(weekdayName(DateTime(2026, 2, 18)), 'الأربعاء');
    expect(leadingBlanksFromSaturday(DateTime(2026, 2, 14)), 0); // سبت
    expect(leadingBlanksFromSaturday(DateTime(2026, 2, 18)), 4); // أربعاء
    expect(leadingBlanksFromSaturday(DateTime(2026, 2, 20)), 6); // جمعة
  });

  testWidgets('شاشة التقويم بتعرض الشهر والمناسبات', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    // شاشة طويلة عشان كل المحتوى يتبني من غير سكرول.
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: HijriCalendarScreen(today: DateTime(2026, 2, 18)),
      ),
    ));

    expect(find.text('رمضان ١٤٤٧ هـ'), findsOneWidget);
    expect(find.text('١ رمضان ١٤٤٧ هـ'), findsOneWidget);
    expect(find.text('شهر رمضان'), findsOneWidget);

    await tester.tap(find.byTooltip('الشهر اللي بعده'));
    await tester.pumpAndSettle();
    expect(find.text('شوال ١٤٤٧ هـ'), findsOneWidget);
    expect(find.text('عيد الفطر'), findsOneWidget);

    await tester.tap(find.byTooltip('الشهر الحالي'));
    await tester.pumpAndSettle();
    expect(find.text('رمضان ١٤٤٧ هـ'), findsOneWidget);

    // التظبيط من الإعدادات بيحرّك النهارده يوم.
    await SettingsService.instance.setHijriAdjust(1);
    await tester.pumpAndSettle();
    expect(find.text('٢ رمضان ١٤٤٧ هـ'), findsOneWidget);
  });
}
