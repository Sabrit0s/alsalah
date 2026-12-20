import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/notifications/notification_service.dart';
import 'core/settings/settings_service.dart';
import 'core/i18n/tr.dart';

/// الصلاح — صدقة جارية على روح المهندس صلاح سالم منصور.
/// تطوير: م. أحمد محمد صبري
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SettingsService.init();
  await NotificationService.instance.init();
  // التلاوة في الخلفية + التحكم من شاشة القفل.
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.ahmedsabry.alsalah.audio',
    androidNotificationChannelName: tr('تلاوة القرآن'),
    androidNotificationOngoing: true,
  );
  runApp(const AlSalahApp());
}
