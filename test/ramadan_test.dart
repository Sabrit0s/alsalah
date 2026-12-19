import 'package:alsalah/features/prayer_times/domain/prayer_times_service.dart';
import 'package:alsalah/features/ramadan/domain/ramadan_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('جوه رمضان 1447: أوله 18 فبراير 2026', () {
    final (year, first, length) = upcomingRamadan(DateTime(2026, 3, 1));
    expect(year, 1447);
    expect(first, DateTime(2026, 2, 18));
    expect(length, anyOf(29, 30));
    expect(daysUntilRamadan(DateTime(2026, 3, 1), first), lessThan(0));
  });

  test('بعد رمضان بيجيب اللي جاي', () {
    final (year, first, _) = upcomingRamadan(DateTime(2026, 4, 1));
    expect(year, 1448);
    expect(first.year, 2027);
    expect(daysUntilRamadan(DateTime(2026, 12, 19), first), greaterThan(30));
  });

  test('تظبيط الهجري بيحرّك أول رمضان', () {
    final (_, a, _) = upcomingRamadan(DateTime(2026, 12, 19));
    final (_, b, _) = upcomingRamadan(DateTime(2026, 12, 19), adjust: 1);
    expect(a.difference(b).inDays, 1);
  });

  test('الإمساكية: الإمساك قبل الفجر بـ 10 دقايق، والمغرب بعد الفجر', () {
    final (_, first, length) = upcomingRamadan(DateTime(2026, 12, 19));
    final days = imsakiya(PrayerTimesService(30.0444, 31.2357), first, length);
    expect(days.length, length);
    expect(days.first.day, 1);
    expect(days.first.date, first);
    for (final d in days) {
      expect(d.fajr.difference(d.imsak).inMinutes, kImsakMinutesBeforeFajr);
      expect(d.maghrib.isAfter(d.fajr), isTrue);
    }
  });
}
