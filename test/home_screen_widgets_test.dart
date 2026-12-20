import 'dart:io';

import 'package:alsalah/core/i18n/tr.dart';
import 'package:alsalah/features/adhkar/domain/short_dhikr.dart';
import 'package:alsalah/features/adhkar/presentation/notification_target.dart';
import 'package:alsalah/features/adhkar/presentation/adhkar_home_screen.dart';
import 'package:alsalah/features/home/data/app_links.dart';
import 'package:alsalah/features/home/data/app_shortcuts.dart';
import 'package:alsalah/features/home/data/widget_feed.dart';
import 'package:alsalah/features/qibla/presentation/qibla_screen.dart';
import 'package:alsalah/features/quran/data/quran_repository.dart';
import 'package:alsalah/features/quran/data/selected_ayat_repository.dart';
import 'package:alsalah/features/quran/presentation/quran_index_screen.dart';
import 'package:alsalah/features/quran/domain/ayah_selection.dart';
import 'package:alsalah/features/reminders/domain/ayah_reminder_plan.dart';
import 'package:flutter_test/flutter_test.dart';

/// ويدجت "آية وذكر" والاختصارات وروابطهم.
void main() {
  final data = QuranData.fromSources(
    File('content/quran/quran-uthmani.txt').readAsStringSync(),
    File('content/quran/quran-data.xml').readAsStringSync(),
  );
  final ayat = parseSelectedAyat(
    File('content/quran/selected_ayat.json').readAsStringSync(),
  );
  final now = DateTime(2026, 12, 20, 13, 5);

  int at(List<String> r) => int.parse(r[0]);

  test('آية اليوم في أول كل يوم، والنص من المصحف زي ما هو', () {
    final rows = WidgetFeed.ayahRows(
      now: now, days: 3, data: data, ayat: ayat, everyMinutes: 0,
    );
    expect(rows.length, 3);
    for (var d = 0; d < 3; d++) {
      expect(at(rows[d]), DateTime(2026, 12, 20 + d).millisecondsSinceEpoch);
      expect(rows[d][1], startsWith(tr('آية اليوم')));
      final ref = ayat[dailyIndex(DateTime(2026, 12, 20 + d), ayat.length)];
      expect(rows[d][2], passagePlainText(data, ref));
      expect(rows[d][3], '${ref.sura}/${ref.from}');
    }
  });

  test('مع تذكير الآية: نفس آيات الإشعارات، ومرتبة بالوقت، ومن أول اليوم', () {
    final rows = WidgetFeed.ayahRows(
      now: now, days: 1, data: data, ayat: ayat, everyMinutes: 60,
    );
    // آية اليوم + من 6 الصبح لـ 11 بالليل كل ساعة = 18.
    expect(rows.length, 1 + 18);
    final times = rows.map(at).toList();
    expect(times, [...times]..sort());
    final six = DateTime(2026, 12, 20, 6);
    final r6 = rows.firstWhere((r) => at(r) == six.millisecondsSinceEpoch);
    final ref = ayat[reminderIndex(AyahReminderPlan.slotOf(six), ayat.length)];
    expect(r6[2], passagePlainText(data, ref));
  });

  test('الذكر بيلف على الأذكار المختارة، ولو التذكير مقفول كل ساعة', () {
    final rows = WidgetFeed.dhikrRows(
      now: now, days: 1, everyMinutes: 0, phrases: const [0, 2],
    );
    expect(rows, isNotEmpty);
    expect(at(rows.first), DateTime(2026, 12, 20, 6, 15).millisecondsSinceEpoch);
    expect(at(rows[1]) - at(rows[0]), const Duration(hours: 1).inMilliseconds);
    for (final r in rows) {
      final i = int.parse(r[2]);
      expect([0, 2], contains(i));
      expect(r[1], kShortDhikr[i]);
    }
  });

  test('الترميز بيرجع زي ما هو، والفواصل جوه النص بتتشال', () {
    final rows = [
      ['1', 'أ\u001Fب', 'ج'],
      ['2', 'د', 'هـ\u001Eو'],
    ];
    final back = WidgetFeed.decode(WidgetFeed.encode(rows));
    expect(back, [
      ['1', 'أ ب', 'ج'],
      ['2', 'د', 'هـ و'],
    ]);
    expect(WidgetFeed.decode(''), isEmpty);
  });

  test('روابط الويدجت: المعروف بس بيتفتح', () {
    expect(payloadForLink(Uri.parse('alsalah://open/quran')), 'open:quran');
    expect(payloadForLink(Uri.parse('alsalah://aya/2/286')), 'aya:2:286');
    expect(payloadForLink(Uri.parse('alsalah://tasbih/3')), 'tasbih:3');
    expect(payloadForLink(Uri.parse('alsalah://open/settings-reset')), isNull);
    expect(payloadForLink(Uri.parse('alsalah://aya/200/1')), isNull);
    expect(payloadForLink(Uri.parse('https://open/quran')), isNull);
    expect(payloadForLink(Uri.parse('alsalah://player')), isNull);
  });

  test('كل رابط بيفتح الشاشة الصح', () {
    expect(pageForNotification('open:quran'), isA<QuranIndexScreen>());
    expect(pageForNotification('open:adhkar'), isA<AdhkarHomeScreen>());
    expect(pageForNotification('open:qibla'), isA<QiblaScreen>());
    expect(pageForNotification('open:nothing'), isNull);
    final aya = pageForNotification('aya:2:286');
    expect(aya, isA<AyahLinkScreen>());
    expect((aya! as AyahLinkScreen).sura, 2);
    expect((aya as AyahLinkScreen).aya, 286);
  });

  test('اختصارات الأيقونة: 4 بأسماء التطبيق، وكلها ليها شاشة', () {
    final items = AppShortcuts.items();
    expect(items.map((e) => e.$2), ['المصحف', 'التلاوة', 'الأذكار', 'القبلة']);
    for (final (type, _, icon) in items) {
      if (type != AppShortcuts.player) {
        expect(pageForNotification(type), isNotNull, reason: type);
      }
      expect(File('android/app/src/main/res/drawable/$icon.xml').existsSync(), isTrue,
          reason: icon);
    }
    AppLang.english.value = true;
    addTearDown(() => AppLang.english.value = false);
    expect(AppShortcuts.items().first.$2, 'Quran');
  });
}
