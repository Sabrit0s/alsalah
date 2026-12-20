import 'ayah_reminder_plan.dart';

/// مواعيد تذكير الذكر في نص اليوم.
///
/// بيبدأ 6:15 الصبح وآخره 11 بالليل. الربع ساعة دي عشان ما ييجيش مع
/// تذكير الآية في نفس الدقيقة (الآية بتيجي على الساعة أو النص).
class DhikrReminderPlan {
  DhikrReminderPlan._();

  static const int startMinute = 6 * 60 + 15;
  static const int endMinute = 23 * 60;

  /// الاختيارات بالدقايق (0 = مقفول).
  static const List<int> options = [0, 30, 60, 120, 180, 240];

  /// أقصى عدد في اليوم (كل نص ساعة من 6:15 لـ 10:45 = 34).
  static const int maxPerDay = (endMinute - startMinute) ~/ 30 + 1;

  static String label(int minutes) => AyahReminderPlan.label(minutes);

  /// مواعيد اليوم الواحد بالدقايق من نص الليل.
  static List<int> minutesOfDay(int everyMinutes) {
    if (everyMinutes <= 0) return const [];
    final step = everyMinutes < 30 ? 30 : everyMinutes;
    return [for (var m = startMinute; m <= endMinute; m += step) m];
  }

  /// المواعيد اللي لسه ما جاتش في الأيام [days] الجاية.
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

  /// ترتيب الموعد جوه يومه (0 لحد [maxPerDay] - 1)، للـ id بتاع الإشعار.
  static int indexInDay(DateTime t) =>
      ((t.hour * 60 + t.minute - startMinute) ~/ 30).clamp(0, maxPerDay - 1);

  /// الذكر اللي يتبعت في الموعد ده: بيلف على الأذكار المختارة بالترتيب،
  /// وثابت لنفس الموعد حتى لو الجدولة اتعادت.
  static int phraseFor(DateTime t, List<int> selected) {
    if (selected.isEmpty) return 0;
    final day = DateTime.utc(t.year, t.month, t.day)
        .difference(DateTime.utc(2026, 1, 1))
        .inDays;
    final slot = day * maxPerDay + indexInDay(t);
    return selected[slot % selected.length];
  }
}
