import 'dart:io';

import 'package:alsalah/features/quran/data/mushaf_layout.dart';
import 'package:alsalah/features/quran/data/quran_repository.dart';
import 'package:alsalah/features/quran/presentation/page_reader_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:alsalah/core/settings/settings_service.dart';

void main() {
  final data = QuranData.fromSources(
    File('content/quran/quran-uthmani.txt').readAsStringSync(),
    File('content/quran/quran-data.xml').readAsStringSync(),
  );
  final layout = MushafLayout.parse(
    File('content/quran/mushaf_layout.json').readAsStringSync(),
  );

  test('صفحة كل آية (عشان المصحف يقلب مع التلاوة)', () {
    expect(layout.pageOfAya(1, 1), 1);
    expect(layout.pageOfAya(2, 1), 2);
    expect(layout.pageOfAya(2, 6), 3);
    expect(layout.pageOfAya(114, 6), 604);
    for (var s = 1; s <= 114; s++) {
      for (var a = 1; a <= data.sura(s).ayaCount; a++) {
        final p = layout.pageOfAya(s, a);
        expect(p, isNotNull, reason: '$s:$a');
        final words = layout.pages[p! - 1].expand((l) => l).whereType<WordToken>();
        expect(words.any((w) => w.sura == s && w.aya == a), isTrue);
      }
    }
  });

  test('604 صفحة: 15 سطر، وأول صفحتين 8', () {
    expect(layout.pages.length, 604);
    expect(layout.pages[0].length, 8);
    expect(layout.pages[1].length, 8);
    expect(layout.pages.skip(2).every((p) => p.length == 15), isTrue);
  });

  test(
    'كل كلمة في التقسيم ليها كلمة في نص Tanzil، وكل الكلمات موجودة مرة واحدة',
    () {
      final seen = <String, int>{};
      for (final page in layout.pages) {
        for (final line in page) {
          for (final t in line) {
            if (t is WordToken) {
              final key = '${t.sura}:${t.aya}';
              final words = verseWords(data, t.sura, t.aya);
              expect(
                t.position,
                inInclusiveRange(1, words.length),
                reason: key,
              );
              seen[key] = (seen[key] ?? 0) + 1;
            }
          }
        }
      }
      var verses = 0;
      for (final s in data.suras) {
        for (var a = 1; a <= s.ayaCount; a++) {
          verses++;
          expect(
            seen['${s.index}:$a'],
            verseWords(data, s.index, a).length,
            reason: '${s.index}:$a',
          );
        }
      }
      expect(verses, 6236);
    },
  );

  test('أول آية في كل صفحة قريبة من حدود صفحات Tanzil', () {
    // طبعة 1441 بتختلف عن بيانات Tanzil في صفحات قليلة بآية أو اتنين بس.
    var differ = 0;
    for (var p = 1; p <= 604; p++) {
      final first = layout.pages[p - 1]
          .expand((l) => l)
          .whereType<WordToken>()
          .first;
      final start = data.versesOfPage(p).first;
      if (first.sura != start.sura || first.aya != start.aya) differ++;
      expect(
        first.sura - start.sura,
        inInclusiveRange(-1, 1),
        reason: 'صفحة $p',
      );
    }
    // ignore: avoid_print
    print('pages whose first verse differs from Tanzil: $differ');
    expect(differ, lessThan(60));
  });

  test('الكلمات بتحافظ على النص كله', () {
    for (final s in [1, 2, 9, 96, 114]) {
      for (var a = 1; a <= data.sura(s).ayaCount; a++) {
        expect(
          verseWords(data, s, a).join(' '),
          data
              .displayVerse(s, a)
              .replaceAll(' \u06DE', '')
              .replaceAll('\u06DE ', ''),
        );
      }
    }
  });

  for (final size in [const Size(390, 800), const Size(1000, 1300)]) {
    testWidgets(
      'صفحة المصحف بتترسم من غير ما تطلع برا الشاشة (${size.width.toInt()})',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        try {
          await SettingsService.init();
        } catch (_) {}
        await tester.runAsync(MushafLayout.load);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: PageReaderScreen(data: data, initialPage: 50),
            ),
          ),
        );
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(tester.takeException(), isNull);
        expect(find.text('٥٠'), findsOneWidget);
        // أول كلمة في الصفحة موجودة.
        final first = layout.pages[49]
            .expand((l) => l)
            .whereType<WordToken>()
            .first;
        expect(
          find.text(
            verseWords(data, first.sura, first.aya)[first.position - 1],
          ),
          findsWidgets,
        );
      },
    );
  }
}
