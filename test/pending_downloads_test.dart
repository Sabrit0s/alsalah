import 'package:alsalah/core/settings/settings_service.dart';
import 'package:alsalah/features/audio/data/download_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('التحميل المتقطّع بيتحفظ ويتقري صح', () {
    expect(encodePendingJob('husary', 2), 'husary|2');
    expect(encodePendingJob('husary', null), 'husary|0');
    expect(decodePendingJob('husary|2'), ('husary', 2));
    expect(decodePendingJob('husary|0'), ('husary', null));
    expect(decodePendingJob('abdulbasit_mujawwad|114'), ('abdulbasit_mujawwad', 114));
    expect(decodePendingJob('x|115'), isNull);
    expect(decodePendingJob('|2'), isNull);
    expect(decodePendingJob('bad'), isNull);
  });

  test('القايمة بتتحفظ في الإعدادات', () async {
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
    final s = SettingsService.instance;
    expect(s.pendingDownloads, isEmpty);
    await s.setPendingDownloads(['husary|2', 'yasser|0']);
    expect(s.pendingDownloads, ['husary|2', 'yasser|0']);
  });
}
