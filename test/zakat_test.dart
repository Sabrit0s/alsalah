import 'package:alsalah/features/zakat/domain/zakat.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('أقل من النصاب: مفيش زكاة', () {
    final r = computeZakat(const ZakatInput(cash: 100000, goldPrice24: 4000));
    expect(r.nisab, 340000);
    expect(r.reachesNisab, isFalse);
    expect(r.zakat, 0);
  });

  test('فلوس ودهب بعيارات مختلفة وديون', () {
    final r = computeZakat(const ZakatInput(
      cash: 300000,
      gold21: 48, // = 42 جرام عيار 24
      goldPrice24: 4000,
      receivables: 20000,
      debtsDue: 8000,
    ));
    expect(r.goldValue, 168000);
    expect(r.total, 480000);
    expect(r.reachesNisab, isTrue);
    expect(r.zakat, 12000);
  });

  test('نصاب الفضة، ومن غير سعر مفيش حكم', () {
    final r = computeZakat(const ZakatInput(cash: 30000, silverPrice: 50, basis: NisabBasis.silver));
    expect(r.nisab, 29750);
    expect(r.zakat, 750);
    final none = computeZakat(const ZakatInput(cash: 1e9));
    expect(none.hasNisab, isFalse);
    expect(none.zakat, 0);
  });

  test('الحفظ والقراءة، والأرقام الغلط بتبقى صفر', () {
    const i = ZakatInput(cash: 1500.5, gold18: 10, basis: NisabBasis.silver);
    final back = ZakatInput.decode(i.encode());
    expect(back.cash, 1500.5);
    expect(back.gold18, 10);
    expect(back.basis, NisabBasis.silver);
    expect(ZakatInput.decode('{"cash":-5,"g24":"x"}').cash, 0);
    expect(formatMoney(1234567), '1,234,567');
    expect(formatMoney(12000.5), '12,000.50');
  });
}
