import 'package:alsalah/features/fasting/domain/fasting_plan.dart';
import 'package:alsalah/features/hijri/domain/hijri_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final all = FastKind.values.toSet();

  test('عرفة وعاشوراء والأيام البيض بالتاريخ الهجري', () {
    expect(fastKindFor(gregorianFromHijri(1447, 12, 9), all), FastKind.arafah);
    expect(fastKindFor(gregorianFromHijri(1448, 1, 9), all), FastKind.ashura);
    expect(fastKindFor(gregorianFromHijri(1448, 1, 10), all), FastKind.ashura);
    expect(fastKindFor(gregorianFromHijri(1448, 2, 14), all), FastKind.whiteDays);
  });

  test('مفيش تذكير في رمضان والعيدين وأيام التشريق', () {
    for (var d = 1; d <= 29; d++) {
      expect(fastKindFor(gregorianFromHijri(1448, 9, d), all), isNull, reason: 'رمضان $d');
    }
    expect(fastKindFor(gregorianFromHijri(1448, 10, 1), all), isNull);
    for (var d = 10; d <= 13; d++) {
      expect(fastKindFor(gregorianFromHijri(1447, 12, d), all), isNull, reason: 'ذو الحجة $d');
    }
  });

  test('الاتنين والخميس، وبس الأنواع اللي المستخدم اختارها', () {
    // اتنين في رجب (مش من الأيام البيض).
    var d = gregorianFromHijri(1448, 7, 1);
    while (d.weekday != DateTime.monday ||
        [13, 14, 15].contains(hijriFromGregorian(d).day)) {
      d = DateTime(d.year, d.month, d.day + 1);
    }
    expect(fastKindFor(d, all), FastKind.mondayThursday);
    expect(fastKindFor(d, {FastKind.whiteDays}), isNull);
    expect(fastKindFor(gregorianFromHijri(1447, 12, 9), {FastKind.mondayThursday}),
        anyOf(isNull, FastKind.mondayThursday));
  });

  test('الأيام الجاية بالترتيب، والتذكير من غير فضل أو حكم', () {
    final list = upcomingFasts(DateTime(2026, 12, 19), 60, all);
    expect(list, isNotEmpty);
    for (var i = 1; i < list.length; i++) {
      expect(list[i].$1.isAfter(list[i - 1].$1), isTrue);
    }
    final t = fastReminderText(gregorianFromHijri(1447, 12, 9), FastKind.arafah);
    expect(t, startsWith('بكرة يوم عرفة'));
    expect(t, isNot(contains('فضل')));
    expect(fastReminderText(DateTime(2026, 12, 21), FastKind.mondayThursday, female: true),
        contains('ناوية'));
  });
}
