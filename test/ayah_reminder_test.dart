import 'package:alsalah/features/reminders/domain/ayah_reminder_plan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ساعات التذكير بالنهار بس', () {
    expect(AyahReminderPlan.hoursOfDay(0), isEmpty);
    expect(AyahReminderPlan.hoursOfDay(24), [9]);
    expect(AyahReminderPlan.hoursOfDay(6), [8, 14, 20]);
    expect(AyahReminderPlan.hoursOfDay(12), [8, 20]);
    final hourly = AyahReminderPlan.hoursOfDay(1);
    expect(hourly.first, 8);
    expect(hourly.last, 22);
    expect(hourly.length, 15);
  });

  test('المواعيد اللي فاتت ما تتجدولش', () {
    final now = DateTime(2026, 12, 18, 13, 30);
    final t = AyahReminderPlan.times(now, 2, 6);
    expect(t, [
      DateTime(2026, 12, 18, 14),
      DateTime(2026, 12, 18, 20),
      DateTime(2026, 12, 19, 8),
      DateTime(2026, 12, 19, 14),
      DateTime(2026, 12, 19, 20),
    ]);
  });

  test('آخر الشهر بيعدّي صح', () {
    final t = AyahReminderPlan.times(DateTime(2026, 12, 31, 23), 2, 24);
    expect(t, [DateTime(2027, 1, 1, 9)]);
  });

  test('رقم الموعد ثابت ومختلف لكل ساعة', () {
    final a = AyahReminderPlan.slotOf(DateTime(2026, 12, 18, 8));
    expect(AyahReminderPlan.slotOf(DateTime(2026, 12, 18, 8, 59)), a);
    expect(AyahReminderPlan.slotOf(DateTime(2026, 12, 18, 9)), a + 1);
    expect(AyahReminderPlan.slotOf(DateTime(2026, 12, 19, 8)), a + 24);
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
    expect(AyahReminderPlan.label(3), 'كل 3 ساعات');
    expect(AyahReminderPlan.label(12), 'كل 12 ساعة');
    expect(AyahReminderPlan.label(24), 'مرة في اليوم');
  });
}
