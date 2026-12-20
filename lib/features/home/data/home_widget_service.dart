import 'package:flutter/foundation.dart';
import '../../../core/i18n/tr.dart';
import 'package:home_widget/home_widget.dart';

import '../../../core/settings/settings_service.dart';
import '../../../core/utils/time_format.dart';
import '../../hijri/domain/hijri_date.dart';
import '../../prayer_times/domain/prayer_times_service.dart';
import '../../quran/data/quran_repository.dart';
import '../../quran/data/selected_ayat_repository.dart';
import 'widget_feed.dart';

/// بيبعت مواعيد الصلاة لويدجت الشاشة الرئيسية (أندرويد و iOS).
/// بنبعت 3 أيام قدام، والويدجت بيختار الصلاة الجاية لوحده ويتحدث بعد معادها.
class HomeWidgetService {
  HomeWidgetService._();

  static const String androidProvider =
      'com.ahmedsabry.alsalah.PrayerWidgetProvider';
  static const String ayahDhikrProvider =
      'com.ahmedsabry.alsalah.AyahDhikrWidgetProvider';
  static const String shortcutsProvider =
      'com.ahmedsabry.alsalah.ShortcutsWidgetProvider';

  /// اسم الويدجت والـ App Group على iOS (لازم يطابقوا مشروع Xcode).
  static const String iOSName = 'PrayerWidget';
  static const String appGroup = 'group.com.ahmedsabry.alsalah';
  static const int daysAhead = 3;

  /// "وقت|اسم|الساعة" مفصولين بـ ";" (الوقت بالملّي ثانية).
  static String encodePrayers(PrayerTimesService service, DateTime from) {
    final today = DateTime(from.year, from.month, from.day);
    final items = <String>[];
    for (var d = 0; d < daysAhead; d++) {
      final t = service.timesFor(today.add(Duration(days: d)));
      for (final p in PrayerTimesService.obligatory) {
        final time = t.timeForPrayer(p)!;
        items.add(
          '${time.millisecondsSinceEpoch}|${prayerNameAr(p)}|${formatTime(time)}',
        );
      }
    }
    return items.join(';');
  }

  /// التاريخ الهجري لكل يوم من الأيام دي: "بداية اليوم|التاريخ" مفصولين بـ ";"،
  /// عشان ويدجت iOS يقلب التاريخ بعد نص الليل من غير ما التطبيق يتفتح.
  static String encodeHijriDays(DateTime from, int adjust) {
    final today = DateTime(from.year, from.month, from.day);
    return [
      for (var d = 0; d < daysAhead; d++)
        () {
          final day = today.add(Duration(days: d));
          return '${day.millisecondsSinceEpoch}|${formatHijri(hijriFromGregorian(day, adjust: adjust))}';
        }(),
    ].join(';');
  }

  static Future<void> update({DateTime? now}) async {
    if (kIsWeb) return;
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    if (!ios && defaultTargetPlatform != TargetPlatform.android) return;
    final s = SettingsService.instance;
    final t = now ?? DateTime.now();
    try {
      if (ios) await HomeWidget.setAppGroupId(appGroup);
      final prayers = s.hasLocation
          ? encodePrayers(PrayerTimesService(s.latitude!, s.longitude!), t)
          : '';
      await HomeWidget.saveWidgetData<String>('prayers', prayers);
      await HomeWidget.saveWidgetData<String>('city', s.cityName == null ? '' : tr(s.cityName!));
      await HomeWidget.saveWidgetData<String>(
        'hijri',
        formatHijri(hijriFromGregorian(t, adjust: s.hijriAdjust)),
      );
      await HomeWidget.saveWidgetData<String>(
        'hijri_days',
        encodeHijriDays(t, s.hijriAdjust),
      );
      await HomeWidget.saveWidgetData<String>(
        'countdown_format',
        trf('باقي {0}', ['%s']),
      );
      await HomeWidget.updateWidget(
        qualifiedAndroidName: androidProvider,
        iOSName: iOSName,
      );
    } catch (e) {
      debugPrint('Home widget update failed: $e');
    }
    if (!ios) {
      await _updateAyahDhikr(t);
      await _updateShortcuts();
    }
  }

  /// ويدجت "آية وذكر" (أندرويد).
  static Future<void> _updateAyahDhikr(DateTime t) async {
    final s = SettingsService.instance;
    try {
      final data = await QuranRepository.load();
      final ayat = await SelectedAyatRepository.load();
      final phrases = s.dhikrPhrases;
      await HomeWidget.saveWidgetData<String>(
        'aw_ayat',
        WidgetFeed.encode(WidgetFeed.ayahRows(
          now: t,
          days: daysAhead,
          data: data,
          ayat: ayat,
          everyMinutes: s.ayahReminderMinutes,
        )),
      );
      await HomeWidget.saveWidgetData<String>(
        'aw_dhikr',
        WidgetFeed.encode(WidgetFeed.dhikrRows(
          now: t,
          days: daysAhead,
          everyMinutes: s.dhikrReminderMinutes,
          phrases: phrases,
        )),
      );
      await HomeWidget.saveWidgetData<String>(
        'aw_phrases',
        WidgetFeed.encode(WidgetFeed.phraseRows(phrases)),
      );
      await HomeWidget.saveWidgetData<String>('aw_dhikr_title', tr('اذكر الله'));
      await HomeWidget.saveWidgetData<String>('aw_more', tr('ذكر تاني'));
      await HomeWidget.saveWidgetData<String>(
        'aw_empty',
        tr('افتح التطبيق مرة عشان الآيات تظهر هنا'),
      );
      await HomeWidget.updateWidget(qualifiedAndroidName: ayahDhikrProvider);
    } catch (e) {
      debugPrint('Ayah widget update failed: $e');
    }
  }

  /// ويدجت الاختصارات (أندرويد): الأسماء بلغة التطبيق.
  static Future<void> _updateShortcuts() async {
    try {
      for (final (key, label) in [
        ('sc_quran', 'المصحف'),
        ('sc_listen', 'التلاوة'),
        ('sc_adhkar', 'الأذكار'),
        ('sc_qibla', 'القبلة'),
      ]) {
        await HomeWidget.saveWidgetData<String>(key, tr(label));
      }
      await HomeWidget.updateWidget(qualifiedAndroidName: shortcutsProvider);
    } catch (e) {
      debugPrint('Shortcuts widget update failed: $e');
    }
  }
}
