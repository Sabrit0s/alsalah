import '../../hijri/domain/hijri_date.dart';
import '../../../core/i18n/tr.dart';

/// أنواع صيام التطوع اللي بنذكّر بيها.
enum FastKind {
  arafah('يوم عرفة', '9 ذو الحجة'),
  ashura('تاسوعاء وعاشوراء', '9 و10 محرم'),
  whiteDays('الأيام البيض', '13 و14 و15 من كل شهر هجري'),
  mondayThursday('الاتنين والخميس', 'كل أسبوع');

  const FastKind(this._title, this._when);
  final String _title;
  String get title => tr(_title);
  final String _when;
  String get when => tr(_when);

  static List<FastKind> fromNames(List<String>? names) {
    if (names == null) return values;
    return [
      for (final k in values)
        if (names.contains(k.name)) k,
    ];
  }
}

/// أيام مش بنذكّر فيها بصيام تطوع: رمضان كله، والعيدين، وأيام التشريق.
bool isNoVoluntaryFastDay(HijriDate h) =>
    h.month == 9 ||
    (h.month == 10 && h.day == 1) ||
    (h.month == 12 && h.day >= 10 && h.day <= 13);

/// نوع صيام التطوع في اليوم ده (لو أكتر من نوع بيرجع الأهم)، أو null.
FastKind? fastKindFor(DateTime date, Set<FastKind> kinds, {int adjust = 0}) {
  final h = hijriFromGregorian(date, adjust: adjust);
  if (isNoVoluntaryFastDay(h)) return null;
  if (kinds.contains(FastKind.arafah) && h.month == 12 && h.day == 9) {
    return FastKind.arafah;
  }
  if (kinds.contains(FastKind.ashura) && h.month == 1 && (h.day == 9 || h.day == 10)) {
    return FastKind.ashura;
  }
  if (kinds.contains(FastKind.whiteDays) && h.day >= 13 && h.day <= 15) {
    return FastKind.whiteDays;
  }
  if (kinds.contains(FastKind.mondayThursday) &&
      (date.weekday == DateTime.monday || date.weekday == DateTime.thursday)) {
    return FastKind.mondayThursday;
  }
  return null;
}

/// أيام صيام التطوع الجاية من [from] لمدة [days] يوم.
List<(DateTime, FastKind)> upcomingFasts(
  DateTime from,
  int days,
  Set<FastKind> kinds, {
  int adjust = 0,
}) {
  final start = DateTime(from.year, from.month, from.day);
  return [
    for (var i = 0; i < days; i++)
      if (fastKindFor(DateTime(start.year, start.month, start.day + i), kinds, adjust: adjust)
          case final k?)
        (DateTime(start.year, start.month, start.day + i), k),
  ];
}

/// نص التذكير بالليل قبل يوم الصيام. من غير أي فضل أو حكم، دي مسؤولية الشيخ.
String fastReminderText(DateTime date, FastKind kind, {bool female = false}) {
  final day = weekdayName(date);
  final what = switch (kind) {
    FastKind.arafah => tr('بكرة يوم عرفة'),
    FastKind.ashura => trf('بكرة {0}، {1}', [day, kind.title]),
    FastKind.whiteDays => trf('بكرة {0}، من الأيام البيض', [day]),
    FastKind.mondayThursday => trf('بكرة {0}', [day]),
  };
  return female
      ? trf('{0}. لو ناوية تصومي، متنسيش السحور والنية.', [what])
      : trf('{0}. لو ناوي تصوم، متنساش السحور والنية.', [what]);
}

/// ساعة تذكير الصيام بالليل قبلها.
const int kFastReminderHour = 21;
