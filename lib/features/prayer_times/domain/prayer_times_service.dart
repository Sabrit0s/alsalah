import 'package:adhan/adhan.dart';
import '../../../core/i18n/tr.dart';
import 'prayer_calc_config.dart';

export 'prayer_calc_config.dart';

/// صلاة واحدة بوقتها.
class PrayerSlot {
  const PrayerSlot(this.prayer, this.time);
  final Prayer prayer;
  final DateTime time;

  String get nameAr => prayerNameAr(prayer);
  bool get isObligatory => prayer != Prayer.sunrise && prayer != Prayer.none;
}

String prayerNameAr(Prayer p) => switch (p) {
      Prayer.fajr => tr('الفجر'),
      Prayer.sunrise => tr('الشروق'),
      Prayer.dhuhr => tr('الظهر'),
      Prayer.asr => tr('العصر'),
      Prayer.maghrib => tr('المغرب'),
      Prayer.isha => tr('العشاء'),
      Prayer.none => '',
    };

/// حساب مواقيت الصلاة على الجهاز (بدون إنترنت). الطريقة ومذهب العصر والتعديلات
/// من الإعدادات ([PrayerCalcConfig.active])، والافتراضي الهيئة المصرية العامة للمساحة.
class PrayerTimesService {
  PrayerTimesService(double latitude, double longitude, {PrayerCalcConfig? config})
      : _coordinates = Coordinates(latitude, longitude),
        _params = (config ?? PrayerCalcConfig.active).parameters();

  final Coordinates _coordinates;
  final CalculationParameters _params;

  static const List<Prayer> displayOrder = [
    Prayer.fajr,
    Prayer.sunrise,
    Prayer.dhuhr,
    Prayer.asr,
    Prayer.maghrib,
    Prayer.isha,
  ];

  static const List<Prayer> obligatory = [
    Prayer.fajr,
    Prayer.dhuhr,
    Prayer.asr,
    Prayer.maghrib,
    Prayer.isha,
  ];

  PrayerTimes timesFor(DateTime date) =>
      PrayerTimes(_coordinates, DateComponents.from(date), _params);

  /// مواقيت يوم معيّن بالترتيب (من الفجر للعشاء، مع الشروق).
  List<PrayerSlot> slotsFor(DateTime date) {
    final t = timesFor(date);
    return [
      for (final p in displayOrder) PrayerSlot(p, t.timeForPrayer(p)!),
    ];
  }

  /// الصلاة القادمة (فرض فقط، بدون الشروق). لو العشاء عدّى بيرجع فجر بكرة.
  PrayerSlot nextPrayer([DateTime? from]) {
    final now = from ?? DateTime.now();
    for (final day in [now, now.add(const Duration(days: 1))]) {
      final t = timesFor(day);
      for (final p in obligatory) {
        final time = t.timeForPrayer(p)!;
        if (time.isAfter(now)) return PrayerSlot(p, time);
      }
    }
    // لا يحدث عمليًا.
    final t = timesFor(now.add(const Duration(days: 1)));
    return PrayerSlot(Prayer.fajr, t.fajr);
  }
}
