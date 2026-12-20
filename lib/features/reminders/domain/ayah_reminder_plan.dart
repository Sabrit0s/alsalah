import '../../../core/i18n/tr.dart';
/// مواعيد تذكير الآيات.
///
/// التذكير بيشتغل بالنهار بس، من [dayStartHour] لحد [dayEndHour]،
/// عشان ما يصحّيش حد بالليل. "مرة في اليوم" بتيجي الساعة [dailyHour].
class AyahReminderPlan {
  AyahReminderPlan._();

  static const int dayStartHour = 6;
  static const int dayEndHour = 23;
  static const int dailyHour = 9;

  /// الاختيارات المتاحة بالدقايق (0 = مقفول). أقل فترة نص ساعة.
  static const List<int> options = [0, 30, 60, 120, 180, 240, 360, 720, 1440];

  /// أقصى عدد تذكيرات في اليوم (كل نص ساعة من 6 الصبح لـ 11 بالليل = 35).
  static const int maxPerDay = (dayEndHour - dayStartHour) * 2 + 1;

  static String label(int minutes) => switch (minutes) {
        0 => tr('مقفول'),
        30 => tr('كل نص ساعة'),
        60 => tr('كل ساعة'),
        120 => tr('كل ساعتين'),
        1440 => tr('مرة في اليوم'),
        _ when minutes ~/ 60 <= 10 => trf('كل {0} ساعات', [minutes ~/ 60]),
        _ => trf('كل {0} ساعة', [minutes ~/ 60]),
      };

  /// مواعيد التذكير في اليوم الواحد، بالدقايق من نص الليل.
  static List<int> minutesOfDay(int everyMinutes) {
    if (everyMinutes <= 0) return const [];
    if (everyMinutes >= 1440) return const [dailyHour * 60];
    final step = everyMinutes < 30 ? 30 : everyMinutes;
    return [
      for (var m = dayStartHour * 60; m <= dayEndHour * 60; m += step) m,
    ];
  }

  /// كل مواعيد التذكير في الأيام [days] الجاية (من أول يوم [from])،
  /// اللي لسه ما جاش وقتها.
  static List<DateTime> times(DateTime from, int days, int everyMinutes) {
    final today = DateTime(from.year, from.month, from.day);
    final minutes = minutesOfDay(everyMinutes);
    return [
      for (var d = 0; d < days; d++)
        for (final m in minutes)
          if (DateTime(today.year, today.month, today.day + d, 0, m)
              .isAfter(from))
            DateTime(today.year, today.month, today.day + d, 0, m),
    ];
  }

  /// رقم ثابت لكل نص ساعة (عشان كل تذكير ياخد آية ثابتة حتى لو اتعادت الجدولة).
  static int slotOf(DateTime t) =>
      DateTime.utc(t.year, t.month, t.day)
              .difference(DateTime.utc(2026, 1, 1))
              .inDays *
          48 +
      t.hour * 2 +
      (t.minute >= 30 ? 1 : 0);

  /// ترتيب الموعد جوه يومه (0 لحد [maxPerDay] - 1)، للـ id بتاع الإشعار.
  static int indexInDay(DateTime t) =>
      ((t.hour * 60 + t.minute - dayStartHour * 60) ~/ 30)
          .clamp(0, maxPerDay - 1);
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
