import 'dart:async';

import 'package:audio_service/audio_service.dart' show AudioService;
import 'package:home_widget/home_widget.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/background/background_refresh.dart';
import 'core/notifications/notification_service.dart';
import 'core/settings/settings_service.dart';
import 'core/i18n/tr.dart';
import 'features/audio/data/recitation_widget.dart';
import 'features/audio/presentation/player_launcher.dart';
import 'features/home/data/app_links.dart';
import 'features/home/data/app_shortcuts.dart';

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
    // أيقونة التطبيق البيضا في شريط الإشعارات، ولون التطبيق في شاشة القفل.
    androidNotificationIcon: 'drawable/ic_stat_notify',
    notificationColor: const Color(0xFF0F3D2E),
    preloadArtwork: true,
  );
  // الضغط على إشعار التلاوة أو ويدجت التلاوة بيفتح شاشة التلاوة.
  AudioService.notificationClicked.listen((clicked) {
    if (clicked) PlayerLauncher.request();
  });
  // الضغط على أي ويدجت: التلاوة بتفتح شاشتها، والباقي بيفتح الشاشة اللي بيشاور عليها.
  HomeWidget.launches<Uri>((uri) => uri).listen(
    (uri) {
      if (uri.host == 'player') {
        PlayerLauncher.request();
      } else if (payloadForLink(uri) case final payload?) {
        NotificationService.instance.openPayload(payload);
      }
    },
    onError: (_) {},
  );
  RecitationWidget.init();
  unawaited(BackgroundRefresh.init());
  unawaited(AppShortcuts.init());
  runApp(const AlSalahApp());
}
