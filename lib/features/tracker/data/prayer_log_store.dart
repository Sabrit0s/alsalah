import 'package:flutter/foundation.dart';

import '../../../core/settings/settings_service.dart';
import '../domain/prayer_log.dart';

/// سجل الصلوات، محفوظ على الموبايل بس.
class PrayerLogStore extends ChangeNotifier {
  PrayerLogStore._();
  static final PrayerLogStore instance = PrayerLogStore._();

  PrayerLog? _log;
  PrayerLog get log => _log ??= PrayerLog.decode(SettingsService.instance.prayerLogJson);

  /// بعد استرجاع نسخة احتياطية: نقرا السجل من جديد.
  void reload() {
    _log = null;
    notifyListeners();
  }

  Future<void> set(DateTime day, int prayer, PrayerMark m) async {
    log
      ..setMark(day, prayer, m)
      ..prune(DateTime.now());
    notifyListeners();
    await SettingsService.instance.setPrayerLogJson(log.encode());
  }
}
