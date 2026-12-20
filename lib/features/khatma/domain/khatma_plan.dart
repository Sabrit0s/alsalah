import '../../../core/i18n/tr.dart';
/// خطة ختمة: المصحف (604 صفحة) متقسّم على عدد أيام، وبنتابع آخر صفحة اتقرت.
class KhatmaPlan {
  const KhatmaPlan({
    required this.start,
    required this.days,
    this.lastPage = 0,
  });

  static const int totalPages = 604;

  /// المدد المتاحة بالأيام.
  static const List<int> options = [7, 10, 15, 20, 30, 40, 60, 90, 120, 180, 365];

  static String label(int days) => switch (days) {
        30 => tr('30 يوم (جزء كل يوم)'),
        60 => tr('60 يوم (نص جزء كل يوم)'),
        365 => tr('سنة'),
        _ => trf('{0} يوم', [days]),
      };

  /// أول يوم في الخطة (التاريخ بس).
  final DateTime start;
  final int days;

  /// آخر صفحة خلصت (0 = لسه ما بدأش).
  final int lastPage;

  bool get finished => lastPage >= totalPages;

  int get pagesPerDay => (totalPages / days).ceil();

  static DateTime _date(DateTime t) => DateTime(t.year, t.month, t.day);

  /// رقم اليوم في الخطة (0 = أول يوم)، ومش بيعدّي آخر يوم.
  int dayIndex(DateTime now) {
    final d = DateTime.utc(now.year, now.month, now.day)
        .difference(DateTime.utc(start.year, start.month, start.day))
        .inDays;
    return d.clamp(0, days - 1);
  }

  /// صفحات اليوم ده في الخطة الأصلية (من غير حساب التأخير).
  (int from, int to) plannedFor(int day) {
    final from = (day * pagesPerDay + 1).clamp(1, totalPages);
    final to = ((day + 1) * pagesPerDay).clamp(1, totalPages);
    return (from, to);
  }

  /// المفروض يكون وصل لحد صفحة كام آخر النهارده.
  int expectedPage(DateTime now) => plannedFor(dayIndex(now)).$2;

  /// موجب = متأخر بالعدد ده من الصفحات، سالب = متقدم.
  int behindBy(DateTime now) => expectedPage(now) - lastPage;

  /// ورد النهارده: من بعد آخر صفحة لحد المفروض النهارده (بيشمل التأخير).
  /// null لو ورد النهارده خلص أو الختمة خلصت.
  (int from, int to)? todayWird(DateTime now) {
    if (finished) return null;
    final to = expectedPage(now);
    if (lastPage >= to) return null;
    return (lastPage + 1, to);
  }

  /// آخر يوم في الخطة.
  DateTime get endDate => _date(start).add(Duration(days: days - 1));

  KhatmaPlan withLastPage(int page) => KhatmaPlan(
        start: start,
        days: days,
        lastPage: page.clamp(0, totalPages),
      );
}
