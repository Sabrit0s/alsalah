import 'package:alsalah/core/settings/settings_service.dart';
import 'package:alsalah/features/backup/data/backup_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('النسخة الاحتياطية: كل الأنواع بترجع زي ما هي', () async {
    SharedPreferences.setMockInitialValues({
      'user_name': 'أحمد',
      'notif_prayer': true,
      'notif_pre_adhan_minutes': 10,
      'location_lat': 30.04,
      'quran_bookmarks': ['2:255', '18:10'],
    });
    await SettingsService.init();
    final s = SettingsService.instance;
    final raw = BackupService.encode(s.exportAll(), DateTime(2026, 12, 21));
    final prefs = BackupService.decode(raw)!;
    expect(prefs.length, 5);

    final p = await SharedPreferences.getInstance();
    await p.clear();
    final n = await s.importAll(prefs);
    expect(n, 5);
    expect(p.getString('user_name'), 'أحمد');
    expect(p.getBool('notif_prayer'), true);
    expect(p.getInt('notif_pre_adhan_minutes'), 10);
    expect(p.getDouble('location_lat'), 30.04);
    expect(p.getStringList('quran_bookmarks'), ['2:255', '18:10']);
  });

  test('ملف مش نسخة احتياطية بيترفض', () {
    expect(BackupService.decode('{"a":1}'), isNull);
    expect(BackupService.decode('not json'), isNull);
    expect(BackupService.decode('{"kind":"alsalah-backup","version":99,"prefs":{}}'), isNull);
    expect(BackupService.fileName(DateTime(2026, 1, 5)), 'alsalah-backup-2026-01-05.json');
  });
}
