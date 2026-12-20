import 'package:alsalah/core/notifications/notification_service.dart';
import 'package:alsalah/features/reminders/domain/dhikr_reminder_plan.dart';
import 'package:alsalah/features/reminders/domain/ayah_reminder_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('مواعيد التذكير بالنهار بس', () {
    expect(AyahReminderPlan.minutesOfDay(0), isEmpty);
    expect(AyahReminderPlan.minutesOfDay(1440), [9 * 60]);
    expect(AyahReminderPlan.minutesOfDay(360), [6 * 60, 12 * 60, 18 * 60]);
    expect(AyahReminderPlan.minutesOfDay(720), [6 * 60, 18 * 60]);
    final hourly = AyahReminderPlan.minutesOfDay(60);
    expect(hourly.first, 6 * 60);
    expect(hourly.last, 23 * 60);
    expect(hourly.length, 18);
  });

  test('كل نص ساعة: من 6 الصبح لـ 11 بالليل، 35 تذكير', () {
    final half = AyahReminderPlan.minutesOfDay(30);
    expect(half.length, AyahReminderPlan.maxPerDay);
    expect(half.take(3), [360, 390, 420]);
    expect(half.last, 23 * 60);
    final t = AyahReminderPlan.times(DateTime(2026, 12, 18, 21, 10), 1, 30);
    expect(t, [
      DateTime(2026, 12, 18, 21, 30),
      DateTime(2026, 12, 18, 22),
      DateTime(2026, 12, 18, 22, 30),
      DateTime(2026, 12, 18, 23),
    ]);
  });

  test('المواعيد اللي فاتت ما تتجدولش', () {
    final now = DateTime(2026, 12, 18, 13, 30);
    final t = AyahReminderPlan.times(now, 2, 360);
    expect(t, [
      DateTime(2026, 12, 18, 18),
      DateTime(2026, 12, 19, 6),
      DateTime(2026, 12, 19, 12),
      DateTime(2026, 12, 19, 18),
    ]);
  });

  test('آخر الشهر بيعدّي صح', () {
    final t = AyahReminderPlan.times(DateTime(2026, 12, 31, 23), 2, 1440);
    expect(t, [DateTime(2027, 1, 1, 9)]);
  });

  test('رقم الموعد ثابت ومختلف لكل نص ساعة', () {
    final a = AyahReminderPlan.slotOf(DateTime(2026, 12, 18, 8));
    expect(AyahReminderPlan.slotOf(DateTime(2026, 12, 18, 8, 29)), a);
    expect(AyahReminderPlan.slotOf(DateTime(2026, 12, 18, 8, 30)), a + 1);
    expect(AyahReminderPlan.slotOf(DateTime(2026, 12, 18, 9)), a + 2);
    expect(AyahReminderPlan.slotOf(DateTime(2026, 12, 19, 8)), a + 48);
  });

  test('ترتيب الموعد في اليوم ما يطلعش برا 0..34', () {
    final ids = {
      for (final m in AyahReminderPlan.minutesOfDay(30))
        AyahReminderPlan.indexInDay(DateTime(2026, 12, 18, 0, m)),
    };
    expect(ids.length, AyahReminderPlan.maxPerDay);
    expect(ids.reduce((a, b) => a < b ? a : b), 0);
    expect(ids.reduce((a, b) => a > b ? a : b), AyahReminderPlan.maxPerDay - 1);
    // أرقام الآيات (100–134) مش بتدخل في أرقام الذكر (140–173) ولا اليوم اللي بعده.
    expect(kAyahIdOffset + AyahReminderPlan.maxPerDay - 1, lessThan(kDhikrIdOffset));
    expect(kDhikrIdOffset + DhikrReminderPlan.maxPerDay - 1, lessThan(kNotificationIdsPerDay));
  });

  test('الأولوية للأذان والأذكار في حدود العدد المسموح', () {
    DateTime at(int h) => DateTime(2026, 12, 18, h);
    final chosen = fitBudget<DateTime>(
      essential: [at(5), at(12), at(15)],
      optional: [at(20), at(8), at(10)],
      timeOf: (t) => t,
      max: 5,
    );
    expect(chosen, [at(5), at(12), at(15), at(8), at(10)]);

    final tight = fitBudget<DateTime>(
      essential: [at(15), at(5), at(12)],
      optional: [at(8)],
      timeOf: (t) => t,
      max: 2,
    );
    expect(tight, [at(5), at(12)]);
  });

  test('أسماء الاختيارات', () {
    expect(AyahReminderPlan.label(0), 'مقفول');
    expect(AyahReminderPlan.label(30), 'كل نص ساعة');
    expect(AyahReminderPlan.label(180), 'كل 3 ساعات');
    expect(AyahReminderPlan.label(720), 'كل 12 ساعة');
    expect(AyahReminderPlan.label(1440), 'مرة في اليوم');
    expect(AyahReminderPlan.options.where((m) => m > 0).first, 30);
  });
}
