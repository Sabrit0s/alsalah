import 'package:adhan/adhan.dart';

import '../../../core/i18n/tr.dart';

/// إعدادات حساب المواقيت: الطريقة، ومذهب العصر، وتعديل بالدقايق لكل صلاة.
/// الافتراضي الهيئة المصرية العامة للمساحة وعصر الجمهور، زي التطبيق من الأول.
class PrayerCalcConfig {
  const PrayerCalcConfig({
    this.method = CalculationMethod.egyptian,
    this.hanafiAsr = false,
    this.offsets = const {},
  });

  final CalculationMethod method;

  /// عصر الحنفي (ظل الشيء مثليه)؛ غير كده عصر الجمهور (مثله).
  final bool hanafiAsr;

  /// تعديل بالدقايق لكل صلاة (من -30 لـ +30).
  final Map<Prayer, int> offsets;

  static const int maxOffset = 30;

  /// الإعدادات اللي التطبيق شغال بيها دلوقتي (الإعدادات بتحدّثها).
  static PrayerCalcConfig active = const PrayerCalcConfig();

  /// الطرق بالترتيب اللي بتظهر بيه.
  static const List<CalculationMethod> methods = [
    CalculationMethod.egyptian,
    CalculationMethod.umm_al_qura,
    CalculationMethod.muslim_world_league,
    CalculationMethod.karachi,
    CalculationMethod.dubai,
    CalculationMethod.kuwait,
    CalculationMethod.qatar,
    CalculationMethod.turkey,
    CalculationMethod.singapore,
    CalculationMethod.north_america,
    CalculationMethod.moon_sighting_committee,
    CalculationMethod.tehran,
  ];

  static String methodName(CalculationMethod m) => switch (m) {
        CalculationMethod.egyptian => tr('الهيئة المصرية العامة للمساحة'),
        CalculationMethod.umm_al_qura => tr('أم القرى (السعودية)'),
        CalculationMethod.muslim_world_league => tr('رابطة العالم الإسلامي'),
        CalculationMethod.karachi => tr('جامعة العلوم الإسلامية بكراتشي'),
        CalculationMethod.dubai => tr('دبي'),
        CalculationMethod.kuwait => tr('الكويت'),
        CalculationMethod.qatar => tr('قطر'),
        CalculationMethod.turkey => tr('تركيا (رئاسة الشؤون الدينية)'),
        CalculationMethod.singapore => tr('سنغافورة'),
        CalculationMethod.north_america => tr('أمريكا الشمالية (ISNA)'),
        CalculationMethod.moon_sighting_committee => tr('لجنة رؤية الهلال'),
        CalculationMethod.tehran => tr('معهد الجيوفيزياء بطهران'),
        _ => m.name,
      };

  /// زوايا الفجر والعشاء للطريقة (للعرض بس).
  static String methodAngles(CalculationMethod m) {
    final p = m.getParameters();
    final isha = p.ishaInterval > 0
        ? trf('العشاء بعد المغرب بـ {0} دقيقة', [p.ishaInterval])
        : trf('العشاء {0}°', [_deg(p.ishaAngle ?? 0)]);
    return '${trf('الفجر {0}°', [_deg(p.fajrAngle)])} • $isha';
  }

  static String _deg(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  CalculationParameters parameters() {
    final p = method.getParameters()
      ..madhab = hanafiAsr ? Madhab.hanafi : Madhab.shafi;
    int o(Prayer x) => (offsets[x] ?? 0).clamp(-maxOffset, maxOffset);
    p.adjustments = PrayerAdjustments(
      fajr: o(Prayer.fajr),
      sunrise: o(Prayer.sunrise),
      dhuhr: o(Prayer.dhuhr),
      asr: o(Prayer.asr),
      maghrib: o(Prayer.maghrib),
      isha: o(Prayer.isha),
    );
    return p;
  }

  PrayerCalcConfig copyWith({
    CalculationMethod? method,
    bool? hanafiAsr,
    Map<Prayer, int>? offsets,
  }) =>
      PrayerCalcConfig(
        method: method ?? this.method,
        hanafiAsr: hanafiAsr ?? this.hanafiAsr,
        offsets: offsets ?? this.offsets,
      );

  bool get isDefault =>
      method == CalculationMethod.egyptian &&
      !hanafiAsr &&
      offsets.values.every((v) => v == 0);

  /// للحفظ: "طريقة|حنفي|فجر,شروق,ظهر,عصر,مغرب,عشا".
  String encode() => [
        method.name,
        hanafiAsr ? '1' : '0',
        [
          for (final p in _order) offsets[p] ?? 0,
        ].join(','),
      ].join('|');

  static const _order = [
    Prayer.fajr,
    Prayer.sunrise,
    Prayer.dhuhr,
    Prayer.asr,
    Prayer.maghrib,
    Prayer.isha,
  ];

  static PrayerCalcConfig decode(String? s) {
    if (s == null || s.isEmpty) return const PrayerCalcConfig();
    final parts = s.split('|');
    final method = CalculationMethod.values
            .where((m) => m.name == parts[0])
            .firstOrNull ??
        CalculationMethod.egyptian;
    final hanafi = parts.length > 1 && parts[1] == '1';
    final offsets = <Prayer, int>{};
    if (parts.length > 2) {
      final nums = parts[2].split(',');
      for (var i = 0; i < _order.length && i < nums.length; i++) {
        final v = int.tryParse(nums[i]) ?? 0;
        if (v != 0) offsets[_order[i]] = v.clamp(-maxOffset, maxOffset);
      }
    }
    return PrayerCalcConfig(method: method, hanafiAsr: hanafi, offsets: offsets);
  }
}
