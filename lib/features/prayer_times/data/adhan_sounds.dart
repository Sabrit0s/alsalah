import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import '../../../core/i18n/tr.dart';

/// نوع صوت تنبيه الأذان.
enum AdhanSoundKind { system, silent, recording }

/// صوت من content/adhan/sounds.json.
class AdhanSound {
  const AdhanSound({
    required this.id,
    required this.name,
    required this.kind,
    this.file,
    this.fajrFile,
    this.muezzin,
    this.source,
    this.license,
    this.changes,
  });

  final String id;
  final String name;
  final AdhanSoundKind kind;

  /// اسم الملف من غير امتداد (للتسجيلات بس): `res/raw/FILE.mp3` و `FILE.caf`.
  final String? file;

  /// نسخة أذان الفجر (فيها "الصلاة خير من النوم")، لو موجودة.
  final String? fajrFile;
  final String? muezzin;
  final String? source;
  final String? license;

  /// التعديلات اللي اتعملت على التسجيل الأصلي (بتطلبها رخص CC BY).
  final String? changes;

  factory AdhanSound.fromJson(Map<String, dynamic> j) => AdhanSound(
        id: j['id'] as String,
        name: j['name'] as String,
        kind: AdhanSoundKind.values.byName(j['kind'] as String),
        file: j['file'] as String?,
        fajrFile: j['fajr_file'] as String?,
        muezzin: j['muezzin'] as String?,
        source: j['source'] as String?,
        license: j['license'] as String?,
        changes: j['changes'] as String?,
      );

  static AdhanSound get fallback => AdhanSound(
    id: 'default',
    name: tr('صوت الإشعار العادي'),
    kind: AdhanSoundKind.system,
  );
}

List<AdhanSound> parseAdhanSounds(String raw) {
  final j = jsonDecode(raw) as Map<String, dynamic>;
  return [
    for (final s in j['sounds'] as List)
      AdhanSound.fromJson(s as Map<String, dynamic>),
  ];
}

class AdhanSoundsRepository {
  AdhanSoundsRepository._();

  static Future<List<AdhanSound>>? _future;

  static Future<List<AdhanSound>> load() => _future ??= () async {
        try {
          return parseAdhanSounds(
            await rootBundle.loadString('content/adhan/sounds.json'),
          );
        } catch (_) {
          return [AdhanSound.fallback];
        }
      }();

  static Future<AdhanSound> byId(String id) async {
    final all = await load();
    return all.firstWhere((s) => s.id == id, orElse: () => AdhanSound.fallback);
  }
}
