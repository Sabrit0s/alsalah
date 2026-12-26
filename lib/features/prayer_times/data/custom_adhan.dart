import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/settings/settings_service.dart';

/// نتيجة اختيار ملف أذان من الموبايل.
enum CustomAdhanPick { saved, cancelled, notAudio, tooBig, failed }

/// ملف أذان يختاره المستخدم من موبايله (أي صوت يحبه)، وبيتنسخ جوه ملفات
/// التطبيق علشان يفضل شغال حتى لو الملف الأصلي اتمسح أو اتنقل.
/// بيشتغل في الأذان الكامل على أندرويد بس، لأن إشعارات iOS لازم صوتها يبقى جوه التطبيق.
class CustomAdhan {
  CustomAdhan._();

  static const id = 'custom';
  static const maxBytes = 30 * 1024 * 1024;
  static const extensions = {'mp3', 'm4a', 'aac', 'ogg', 'oga', 'opus', 'wav', 'flac', 'amr', '3gp', 'mp4'};

  static bool isAudioName(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0) return false;
    return extensions.contains(name.substring(dot + 1).toLowerCase());
  }

  /// مسار الملف لو لسه موجود.
  static String? existing({bool fajr = false}) {
    final s = SettingsService.instance;
    final p = fajr ? s.customFajrPath : s.customAdhanPath;
    if (p == null || !File(p).existsSync()) return null;
    return p;
  }

  static Future<CustomAdhanPick> pick({bool fajr = false}) async {
    try {
      final f = await FilePicker.pickFile(type: FileType.audio);
      if (f == null) return CustomAdhanPick.cancelled;
      if (!isAudioName(f.name)) return CustomAdhanPick.notAudio;
      final len = await f.length();
      if (len != null && len > maxBytes) return CustomAdhanPick.tooBig;
      final bytes = await f.readAsBytes();
      if (bytes.length > maxBytes) return CustomAdhanPick.tooBig;
      final dir = Directory('${(await getApplicationSupportDirectory()).path}/adhan');
      await dir.create(recursive: true);
      final ext = f.name.substring(f.name.lastIndexOf('.') + 1).toLowerCase();
      // اسم جديد كل مرة، علشان الأذان المتسجّل قبل كده ما يشغّلش نص ملف بيتكتب.
      final out = File('${dir.path}/${fajr ? 'fajr' : 'adhan'}_${DateTime.now().millisecondsSinceEpoch}.$ext');
      await out.writeAsBytes(bytes, flush: true);
      final old = existing(fajr: fajr);
      await SettingsService.instance.setCustomAdhan(fajr: fajr, path: out.path, name: f.name);
      if (old != null && old != out.path) {
        try {
          await File(old).delete();
        } catch (_) {}
      }
      return CustomAdhanPick.saved;
    } catch (_) {
      return CustomAdhanPick.failed;
    }
  }

  static Future<void> remove({bool fajr = false}) async {
    final old = existing(fajr: fajr);
    await SettingsService.instance.setCustomAdhan(fajr: fajr);
    if (old != null) {
      try {
        await File(old).delete();
      } catch (_) {}
    }
  }
}
