import 'dart:convert';

/// نصاب الدهب والفضة بالجرام (الأرقام الشائعة، ومكتوبة للمراجعة الشرعية).
const double kGoldNisabGrams = 85;
const double kSilverNisabGrams = 595;

/// ربع العشر.
const double kZakatRate = 0.025;

enum NisabBasis { gold, silver }

/// اللي المستخدم كتبه في حاسبة الزكاة. كله على الموبايل بس.
class ZakatInput {
  const ZakatInput({
    this.cash = 0,
    this.gold24 = 0,
    this.gold21 = 0,
    this.gold18 = 0,
    this.silverGrams = 0,
    this.tradeGoods = 0,
    this.receivables = 0,
    this.debtsDue = 0,
    this.goldPrice24 = 0,
    this.silverPrice = 0,
    this.basis = NisabBasis.gold,
  });

  /// فلوس كاش وفي البنك.
  final double cash;

  /// جرامات الدهب حسب العيار.
  final double gold24;
  final double gold21;
  final double gold18;
  final double silverGrams;

  /// قيمة بضاعة التجارة.
  final double tradeGoods;

  /// فلوس ليك عند حد ومتوقع ترجع.
  final double receivables;

  /// ديون عليك لازم تتدفع دلوقتي.
  final double debtsDue;

  /// سعر جرام الدهب عيار 24 وسعر جرام الفضة النهارده (المستخدم بيكتبهم).
  final double goldPrice24;
  final double silverPrice;
  final NisabBasis basis;

  /// جرامات الدهب الصافي (عيار 24).
  double get pureGoldGrams => gold24 + gold21 * 21 / 24 + gold18 * 18 / 24;

  Map<String, dynamic> toJson() => {
        'cash': cash,
        'g24': gold24,
        'g21': gold21,
        'g18': gold18,
        'silver': silverGrams,
        'trade': tradeGoods,
        'recv': receivables,
        'debts': debtsDue,
        'gp': goldPrice24,
        'sp': silverPrice,
        'basis': basis.name,
      };

  String encode() => jsonEncode(toJson());

  static ZakatInput decode(String? raw) {
    if (raw == null || raw.isEmpty) return const ZakatInput();
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return const ZakatInput();
      double n(String k) {
        final v = j[k];
        return v is num && v.isFinite && v >= 0 ? v.toDouble() : 0;
      }

      return ZakatInput(
        cash: n('cash'),
        gold24: n('g24'),
        gold21: n('g21'),
        gold18: n('g18'),
        silverGrams: n('silver'),
        tradeGoods: n('trade'),
        receivables: n('recv'),
        debtsDue: n('debts'),
        goldPrice24: n('gp'),
        silverPrice: n('sp'),
        basis: j['basis'] == 'silver' ? NisabBasis.silver : NisabBasis.gold,
      );
    } on FormatException {
      return const ZakatInput();
    }
  }
}

class ZakatResult {
  const ZakatResult({
    required this.goldValue,
    required this.silverValue,
    required this.total,
    required this.nisab,
    required this.zakat,
  });

  final double goldValue;
  final double silverValue;

  /// اللي عليه زكاة بعد خصم الديون (مش أقل من صفر).
  final double total;

  /// قيمة النصاب بالسعر اللي اتكتب (0 لو السعر مش مكتوب).
  final double nisab;

  /// الزكاة المستحقة (0 لو أقل من النصاب).
  final double zakat;

  bool get hasNisab => nisab > 0;
  bool get reachesNisab => hasNisab && total >= nisab;
}

ZakatResult computeZakat(ZakatInput i) {
  final goldValue = i.pureGoldGrams * i.goldPrice24;
  final silverValue = i.silverGrams * i.silverPrice;
  final gross = i.cash + goldValue + silverValue + i.tradeGoods + i.receivables;
  final total = (gross - i.debtsDue).clamp(0, double.infinity).toDouble();
  final nisab = i.basis == NisabBasis.gold
      ? kGoldNisabGrams * i.goldPrice24
      : kSilverNisabGrams * i.silverPrice;
  final due = nisab > 0 && total >= nisab;
  return ZakatResult(
    goldValue: goldValue,
    silverValue: silverValue,
    total: total,
    nisab: nisab,
    zakat: due ? total * kZakatRate : 0,
  );
}

/// "12,345.50"
String formatMoney(double v) {
  final fixed = v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2);
  final parts = fixed.split('.');
  final buf = StringBuffer();
  final digits = parts[0];
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return parts.length > 1 ? '$buf.${parts[1]}' : buf.toString();
}
