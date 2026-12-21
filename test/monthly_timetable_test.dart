import 'package:alsalah/features/prayer_times/domain/prayer_times_service.dart';
import 'package:alsalah/features/prayer_times/presentation/monthly_timetable_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('جدول الشهر: كل الأيام والست أوقات بالترتيب', () {
    final service = PrayerTimesService(30.0444, 31.2357);
    final feb = monthTimetable(service, 2028, 2);
    expect(feb.length, 29); // 2028 سنة كبيسة
    final dec = monthTimetable(service, 2026, 12);
    expect(dec.length, 31);
    for (final d in dec) {
      expect(d.times.length, 6);
      for (var i = 1; i < 6; i++) {
        expect(d.times[i].isAfter(d.times[i - 1]), isTrue);
      }
    }
  });
}
