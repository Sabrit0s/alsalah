import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/notifications/notification_service.dart';
import 'core/settings/settings_service.dart';

/// الصلاح — صدقة جارية على روح المهندس صلاح سالم منصور.
/// تطوير: م. أحمد محمد صبري
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SettingsService.init();
  await NotificationService.instance.init();
  runApp(const AlSalahApp());
}
