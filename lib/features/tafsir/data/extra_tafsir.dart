import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import '../../../core/i18n/tr.dart';
import 'tafsir_repository.dart';

/// تفسير بيتحمّل لما المستخدم يختاره (كبير على إنه يبقى جوه التطبيق).
///
/// النص من quran.com، ومحفوظ في مستودع التطبيق على GitHub كملف مضغوط
/// ببصمة SHA-256 مسجّلة جوه التطبيق، فبيتأكد منه قبل ما يتحفظ.
class ExtraTafsir {
  const ExtraTafsir({
    required this.id,
    required this.title,
    required this.author,
    required this.file,
    required this.bytes,
    required this.sha256,
  });

  final String id;
  final String title;
  final String author;
  final String file;
  final int bytes;
  final String sha256;

  String get credit => trf('{0}، عن quran.com', [tr(author)]);

  factory ExtraTafsir.fromJson(Map<String, dynamic> j) => ExtraTafsir(
        id: j['id'] as String,
        title: j['title'] as String,
        author: j['author'] as String,
        file: j['file'] as String,
        bytes: (j['bytes'] as num).toInt(),
        sha256: j['sha256'] as String,
      );
}

/// نص تفسير آية: لو التفسير بيشرحها مع آيات قبلها، [withAya] رقم أول آية.
class TafsirText {
  const TafsirText(this.text, {this.withAya});
  final String text;
  final int? withAya;
}

class ExtraTafsirRepository {
  ExtraTafsirRepository._();

  static const String baseUrl =
      'https://raw.githubusercontent.com/Sabrit0s/alsalah/main/downloads/tafsir/';

  static List<ExtraTafsir>? _list;
  static String? _loadedId;
  static Map<int, String> _loaded = const {};

  static Future<List<ExtraTafsir>> list() async {
    if (_list != null) return _list!;
    final raw = await rootBundle.loadString('content/tafsir/downloads.json');
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return _list = [
      for (final e in j['tafsirs'] as List) ExtraTafsir.fromJson(e as Map<String, dynamic>),
    ];
  }

  static Future<File> _fileFor(String id) async {
    final base = await getApplicationSupportDirectory();
    return File('${base.path}/tafsir/$id.txt');
  }

  static Future<bool> isDownloaded(String id) async => (await _fileFor(id)).exists();

  static Future<void> delete(String id) async {
    final f = await _fileFor(id);
    if (await f.exists()) await f.delete();
    if (_loadedId == id) {
      _loadedId = null;
      _loaded = const {};
    }
  }

  /// بيحمّل التفسير ويتأكد من بصمته ويفكّ ضغطه.
  static Future<void> download(
    ExtraTafsir t, {
    void Function(double progress)? onProgress,
    CancelToken? cancel,
  }) async {
    final target = await _fileFor(t.id);
    await target.parent.create(recursive: true);
    final part = File('${target.path}.gz.part');
    final dio = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 60),
      headers: {'User-Agent': 'AlSalah-App'},
    ));
    await dio.download(
      '$baseUrl${t.file}',
      part.path,
      cancelToken: cancel,
      onReceiveProgress: (got, _) => onProgress?.call(t.bytes == 0 ? 0 : got / t.bytes),
    );
    final data = await part.readAsBytes();
    await part.delete();
    if (sha256.convert(data).toString() != t.sha256) {
      throw Exception(tr('ملف التفسير مش مطابق للبصمة المسجّلة، فاتحذف للأمان. جرّب تاني.'));
    }
    await target.writeAsBytes(gzip.decode(data), flush: true);
  }

  /// بيفتح تفسير واحد بس في الذاكرة في المرة (التفاسير دي كبيرة).
  static Future<Map<int, String>> load(String id) async {
    if (_loadedId == id) return _loaded;
    final raw = await (await _fileFor(id)).readAsString();
    _loaded = await compute(TafsirRepository.parse, raw);
    _loadedId = id;
    return _loaded;
  }

  static Future<TafsirText?> of(String id, int sura, int aya) async {
    final m = await load(id);
    return resolve(m, sura, aya);
  }

  /// "@5" معناها: الآية دي متفسّرة مع آية 5.
  static TafsirText? resolve(Map<int, String> m, int sura, int aya) {
    var t = m[sura * 1000 + aya];
    if (t == null || t.isEmpty) return null;
    int? withAya;
    if (t.startsWith('@')) {
      withAya = int.tryParse(t.substring(1));
      if (withAya == null) return null;
      t = m[sura * 1000 + withAya];
      if (t == null || t.isEmpty) return null;
    }
    return TafsirText(t.replaceAll(r'\n', '\n'), withAya: withAya);
  }
}
