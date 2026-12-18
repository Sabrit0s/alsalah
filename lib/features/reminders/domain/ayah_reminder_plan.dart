/// مواعيد تذكير الآيات.
///
/// التذكير بيشتغل بالنهار بس، من [dayStartHour] لحد [dayEndHour]،
/// عشان ما يصحّيش حد بالليل. "مرة في اليوم" بتيجي الساعة [dailyHour].
class AyahReminderPlan {
  AyahReminderPlan._();

  static const int dayStartHour = 8;
  static const int dayEndHour = 22;
  static const int dailyHour = 9;

  /// الاختيارات المتاحة بالساعات (0 = مقفول).
  static const List<int> options = [0, 1, 2, 3, 4, 6, 12, 24];

  static String label(int hours) => switch (hours) {
        0 => 'مقفول',
        1 => 'كل ساعة',
        2 => 'كل ساعتين',
        24 => 'مرة في اليوم',
        _ when hours <= 10 => 'كل $hours ساعات',
        _ => 'كل $hours ساعة',
      };

  /// ساعات التذكير في اليوم الواحد.
  static List<int> hoursOfDay(int everyHours) {
    if (everyHours <= 0) return const [];
    if (everyHours >= 24) return const [dailyHour];
    return [
      for (var h = dayStartHour; h <= dayEndHour; h += everyHours) h,
    ];
  }

  /// كل مواعيد التذكير في الأيام [days] الجاية (من أول يوم [from])،
  /// اللي لسه ما جاش وقتها.
  static List<DateTime> times(DateTime from, int days, int everyHours) {
    final today = DateTime(from.year, from.month, from.day);
    final hours = hoursOfDay(everyHours);
    return [
      for (var d = 0; d < days; d++)
        for (final h in hours)
          if (DateTime(today.year, today.month, today.day + d, h)
              .isAfter(from))
            DateTime(today.year, today.month, today.day + d, h),
    ];
  }

  /// رقم ثابت لكل موعد (عشان كل تذكير ياخد آية ثابتة حتى لو اتعادت الجدولة).
  static int slotOf(DateTime t) =>
      DateTime.utc(t.year, t.month, t.day)
              .difference(DateTime.utc(2026, 1, 1))
              .inDays *
          24 +
      t.hour;
}

/// يختار الإشعارات اللي هتتجدول في حدود [max]:
/// الأساسية (الأذان والأذكار) الأول بالكامل، وبعدها الإضافية (تذكير الآيات)
/// الأقرب فالأقرب في المكان اللي فاضل.
List<T> fitBudget<T>({
  required List<T> essential,
  required List<T> optional,
  required DateTime Function(T) timeOf,
  required int max,
}) {
  final e = [...essential]..sort((a, b) => timeOf(a).compareTo(timeOf(b)));
  if (e.length >= max) return e.take(max).toList();
  final o = [...optional]..sort((a, b) => timeOf(a).compareTo(timeOf(b)));
  return [...e, ...o.take(max - e.length)];
}
