import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:workmanager/workmanager.dart';

import '../notifications/notification_service.dart';
import '../settings/settings_service.dart';

/// إعادة جدولة الأذان والتذكيرات في الخلفية مرتين في اليوم (أندرويد).
///
/// الإشعارات بتتجدول كام يوم قدام بس، فلو المستخدم ما فتحش التطبيق أيام،
/// المهمة دي بتجدول اللي بعدهم من غير ما يفتحه.
class BackgroundRefresh {
  BackgroundRefresh._();

  static const String taskName = 'reschedule_notifications';

  static Future<void> init() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Workmanager().initialize(backgroundRefreshDispatcher);
      await Workmanager().registerPeriodicTask(
        taskName,
        taskName,
        frequency: const Duration(hours: 12),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } catch (e) {
      debugPrint('Background refresh setup failed: $e');
    }
  }
}

@pragma('vm:entry-point')
void backgroundRefreshDispatcher() {
  Workmanager().executeTask((task, _) async {
    try {
      WidgetsFlutterBinding.ensureInitialized();
      await SettingsService.init();
      await NotificationService.instance.rescheduleAll();
      return true;
    } catch (e) {
      debugPrint('Background reschedule failed: $e');
      return false;
    }
  });
}
