import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../../../core/settings/settings_service.dart';
import '../../../core/utils/time_format.dart';
import '../../hijri/domain/hijri_date.dart';
import '../../prayer_times/domain/prayer_times_service.dart';

/// بيبعت مواعيد الصلاة لويدجت الشاشة الرئيسية (أندرويد).
/// بنبعت 3 أيام قدام، والويدجت بيختار الصلاة الجاية لوحده ويتحدث بعد معادها.
class HomeWidgetService {
  HomeWidgetService._();

  static const String androidProvider = 'com.ahmedsabry.alsalah.PrayerWidgetProvider';
  static const int daysAhead = 3;

  /// "وقت|اسم|الساعة" مفصولين بـ ";" (الوقت بالملّي ثانية).
  static String encodePrayers(PrayerTimesService service, DateTime from) {
    final today = DateTime(from.year, from.month, from.day);
    final items = <String>[];
    for (var d = 0; d < daysAhead; d++) {
      final t = service.timesFor(today.add(Duration(days: d)));
      for (final p in PrayerTimesService.obligatory) {
        final time = t.timeForPrayer(p)!;
        items.add('${time.millisecondsSinceEpoch}|${prayerNameAr(p)}|${formatTime(time)}');
      }
    }
    return items.join(';');
  }

  static Future<void> update({DateTime? now}) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final s = SettingsService.instance;
    final t = now ?? DateTime.now();
    try {
      final prayers = s.hasLocation
          ? encodePrayers(PrayerTimesService(s.latitude!, s.longitude!), t)
          : '';
      await HomeWidget.saveWidgetData<String>('prayers', prayers);
      await HomeWidget.saveWidgetData<String>('city', s.cityName ?? '');
      await HomeWidget.saveWidgetData<String>(
        'hijri',
        formatHijri(hijriFromGregorian(t, adjust: s.hijriAdjust)),
      );
      await HomeWidget.updateWidget(qualifiedAndroidName: androidProvider);
    } catch (e) {
      debugPrint('Home widget update failed: $e');
    }
  }
}
