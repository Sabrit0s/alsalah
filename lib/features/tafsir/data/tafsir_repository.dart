import 'package:flutter/services.dart' show rootBundle;
import '../../../core/i18n/tr.dart';

/// مصدر نص بيتعرض جنب الآية (تفسير أو ترجمة)، منقول حرفيًا من Tanzil.net.
enum TafsirSource {
  muyassar(
    'content/tafsir/ar.muyassar.txt',
    'التفسير الميسر',
    'التفسير الميسر، مجمع الملك فهد لطباعة المصحف الشريف (عن Tanzil.net)',
  ),
  sahih(
    'content/tafsir/en.sahih.txt',
    'الترجمة الإنجليزية',
    'Saheeh International (عن Tanzil.net)',
  );

  const TafsirSource(this.asset, this._title, this._credit);
  final String asset;
  final String _title;
  String get title => tr(_title);
  final String _credit;
  String get credit => tr(_credit);
}

/// بيقرا التفسير والترجمة من ملفات التطبيق (من غير إنترنت)، مرة واحدة.
class TafsirRepository {
  TafsirRepository._();

  static final Map<TafsirSource, Map<int, String>> _cache = {};

  static int _key(int sura, int aya) => sura * 1000 + aya;

  /// بيحوّل ملف Tanzil (سورة|آية|نص) لجدول. السطور اللي بتبدأ بـ # (الترخيص) بتتشال.
  static Map<int, String> parse(String raw) {
    final out = <int, String>{};
    for (final line in raw.split('\n')) {
      if (line.isEmpty || line.startsWith('#')) continue;
      final a = line.indexOf('|');
      final b = a < 0 ? -1 : line.indexOf('|', a + 1);
      if (b < 0) continue;
      final s = int.tryParse(line.substring(0, a));
      final v = int.tryParse(line.substring(a + 1, b));
      if (s == null || v == null) continue;
      out[_key(s, v)] = line.substring(b + 1).trim();
    }
    return out;
  }

  static Future<Map<int, String>> load(TafsirSource source) async {
    final cached = _cache[source];
    if (cached != null) return cached;
    final raw = await rootBundle.loadString(source.asset);
    return _cache[source] = parse(raw);
  }

  static Future<String?> of(TafsirSource source, int sura, int aya) async =>
      (await load(source))[_key(sura, aya)];

  /// بعد التحميل، للعرض جوه build من غير await.
  static String? cached(TafsirSource source, int sura, int aya) =>
      _cache[source]?[_key(sura, aya)];
}
