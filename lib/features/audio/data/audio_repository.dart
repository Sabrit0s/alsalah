import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import '../domain/audio_models.dart';

/// القراء، وبصمات ملفاتهم، ومكان تخزين التلاوات على الموبايل.
///
/// هيكل التخزين:
///   `app_support/audio/{reciter}/{sura}/{aya}.mp3`
///   مثال: audio/husary/002/255.mp3
class AudioRepository {
  AudioRepository._();

  static List<Reciter>? _reciters;
  static final Map<String, Future<ReciterManifest>> _manifests = {};
  static Directory? _root;

  static Future<List<Reciter>> reciters() async {
    if (_reciters != null) return _reciters!;
    final raw = await rootBundle.loadString('content/audio/reciters.json');
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return _reciters = (j['reciters'] as List)
        .map((e) => Reciter.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<Reciter> reciter(String id) async {
    final all = await reciters();
    return all.firstWhere((r) => r.id == id, orElse: () => all.first);
  }

  static Future<ReciterManifest> manifest(String reciterId) {
    return _manifests[reciterId] ??= () async {
      final raw = await rootBundle.loadString('content/audio/$reciterId.json');
      return compute(_parseManifest, raw);
    }();
  }

  static Future<Directory> root() async {
    if (_root != null) return _root!;
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/audio');
    await dir.create(recursive: true);
    return _root = dir;
  }

  static Future<File> fileFor(String reciterId, int sura, int aya) async {
    final r = await root();
    final s = sura.toString().padLeft(3, '0');
    final a = aya.toString().padLeft(3, '0');
    return File('${r.path}/$reciterId/$s/$a.mp3');
  }

  /// فحص سريع: الملف موجود وحجمه مطابق للبصمة المسجّلة.
  /// (التأكد الكامل بالـ SHA-256 بيحصل وقت التحميل، وفي "فحص الملفات".)
  static Future<bool> isReady(
    ReciterManifest m,
    int sura,
    int aya,
  ) async {
    final info = m.file(sura, aya);
    if (info == null) return false;
    final f = await fileFor(m.id, sura, aya);
    return await f.exists() && await f.length() == info.size;
  }

  /// عدد الآيات الجاهزة من سورة. (لشيخ ملفاته سور: السورة كلها أو صفر.)
  static Future<int> readyCount(ReciterManifest m, int sura, int ayaCount) async {
    if (m.perSurah) return await isReady(m, sura, 0) ? ayaCount : 0;
    var n = 0;
    for (var a = 1; a <= ayaCount; a++) {
      if (await isReady(m, sura, a)) n++;
    }
    return n;
  }

  /// عدد الآيات الجاهزة في كل سورة، بقراءة فولدر القارئ مرة واحدة
  /// (أسرع من [readyCount] لـ 114 سورة).
  /// [ayaCounts] لازمة لشيخ ملفاته سور: السورة الجاهزة بتتعد بعدد آياتها.
  static Future<List<int>> readyCountsBySura(
    ReciterManifest m,
    int suraCount, {
    List<int>? ayaCounts,
  }) async {
    final counts = List<int>.filled(suraCount, 0);
    final r = await root();
    final dir = Directory('${r.path}/${m.id}');
    if (!await dir.exists()) return counts;
    await for (final e in dir.list(recursive: true)) {
      if (e is! File || !e.path.endsWith('.mp3')) continue;
      final parts = e.path.split('/');
      final s = int.tryParse(parts[parts.length - 2]);
      final a = int.tryParse(parts.last.replaceAll('.mp3', ''));
      if (s == null || a == null || s < 1 || s > suraCount) continue;
      final info = m.file(s, a);
      if (info == null || await e.length() != info.size) continue;
      if (m.perSurah) {
        counts[s - 1] = ayaCounts != null && s <= ayaCounts.length ? ayaCounts[s - 1] : 1;
      } else {
        counts[s - 1]++;
      }
    }
    return counts;
  }

  /// حذف تلاوة سورة واحدة لقارئ.
  static Future<void> deleteSura(String reciterId, int sura) async {
    final r = await root();
    final dir = Directory(
      '${r.path}/$reciterId/${sura.toString().padLeft(3, '0')}',
    );
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  /// المساحة المستخدمة لقارئ.
  static Future<int> usedBytes(String reciterId) async {
    final r = await root();
    final dir = Directory('${r.path}/$reciterId');
    if (!await dir.exists()) return 0;
    var total = 0;
    await for (final e in dir.list(recursive: true)) {
      if (e is File && e.path.endsWith('.mp3')) total += await e.length();
    }
    return total;
  }

  static Future<void> deleteReciter(String reciterId) async {
    final r = await root();
    final dir = Directory('${r.path}/$reciterId');
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  /// SHA-256 لملف.
  static Future<String> sha256Of(File f) async {
    final digest = await sha256.bind(f.openRead()).first;
    return digest.toString();
  }

  /// فحص كامل لكل ملفات القارئ بالبصمة. بيمسح أي ملف تالف ويرجع عددهم.
  static Future<int> verifyAll(
    ReciterManifest m, {
    void Function(int done, int total)? onProgress,
  }) async {
    final r = await root();
    final dir = Directory('${r.path}/${m.id}');
    if (!await dir.exists()) return 0;
    final files = await dir
        .list(recursive: true)
        .where((e) => e is File && e.path.endsWith('.mp3'))
        .cast<File>()
        .toList();
    var bad = 0;
    for (var i = 0; i < files.length; i++) {
      final f = files[i];
      final parts = f.path.split('/');
      final key = '${parts[parts.length - 2]}${parts.last.replaceAll('.mp3', '')}';
      final info = m.files[key];
      if (info == null || await sha256Of(f) != info.sha256) {
        await f.delete();
        bad++;
      }
      onProgress?.call(i + 1, files.length);
    }
    return bad;
  }
}

ReciterManifest _parseManifest(String raw) =>
    ReciterManifest.fromJson(jsonDecode(raw) as Map<String, dynamic>);
