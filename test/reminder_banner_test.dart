import 'package:alsalah/core/notifications/notification_service.dart';
import 'package:alsalah/core/settings/settings_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('الشريط شغال افتراضيًا', () async {
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    expect(SettingsService.instance.reminderBanner, isTrue);
  });

  test('الشريط: قناة بأولوية عالية واسم مختلف، والعادي زي ما هو', () {
    final on = NotificationService.reminderChannel(
      id: 'ayah_reminders', name: 'تذكير بآية', description: 'd', banner: true, bigText: 'نص',
    );
    expect(on.channelId, 'ayah_reminders_banner');
    expect(on.importance, Importance.high);
    expect(on.priority, Priority.high);
    expect(on.visibility, NotificationVisibility.public);
    expect(on.styleInformation, isA<BigTextStyleInformation>());

    final off = NotificationService.reminderChannel(
      id: 'ayah_reminders', name: 'تذكير بآية', description: 'd', banner: false,
    );
    expect(off.channelId, 'ayah_reminders');
    expect(off.importance, Importance.defaultImportance);
  });
}
