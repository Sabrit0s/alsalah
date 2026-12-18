import 'package:alsalah/features/qibla/domain/qibla_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('اتجاه القبلة من القاهرة والإسكندرية', () {
    // القاهرة حوالي 136° والإسكندرية حوالي 134° من الشمال.
    expect(qiblaBearing(30.0444, 31.2357), closeTo(136.1, 1));
    expect(qiblaBearing(31.2001, 29.9187), closeTo(134.3, 1.5));
  });

  test('الانحراف المغناطيسي في مصر شرقي وصغير', () {
    final dec = magneticDeclination(30.0444, 31.2357, DateTime(2026, 12, 18));
    expect(dec, inInclusiveRange(3.0, 7.0));
  });

  test('اللفة بين −180 و180 ومع مراعاة 359 جنب 1', () {
    expect(turnAngle(136, 136), 0);
    expect(turnAngle(136, 100), 36);
    expect(turnAngle(136, 170), -34);
    expect(turnAngle(10, 350), 20);
    expect(turnAngle(350, 10), -20);
    expect(turnAngle(180, 0).abs(), 180);
  });

  test('متجه للقبلة في حدود 5 درجات', () {
    expect(isFacingQibla(4.9), isTrue);
    expect(isFacingQibla(-5), isTrue);
    expect(isFacingQibla(6), isFalse);
    expect(turnHint(3), 'إنت متجه للقبلة');
    expect(turnHint(20), 'لف يمين 20°');
    expect(turnHint(-45.4), 'لف شمال 45°');
  });

  test('التنعيم ما بيلفّش اللفة الطويلة عند الشمال', () {
    expect(smoothHeading(null, 370), 10);
    final s = smoothHeading(350, 10, factor: 0.5);
    expect(s, closeTo(0, 1e-9));
    expect(normalize360(-90), 270);
  });
}
