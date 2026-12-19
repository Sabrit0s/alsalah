import 'package:alsalah/features/tracker/domain/prayer_log.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final mon = DateTime(2026, 12, 14);
  DateTime day(int n) => DateTime(mon.year, mon.month, mon.day + n);

  test('العلامات بتتحفظ وترجع', () {
    final log = PrayerLog()
      ..setMark(mon, 0, PrayerMark.mosque)
      ..setMark(mon, 4, PrayerMark.missed);
    final back = PrayerLog.decode(log.encode());
    expect(back.marks(mon), [
      PrayerMark.mosque,
      PrayerMark.none,
      PrayerMark.none,
      PrayerMark.none,
      PrayerMark.missed,
    ]);
    back.setMark(mon, 0, PrayerMark.none);
    back.setMark(mon, 4, PrayerMark.none);
    expect(back.encode(), '{}');
    expect(PrayerLog.decode('مش json').marks(mon).every((m) => m == PrayerMark.none), isTrue);
  });

  test('الإحصائيات والسلسلة والفوايت', () {
    final log = PrayerLog();
    for (var d = 0; d < 3; d++) {
      for (var i = 0; i < 5; i++) {
        log.setMark(day(d), i, i == 0 ? PrayerMark.mosque : PrayerMark.prayed);
      }
    }
    log.setMark(day(3), 1, PrayerMark.missed);
    log.setMark(day(3), 2, PrayerMark.missed);
    final s = log.stats(mon, day(6));
    expect(s.total, 35);
    expect(s.done, 15);
    expect(s.mosque, 3);
    expect(s.missed, 2);
    expect(log.streak(day(2)), 3);
    expect(log.streak(day(3)), 3); // النهارده لسه ما خلصش
    expect(log.streak(day(4)), 0); // امبارح فيه فوايت
    expect(log.outstanding(), [(day(3), 1), (day(3), 2)]);
    log.setMark(day(3), 1, PrayerMark.madeUp);
    expect(log.outstanding(), [(day(3), 2)]);
    expect(log.stats(day(3), day(3)).done, 1);
  });

  test('السجل بيتمسح بعد سنة وشوية', () {
    final log = PrayerLog()
      ..setMark(DateTime(2024, 1, 1), 0, PrayerMark.prayed)
      ..setMark(mon, 0, PrayerMark.prayed)
      ..prune(mon);
    expect(log.mark(DateTime(2024, 1, 1), 0), PrayerMark.none);
    expect(log.mark(mon, 0), PrayerMark.prayed);
  });
}
