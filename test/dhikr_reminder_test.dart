import 'package:alsalah/core/settings/settings_service.dart';
import 'package:alsalah/features/adhkar/data/adhkar_repository.dart';
import 'package:alsalah/features/adhkar/domain/short_dhikr.dart';
import 'package:alsalah/features/adhkar/presentation/adhkar_reader_screen.dart';
import 'package:alsalah/features/adhkar/presentation/notification_target.dart';
import 'package:alsalah/features/adhkar/presentation/tasbih_screen.dart';
import 'package:alsalah/features/reminders/domain/ayah_reminder_plan.dart';
import 'package:alsalah/features/reminders/domain/dhikr_reminder_plan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('مواعيد تذكير الذكر', () {
    test('كل نص ساعة: من 6:15 لـ 10:45 بالليل، 34 مرة', () {
      final m = DhikrReminderPlan.minutesOfDay(30);
      expect(m.first, 6 * 60 + 15);
      expect(m.last, 22 * 60 + 45);
      expect(m.length, DhikrReminderPlan.maxPerDay);
      expect(m.length, 34);
    });

    test('كل ساعة: 17 مرة، ومقفول: ولا مرة', () {
      expect(DhikrReminderPlan.minutesOfDay(60).length, 17);
      expect(DhikrReminderPlan.minutesOfDay(0), isEmpty);
    });

    test('ما بييجيش مع تذكير الآية في نفس الدقيقة', () {
      for (final every in DhikrReminderPlan.options.skip(1)) {
        final ayah = AyahReminderPlan.minutesOfDay(30).toSet();
        expect(
          DhikrReminderPlan.minutesOfDay(every).where(ayah.contains),
          isEmpty,
        );
      }
    });

    test('رقم الموعد جوه اليوم مختلف لكل موعد', () {
      final day = DateTime(2026, 12, 19);
      final times = DhikrReminderPlan.times(day, 1, 30);
      final idx = times.map(DhikrReminderPlan.indexInDay).toSet();
      expect(idx.length, times.length);
      expect(idx.every((i) => i >= 0 && i < DhikrReminderPlan.maxPerDay), isTrue);
    });

    test('المواعيد اللي فاتت ما بتتجدولش', () {
      final noon = DateTime(2026, 12, 19, 12, 0);
      final t = DhikrReminderPlan.times(noon, 1, 60);
      expect(t.first, DateTime(2026, 12, 19, 12, 15));
    });

    test('بيلف على الأذكار المختارة بس، بالدور', () {
      const picked = [0, 2, 5];
      final times = DhikrReminderPlan.times(DateTime(2026, 12, 19), 1, 30);
      final got = [for (final t in times) DhikrReminderPlan.phraseFor(t, picked)];
      expect(got.toSet(), picked.toSet());
      for (var i = 1; i < got.length; i++) {
        final prev = picked.indexOf(got[i - 1]);
        expect(got[i], picked[(prev + 1) % picked.length]);
      }
    });
  });

  group('الإعدادات', () {
    setUpAll(() async {
      // نسخة قديمة كان فيها مفتاح واحد للصباح والمساء، ومقفول.
      SharedPreferences.setMockInitialValues({
        'notif_adhkar': false,
        'notif_dhikr_phrases': <String>['x', '99'],
      });
      await SettingsService.init();
    });

    test('الإعداد القديم بيتنقل للصباح والمساء، وكل واحد يتغير لوحده', () async {
      final s = SettingsService.instance;
      expect(s.morningAdhkar, isFalse);
      expect(s.eveningAdhkar, isFalse);
      await s.setMorningAdhkar(true);
      expect(s.morningAdhkar, isTrue);
      expect(s.eveningAdhkar, isFalse);
    });

    test('تذكير الذكر مقفول من الأول، والأذكار كلها لو المحفوظ بايظ', () async {
      final s = SettingsService.instance;
      expect(s.dhikrReminderMinutes, 0);
      expect(s.dhikrPhrases.length, kShortDhikr.length);
      await s.setDhikrPhrases([4, 1]);
      expect(s.dhikrPhrases, [1, 4]);
      await s.setDhikrReminderMinutes(60);
      expect(s.dhikrReminderMinutes, 60);
    });
  });

  group('الضغط على الإشعار', () {
    test('أذكار الصباح والمساء', () {
      final m = pageForNotification('adhkar:morning');
      expect(m, isA<AdhkarReaderScreen>());
      expect((m! as AdhkarReaderScreen).section, AdhkarSection.morning);
      final e = pageForNotification('adhkar:evening');
      expect((e! as AdhkarReaderScreen).section, AdhkarSection.evening);
    });

    test('الذكر بيفتح السبحة على نفس الذكر', () {
      final t = pageForNotification('tasbih:3');
      expect((t! as TasbihScreen).initialPhrase, 3);
      expect((pageForNotification('tasbih:99')! as TasbihScreen).initialPhrase,
          isNull);
      expect(pageForNotification('حاجة تانية'), isNull);
      expect(pageForNotification(null), isNull);
    });

    test('السبحة والتذكير نفس الأذكار', () {
      expect(TasbihScreen.phrases, kShortDhikr);
    });
  });
}
