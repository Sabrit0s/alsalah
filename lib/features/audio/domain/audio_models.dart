import '../../../core/i18n/tr.dart';
/// قارئ.
class Reciter {
  const Reciter({
    required this.id,
    required this.name,
    required this.style,
    required this.kbps,
  });

  final String id;
  final String name;
  final String style;
  final int kbps;

  factory Reciter.fromJson(Map<String, dynamic> j) => Reciter(
        id: j['id'] as String,
        name: j['name'] as String,
        style: j['style'] as String? ?? '',
        kbps: (j['kbps'] as num?)?.toInt() ?? 64,
      );
}

/// بيانات ملف آية واحدة: الحجم والبصمة (SHA-256).
class AyaFile {
  const AyaFile(this.size, this.sha256);
  final int size;
  final String sha256;
}

/// قائمة ملفات القارئ وبصماتها (متولّدة على GitHub Actions من EveryAyah).
class ReciterManifest {
  const ReciterManifest({
    required this.id,
    required this.baseUrl,
    required this.totalBytes,
    required this.files,
  });

  final String id;
  final String baseUrl;
  final int totalBytes;

  /// المفتاح: "SSSAAA" زي "002255".
  final Map<String, AyaFile> files;

  static String key(int sura, int aya) =>
      '${sura.toString().padLeft(3, '0')}${aya.toString().padLeft(3, '0')}';

  AyaFile? file(int sura, int aya) => files[key(sura, aya)];

  String url(int sura, int aya) => '$baseUrl${key(sura, aya)}.mp3';

  /// حجم سورة كاملة بالبايت.
  int suraBytes(int sura, int ayaCount) {
    var total = 0;
    for (var a = 1; a <= ayaCount; a++) {
      total += file(sura, a)?.size ?? 0;
    }
    return total;
  }

  factory ReciterManifest.fromJson(Map<String, dynamic> j) {
    final raw = j['files'] as Map<String, dynamic>;
    return ReciterManifest(
      id: j['id'] as String,
      baseUrl: j['base_url'] as String,
      totalBytes: (j['total_bytes'] as num).toInt(),
      files: {
        for (final e in raw.entries)
          e.key: AyaFile(
            ((e.value as List)[0] as num).toInt(),
            (e.value as List)[1] as String,
          ),
      },
    );
  }
}

/// "12.5 ميجا"
String formatMegabytes(int bytes) {
  final mb = bytes / (1024 * 1024);
  if (mb >= 1024) return trf('{0} جيجا', [(mb / 1024).toStringAsFixed(1)]);
  if (mb >= 10) return trf('{0} ميجا', [mb.toStringAsFixed(0)]);
  return trf('{0} ميجا', [mb.toStringAsFixed(1)]);
}
