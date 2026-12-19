import 'package:alsalah/features/home/data/home_widget_service.dart';
import 'package:alsalah/features/prayer_times/domain/prayer_times_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('مواعيد الويدجت: 5 صلوات × 3 أيام بالترتيب', () {
    final service = PrayerTimesService(30.0444, 31.2357); // القاهرة
    final raw = HomeWidgetService.encodePrayers(
      service,
      DateTime(2026, 12, 19, 13),
    );
    final items = raw.split(';');
    expect(items.length, 15);
    final times = [for (final i in items) int.parse(i.split('|')[0])];
    for (var k = 1; k < times.length; k++) {
      expect(times[k], greaterThan(times[k - 1]));
    }
    expect(items.first.split('|')[1], 'الفجر');
    expect(items[4].split('|')[1], 'العشاء');
    expect(items.every((i) => i.split('|').length == 3), isTrue);
  });

  test('التاريخ الهجري لكل يوم للويدجت: 3 أيام، كل يوم من أوله', () {
    final raw = HomeWidgetService.encodeHijriDays(
      DateTime(2026, 12, 19, 13),
      0,
    );
    final items = raw.split(';');
    expect(items.length, 3);
    final first = items.first.split('|');
    expect(int.parse(first[0]), DateTime(2026, 12, 19).millisecondsSinceEpoch);
    expect(first[1], isNotEmpty);
    expect(items.toSet().length, 3);
  });
}
