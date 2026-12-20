import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import '../../../core/i18n/tr.dart';

/// بيخلّي التحميل شغال لما التطبيق يتقفل من الشاشة أو يروح في الخلفية
/// (أندرويد بس): إشعار ثابت "جاري التحميل" بيمنع النظام يوقف التطبيق.
///
/// لو المستخدم شال التطبيق من قايمة التطبيقات المفتوحة، الخدمة بتقف معاه،
/// والتحميل بيكمّل لوحده أول ما التطبيق يتفتح تاني ([DownloadManager.resumePending]).
class DownloadKeepAlive {
  DownloadKeepAlive._();

  static bool _initialized = false;
  static bool _running = false;
  static DateTime _lastUpdate = DateTime(0);

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static void _init() {
    if (_initialized) return;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'audio_downloads',
        channelName: tr('تحميل التلاوات'),
        channelDescription: tr('بيظهر وقت تحميل التلاوة عشان التحميل يكمّل'),
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        allowWakeLock: true,
        allowWifiLock: true,
        allowAutoRestart: false,
        stopWithTask: true,
      ),
    );
    _initialized = true;
  }

  /// يشغّل الإشعار الثابت أو يحدّث نصه.
  static Future<void> show(String text, {bool force = false}) async {
    if (!_supported) return;
    try {
      _init();
      if (!_running) {
        await FlutterForegroundTask.startService(
          serviceTypes: const [ForegroundServiceTypes.dataSync],
          notificationTitle: tr('جاري تحميل التلاوة'),
          notificationText: text,
        );
        _running = true;
        _lastUpdate = DateTime.now();
        return;
      }
      if (!force && DateTime.now().difference(_lastUpdate).inSeconds < 2) return;
      _lastUpdate = DateTime.now();
      await FlutterForegroundTask.updateService(notificationText: text);
    } catch (e) {
      // لو الخدمة ما اشتغلتش، التحميل بيكمّل عادي طول ما التطبيق مفتوح.
      debugPrint('Download keep-alive failed: $e');
    }
  }

  static Future<void> hide() async {
    if (!_supported || !_running) return;
    _running = false;
    try {
      await FlutterForegroundTask.stopService();
    } catch (e) {
      debugPrint('Stopping download keep-alive failed: $e');
    }
  }
}
