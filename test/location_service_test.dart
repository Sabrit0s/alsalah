import 'package:alsalah/core/location/location_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('أقرب محافظة للمكان', () {
    expect(nearestCity(30.0131, 31.2089)?.name, 'الجيزة'); // جامعة القاهرة
    expect(nearestCity(31.2001, 29.9187)?.name, 'الإسكندرية');
    expect(nearestCity(51.5, -0.12), isNull); // لندن
  });

  test('المسافة بين القاهرة والإسكندرية حوالي 180 كم', () {
    final d = distanceKm(30.0444, 31.2357, 31.2001, 29.9187);
    expect(d, inInclusiveRange(170, 190));
  });

  test('السطر اللي بيوضح المكان فيه المحافظة والدقة', () {
    const f = LocationFix(
      latitude: 30.0444,
      longitude: 31.2357,
      accuracyMeters: 18.4,
      approximate: false,
    );
    expect(describeFix(f), 'قريب من القاهرة • الدقة حوالي 18 متر');
  });
}
