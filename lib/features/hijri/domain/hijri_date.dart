import 'package:hijri/hijri_calendar.dart';

import '../../quran/domain/quran_models.dart' show toArabicDigits;
import '../../../core/i18n/tr.dart';

/// التاريخ الهجري محسوب بتقويم أم القرى (جداول مكتبة hijri)، أوفلاين بالكامل.
/// الحساب ممكن يفرق يوم عن الرؤية المعلنة، فالمستخدم يقدر يظبطه
/// بـ [kHijriAdjustRange] يوم لقدام أو لورا من الإعدادات.

/// أقصى تظبيط مسموح بيه بالأيام (في الاتجاهين).
const int kHijriAdjustRange = 2;

/// السنين اللي جداول أم القرى بتغطيها.
const int kHijriMinYear = 1356;
const int kHijriMaxYear = 1500;

List<String> get hijriMonthNames => [
  tr('محرم'),
  tr('صفر'),
  tr('ربيع الأول'),
  tr('ربيع الآخر'),
  tr('جمادى الأولى'),
  tr('جمادى الآخرة'),
  tr('رجب'),
  tr('شعبان'),
  tr('رمضان'),
  tr('شوال'),
  tr('ذو القعدة'),
  tr('ذو الحجة'),
];

List<String> get gregorianMonthNames => [
  tr('يناير'),
  tr('فبراير'),
  tr('مارس'),
  tr('أبريل'),
  tr('مايو'),
  tr('يونيو'),
  tr('يوليو'),
  tr('أغسطس'),
  tr('سبتمبر'),
  tr('أكتوبر'),
  tr('نوفمبر'),
  tr('ديسمبر'),
];

/// بالترتيب بتاع `DateTime.weekday` (الاثنين = 1).
List<String> get weekdayNames => [
  tr('الاثنين'),
  tr('الثلاثاء'),
  tr('الأربعاء'),
  tr('الخميس'),
  tr('الجمعة'),
  tr('السبت'),
  tr('الأحد'),
];

/// أيام الأسبوع في رأس التقويم، والأسبوع بيبدأ بالسبت.
List<String> get weekHeaderFromSaturday => [
  tr('سبت'),
  tr('أحد'),
  tr('اثنين'),
  tr('ثلاثاء'),
  tr('أربعاء'),
  tr('خميس'),
  tr('جمعة'),
];

class HijriDate {
  const HijriDate(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  String get monthName => hijriMonthNames[month - 1];

  @override
  bool operator ==(Object other) =>
      other is HijriDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => '$year/$month/$day';
}

int clampHijriAdjust(int days) =>
    days.clamp(-kHijriAdjustRange, kHijriAdjustRange);

/// التاريخ الهجري لليوم الميلادي [date] بعد التظبيط.
HijriDate hijriFromGregorian(DateTime date, {int adjust = 0}) {
  final d = DateTime(date.year, date.month, date.day + clampHijriAdjust(adjust));
  final h = HijriCalendar.fromDate(d);
  return HijriDate(h.hYear, h.hMonth, h.hDay);
}

/// اليوم الميلادي اللي يقابل التاريخ الهجري ده بعد التظبيط.
DateTime gregorianFromHijri(int year, int month, int day, {int adjust = 0}) {
  final g = HijriCalendar().hijriToGregorian(year, month, day);
  return DateTime(g.year, g.month, g.day - clampHijriAdjust(adjust));
}

/// عدد أيام الشهر الهجري (29 أو 30).
int hijriMonthLength(int year, int month) =>
    HijriCalendar().getDaysInMonth(year, month);

/// الشهر اللي بعده أو اللي قبله، من غير ما نخرج برا الجداول.
(int, int) shiftHijriMonth(int year, int month, int by) {
  final index = (year * 12 + (month - 1) + by)
      .clamp(kHijriMinYear * 12, kHijriMaxYear * 12 + 11);
  return (index ~/ 12, index % 12 + 1);
}

/// المناسبات اللي بنعلّم عليها في التقويم.
String? hijriOccasion(HijriDate d) => switch ((d.month, d.day)) {
      (9, 1) => tr('أول رمضان'),
      (10, 1) => tr('عيد الفطر'),
      (12, 9) => tr('يوم عرفة'),
      (12, 10) => tr('عيد الأضحى'),
      _ => null,
    };

bool isRamadan(HijriDate d) => d.month == 9;

String formatHijri(HijriDate d) =>
    trf('{0} {1} {2} هـ', [toArabicDigits(d.day), d.monthName, toArabicDigits(d.year)]);

String formatGregorian(DateTime d) =>
    '${toArabicDigits(d.day)} ${gregorianMonthNames[d.month - 1]} ${toArabicDigits(d.year)}';

String weekdayName(DateTime d) => weekdayNames[d.weekday - 1];

/// كام خانة فاضية قبل أول يوم في الشهر، والأسبوع بيبدأ بالسبت.
int leadingBlanksFromSaturday(DateTime firstDay) =>
    (firstDay.weekday - DateTime.saturday + 7) % 7;

/// وصف التظبيط: التاريخ المعروض بيتأخر أو بيتقدم كام يوم.
String hijriAdjustLabel(int days) => switch (clampHijriAdjust(days)) {
      -2 => tr('يومين لورا'),
      -1 => tr('يوم لورا'),
      1 => tr('يوم لقدام'),
      2 => tr('يومين لقدام'),
      _ => tr('بدون تظبيط'),
    };
