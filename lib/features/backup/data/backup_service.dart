import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/notifications/notification_service.dart';
import '../../../core/settings/settings_service.dart';
import '../../audio/data/playlist_store.dart';
import '../../tracker/data/prayer_log_store.dart';

/// النسخة الاحتياطية: ملف JSON فيه كل بيانات المستخدم (العلامات، الختمة،
/// سجل الصلوات، قوايم التشغيل، الإعدادات). الملف بيتعمل على الموبايل،
/// والمستخدم هو اللي يختار يحفظه فين (Drive، واتساب، الملفات…). التلاوات
/// المتحمّلة مش جوه الملف لأنها كبيرة وبتتحمّل تاني.
class BackupService {
  BackupService._();

  static const String kind = 'alsalah-backup';
  static const int version = 1;

  static String encode(Map<String, Object> prefs, DateTime at) => const JsonEncoder.withIndent(' ').convert({
        'kind': kind,
        'version': version,
        'created': at.toIso8601String(),
        'prefs': prefs,
      });

  /// بيرجع الإعدادات من الملف، أو null لو الملف مش نسخة احتياطية من الصلاح.
  static Map<String, dynamic>? decode(String raw) {
    try {
      final j = jsonDecode(raw);
      if (j is! Map<String, dynamic> || j['kind'] != kind) return null;
      if ((j['version'] as num?)?.toInt() case final v? when v > version) return null;
      final p = j['prefs'];
      return p is Map<String, dynamic> ? p : null;
    } catch (_) {
      return null;
    }
  }

  static String fileName(DateTime at) =>
      'alsalah-backup-${at.year}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}.json';

  /// بيعمل الملف ويفتح المشاركة عشان المستخدم يحفظه في المكان اللي يختاره.
  static Future<void> export() async {
    final now = DateTime.now();
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/${fileName(now)}');
    await f.writeAsString(encode(SettingsService.instance.exportAll(), now));
    await SharePlus.instance.share(ShareParams(
      files: [XFile(f.path, mimeType: 'application/json')],
    ));
  }

  /// بيختار ملف ويرجّع منه. بيرجع عدد الإعدادات اللي رجعت، أو null لو
  /// المستخدم لغى، أو -1 لو الملف مش نسخة احتياطية سليمة.
  static Future<int?> import() async {
    final picked = await FilePicker.pickFile();
    if (picked == null) return null;
    final raw = utf8.decode(await picked.readAsBytes(), allowMalformed: true);
    final prefs = decode(raw);
    if (prefs == null) return -1;
    final n = await SettingsService.instance.importAll(prefs);
    PrayerLogStore.instance.reload();
    PlaylistStore.instance.reload();
    await NotificationService.instance.rescheduleAll();
    return n;
  }
}
