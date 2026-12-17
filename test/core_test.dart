import 'package:adhan/adhan.dart';
import 'package:alsalah/core/settings/settings_service.dart';
import 'package:alsalah/core/text/personalize.dart';
import 'package:alsalah/core/utils/time_format.dart';
import 'package:alsalah/features/prayer_times/domain/prayer_times_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Personalize', () {
    test('بدون اسم: مفيش مناداة', () {
      const p = Personalize();
      expect(p.vocative, '');
      expect(p.trailingName, '');
    });

    test('بالاسم', () {
      const p = Personalize(name: 'أحمد', gender: Gender.male);
      expect(p.vocative, 'يا أحمد، ');
      expect(p.trailingName, ' يا أحمد');
    });

    test('الصيغة حسب النوع', () {
      const m = Personalize(gender: Gender.male);
      const f = Personalize(gender: Gender.female);
      const n = Personalize();
      expect(m.pick(male: 'اقرأ', female: 'اقرئي'), 'اقرأ');
      expect(f.pick(male: 'اقرأ', female: 'اقرئي'), 'اقرئي');
      expect(n.pick(male: 'اقرأ', female: 'اقرئي', neutral: 'اقرأ/ي'), 'اقرأ/ي');
    });
  });

  group('formatTime', () {
    test('12 ساعة مع ص/م', () {
      expect(formatTime(DateTime(2026, 1, 1, 0, 5)), '12:05 ص');
      expect(formatTime(DateTime(2026, 1, 1, 13, 30)), '1:30 م');
    });
  });

  group('PrayerTimesService', () {
    final cairo = PrayerTimesService(30.0444, 31.2357);

    test('المواقيت بالترتيب', () {
      final slots = cairo.slotsFor(DateTime(2026, 12, 17));
      expect(slots.length, 6);
      for (var i = 1; i < slots.length; i++) {
        expect(slots[i].time.isAfter(slots[i - 1].time), isTrue);
      }
    });

    test('الصلاة القادمة بعد العشاء هي فجر اليوم التالي', () {
      final lateNight = DateTime(2026, 12, 17, 23, 30);
      expect(cairo.nextPrayer(lateNight).prayer, Prayer.fajr);
    });
  });
}
