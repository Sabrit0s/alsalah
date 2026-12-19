import '../../hijri/domain/hijri_date.dart';
import '../../prayer_times/domain/prayer_times_service.dart';

/// الإمساك قبل الفجر بالدقايق دي (احتياط معمول بيه في إمساكيات مصر).
const int kImsakMinutesBeforeFajr = 10;

/// تذكير السحور قبل الفجر، وتذكير الفطار قبل المغرب، بالدقايق.
const int kSuhoorReminderMinutes = 45;
const int kIftarReminderMinutes = 10;

/// يوم في الإمساكية.
class RamadanDay {
  const RamadanDay({
    required this.day,
    required this.date,
    required this.imsak,
    required this.fajr,
    required this.maghrib,
  });

  /// رقم اليوم في رمضان (1..30).
  final int day;
  final DateTime date;
  final DateTime imsak;
  final DateTime fajr;
  final DateTime maghrib;
}

/// رمضان الحالي أو الجاي: سنته الهجرية وأول يوم فيه بالميلادي.
(int hijriYear, DateTime firstDay, int length) upcomingRamadan(
  DateTime now, {
  int adjust = 0,
}) {
  final h = hijriFromGregorian(now, adjust: adjust);
  final year = h.month <= 9 ? h.year : h.year + 1;
  return (
    year,
    gregorianFromHijri(year, 9, 1, adjust: adjust),
    hijriMonthLength(year, 9),
  );
}

/// إمساكية رمضان كاملة لموقع معيّن.
List<RamadanDay> imsakiya(
  PrayerTimesService service,
  DateTime firstDay,
  int length,
) =>
    [
      for (var i = 0; i < length; i++)
        () {
          final date = DateTime(firstDay.year, firstDay.month, firstDay.day + i);
          final t = service.timesFor(date);
          return RamadanDay(
            day: i + 1,
            date: date,
            imsak: t.fajr.subtract(const Duration(minutes: kImsakMinutesBeforeFajr)),
            fajr: t.fajr,
            maghrib: t.maghrib,
          );
        }(),
    ];

/// باقي كام يوم على أول رمضان (0 = النهارده أول يوم، سالب = جوه رمضان).
int daysUntilRamadan(DateTime now, DateTime firstDay) =>
    DateTime.utc(firstDay.year, firstDay.month, firstDay.day)
        .difference(DateTime.utc(now.year, now.month, now.day))
        .inDays;
