import '../../../core/i18n/tr.dart';
/// قارئ.
class Reciter {
  const Reciter({
    required this.id,
    required this.name,
    required this.style,
    required this.kbps,
    this.perSurah = false,
  });

  final String id;
  final String name;
  final String style;
  final int kbps;

  /// ملفاته سورة كاملة (من mp3quran.net) مش آية بآية: التلاوة بتشتغل متصلة،
  /// بس من غير متابعة الآية وتكرارها ووضع الحفظ.
  final bool perSurah;

  factory Reciter.fromJson(Map<String, dynamic> j) => Reciter(
        id: j['id'] as String,
        name: j['name'] as String,
        style: j['style'] as String? ?? '',
        kbps: (j['kbps'] as num?)?.toInt() ?? 64,
        perSurah: j['type'] == 'surah',
      );
}

/// بيانات ملف آية واحدة: الحجم والبصمة (SHA-256).
class AyaFile {
  const AyaFile(this.size, this.sha256);
  final int size;
  final String sha256;
}

/// قائمة ملفات القارئ وبصماتها (متولّدة على GitHub Actions من EveryAyah
/// أو mp3quran.net).
class ReciterManifest {
  const ReciterManifest({
    required this.id,
    required this.baseUrl,
    required this.totalBytes,
    required this.files,
    this.perSurah = false,
  });

  final String id;
  final String baseUrl;
  final int totalBytes;

  /// ملف لكل سورة. الملف بيتسجّل كأنه "آية 0" من السورة، فالتحميل والفحص
  /// والتخزين بيمشوا بنفس الطريقة: audio/{reciter}/{sura}/000.mp3
  final bool perSurah;

  /// المفتاح: "SSSAAA" زي "002255". (ملف السورة: "002000")
  final Map<String, AyaFile> files;

  static String key(int sura, int aya) =>
      '${sura.toString().padLeft(3, '0')}${aya.toString().padLeft(3, '0')}';

  AyaFile? file(int sura, int aya) => files[key(sura, aya)];

  String url(int sura, int aya) => perSurah
      ? '$baseUrl${sura.toString().padLeft(3, '0')}.mp3'
      : '$baseUrl${key(sura, aya)}.mp3';

  /// أرقام الملفات اللي بتكوّن سورة: الآيات كلها، أو [0] لو ملف السورة واحد.
  List<int> units(int ayaCount) =>
      perSurah ? const [0] : [for (var a = 1; a <= ayaCount; a++) a];

  /// حجم سورة كاملة بالبايت.
  int suraBytes(int sura, int ayaCount) {
    var total = 0;
    for (final a in units(ayaCount)) {
      total += file(sura, a)?.size ?? 0;
    }
    return total;
  }

  factory ReciterManifest.fromJson(Map<String, dynamic> j) {
    final raw = j['files'] as Map<String, dynamic>;
    final perSurah = j['type'] == 'surah';
    return ReciterManifest(
      id: j['id'] as String,
      baseUrl: j['base_url'] as String,
      totalBytes: (j['total_bytes'] as num).toInt(),
      perSurah: perSurah,
      files: {
        for (final e in raw.entries)
          (perSurah ? '${e.key}000' : e.key): AyaFile(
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
