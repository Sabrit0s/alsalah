import 'package:adhan/adhan.dart';
import 'package:alsalah/core/settings/settings_service.dart';
import 'package:alsalah/core/theme/app_theme.dart';
import 'package:alsalah/features/prayer_times/domain/prayer_times_service.dart';
import 'package:alsalah/features/prayer_times/presentation/prayer_calc_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final day = DateTime(2026, 12, 20);
  const cairo = (30.0444, 31.2357);

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({
      'location_lat': cairo.$1,
      'location_lng': cairo.$2,
    });
    await SettingsService.init();
  });

  test('الافتراضي الهيئة المصرية والجمهور، زي الحساب القديم', () {
    final now = PrayerTimesService(cairo.$1, cairo.$2).timesFor(day);
    final old = PrayerTimes(
      Coordinates(cairo.$1, cairo.$2),
      DateComponents.from(day),
      CalculationMethod.egyptian.getParameters()..madhab = Madhab.shafi,
    );
    for (final p in PrayerTimesService.displayOrder) {
      expect(now.timeForPrayer(p), old.timeForPrayer(p), reason: '$p');
    }
  });

  test('العصر الحنفي بعد عصر الجمهور، والباقي زي ما هو', () {
    final a = PrayerTimesService(cairo.$1, cairo.$2).timesFor(day);
    final h = PrayerTimesService(cairo.$1, cairo.$2,
            config: const PrayerCalcConfig(hanafiAsr: true))
        .timesFor(day);
    expect(h.asr.isAfter(a.asr), isTrue);
    expect(h.fajr, a.fajr);
    expect(h.maghrib, a.maghrib);
  });

  test('أم القرى: العشاء بعد المغرب بساعة ونص', () {
    final t = PrayerTimesService(cairo.$1, cairo.$2,
            config: const PrayerCalcConfig(method: CalculationMethod.umm_al_qura))
        .timesFor(day);
    expect(t.isha.difference(t.maghrib).inMinutes, 90);
  });

  test('التعديل بالدقايق بيتطبق على الصلاة دي بس', () {
    final a = PrayerTimesService(cairo.$1, cairo.$2).timesFor(day);
    final b = PrayerTimesService(cairo.$1, cairo.$2,
            config: const PrayerCalcConfig(offsets: {Prayer.fajr: 3, Prayer.isha: -2}))
        .timesFor(day);
    expect(b.fajr.difference(a.fajr).inMinutes, 3);
    expect(b.isha.difference(a.isha).inMinutes, -2);
    expect(b.dhuhr, a.dhuhr);
  });

  test('الحفظ والقراية بيرجعوا نفس الإعدادات، والقيم الغلط بتتظبط', () {
    const c = PrayerCalcConfig(
      method: CalculationMethod.karachi,
      hanafiAsr: true,
      offsets: {Prayer.maghrib: 2},
    );
    final back = PrayerCalcConfig.decode(c.encode());
    expect(back.method, CalculationMethod.karachi);
    expect(back.hanafiAsr, isTrue);
    expect(back.offsets, {Prayer.maghrib: 2});
    expect(PrayerCalcConfig.decode('nonsense|1|99').method, CalculationMethod.egyptian);
    expect(PrayerCalcConfig.decode('egyptian|0|99').offsets[Prayer.fajr], 30);
    expect(PrayerCalcConfig.decode(null).isDefault, isTrue);
  });

  testWidgets('الشاشة: الحنفي بيتحفظ وبيغيّر المواقيت اللي التطبيق شغال بيها', (tester) async {
    tester.view.physicalSize = const Size(320, 640) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: const PrayerCalcScreen()));
    await tester.scrollUntilVisible(find.text('الحنفي'), 300);
    await tester.tap(find.text('الحنفي'));
    await tester.pump();
    expect(SettingsService.instance.prayerCalc.hanafiAsr, isTrue);
    expect(PrayerCalcConfig.active.hanafiAsr, isTrue);
    await tester.tap(find.text('الافتراضي'), warnIfMissed: false);
    await tester.pump();
    expect(SettingsService.instance.prayerCalc.isDefault, isTrue);
    await tester.pump(const Duration(seconds: 2));
  });
}
