import 'dart:io';

import 'package:alsalah/core/settings/settings_service.dart';
import 'package:alsalah/features/khatma/domain/khatma_plan.dart';
import 'package:alsalah/features/khatma/presentation/khatma_screen.dart';
import 'package:alsalah/features/quran/data/quran_repository.dart';
import 'package:alsalah/features/quran/domain/quran_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final data = QuranData.fromSources(
    File('content/quran/quran-uthmani.txt').readAsStringSync(),
    File('content/quran/quran-data.xml').readAsStringSync(),
  );

  group('صفحات المصحف', () {
    test('604 صفحة وأولها وآخرها مظبوطين', () {
      expect(data.pageCount, 604);
      expect(data.pageOf(const QuranPosition(1, 1)), 1);
      expect(data.pageOf(const QuranPosition(1, 7)), 1);
      expect(data.pageOf(const QuranPosition(2, 1)), 2);
      expect(data.pageOf(const QuranPosition(2, 6)), 3);
      expect(data.pageOf(const QuranPosition(114, 6)), 604);
      expect(data.versesOfPage(1).length, 7);
      expect(data.versesOfPage(604).last, const QuranPosition(114, 6));
    });

    test('كل الآيات في الصفحات مرة واحدة بالترتيب', () {
      var count = 0;
      QuranPosition? prev;
      for (var p = 1; p <= data.pageCount; p++) {
        final v = data.versesOfPage(p);
        expect(v, isNotEmpty, reason: 'صفحة $p');
        for (final q in v) {
          expect(data.pageOf(q), p);
          if (prev != null) {
            final next = prev.aya < data.sura(prev.sura).ayaCount
                ? QuranPosition(prev.sura, prev.aya + 1)
                : QuranPosition(prev.sura + 1, 1);
            expect(q, next);
          }
          prev = q;
          count++;
        }
      }
      expect(count, 6236);
    });
  });

  group('خطة الختمة', () {
    final start = DateTime(2026, 12, 19);

    test('30 يوم: 21 صفحة في اليوم وآخر يوم بيقف عند 604', () {
      final p = KhatmaPlan(start: start, days: 30);
      expect(p.pagesPerDay, 21);
      expect(p.plannedFor(0), (1, 21));
      expect(p.plannedFor(29).$2, 604);
      expect(p.endDate, DateTime(2027, 1, 17));
    });

    test('ورد النهارده بيشمل التأخير', () {
      var p = KhatmaPlan(start: start, days: 30);
      expect(p.todayWird(start), (1, 21));
      // يومين من غير قراية.
      final day3 = start.add(const Duration(days: 2));
      expect(p.todayWird(day3), (1, 63));
      expect(p.behindBy(day3), 63);
      p = p.withLastPage(70);
      expect(p.todayWird(day3), isNull);
      expect(p.behindBy(day3), -7);
    });

    test('بعد آخر يوم الورد هو الباقي كله', () {
      final p = KhatmaPlan(start: start, days: 7, lastPage: 500);
      expect(p.todayWird(start.add(const Duration(days: 40))), (501, 604));
      expect(p.withLastPage(604).finished, isTrue);
      expect(p.withLastPage(604).todayWird(start), isNull);
    });
  });

  group('حفظ الختمة', () {
    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      await SettingsService.init();
    });

    test('البداية والتقدم وعدد الختمات', () async {
      final s = SettingsService.instance;
      expect(s.khatma, isNull);
      await s.startKhatma(30, today: DateTime(2026, 12, 19, 15));
      expect(s.khatma!.start, DateTime(2026, 12, 19));
      await s.setKhatmaProgress(100);
      expect(s.khatma!.lastPage, 100);
      final before = s.khatmaCompleted;
      await s.setKhatmaProgress(604);
      expect(s.khatmaCompleted, before + 1);
      await s.setKhatmaProgress(604);
      expect(s.khatmaCompleted, before + 1, reason: 'ما يتحسبش مرتين');
      await s.stopKhatma();
      expect(s.khatma, isNull);
    });

    testWidgets('شاشة الختمة بتعرض ورد النهارده', (tester) async {
      final day = DateTime(2026, 12, 19);
      await SettingsService.instance.startKhatma(30, today: day);
      await tester.pumpWidget(MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: KhatmaScreen(today: day),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('من صفحة ١ لـ ٢١'), findsOneWidget);
      expect(find.text('ماشي على الخطة بالظبط'), findsNothing);
      expect(find.textContaining('متأخر ٢١ صفحة'), findsOneWidget);
    });
  });
}
