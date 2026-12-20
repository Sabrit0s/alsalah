import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart' show rootBundle;

import '../domain/quran_models.dart';

/// بيانات المصحف كاملة (محمّلة في الذاكرة).
class QuranData {
  QuranData._(this.suras, this._verses, this.juzStarts, this.pageStarts);

  /// للاختبارات: بناء البيانات من النص مباشرة.
  factory QuranData.fromSources(String text, String meta) {
    final p = parseQuranData((text, meta));
    return QuranData._(p.$1, p.$2, p.$3, p.$4);
  }

  /// 114 سورة.
  final List<Sura> suras;

  /// _verses[sura-1][aya-1] = نص الآية كما هو من Tanzil.
  final List<List<String>> _verses;

  /// بداية كل جزء (30).
  final List<QuranPosition> juzStarts;

  /// بداية كل صفحة في مصحف المدينة (604 صفحة)، من بيانات Tanzil.
  final List<QuranPosition> pageStarts;

  int get pageCount => pageStarts.length;

  static int _cmp(QuranPosition a, QuranPosition b) =>
      a.sura != b.sura ? a.sura - b.sura : a.aya - b.aya;

  /// رقم الصفحة (من 1) لموضع معيّن.
  int pageOf(QuranPosition p) {
    var lo = 0, hi = pageStarts.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (_cmp(pageStarts[mid], p) <= 0) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo + 1;
  }

  /// الآيات اللي في صفحة [page] بالترتيب.
  List<QuranPosition> versesOfPage(int page) {
    final start = pageStarts[page - 1];
    final end = page < pageCount ? pageStarts[page] : null;
    final out = <QuranPosition>[];
    var s = start.sura, a = start.aya;
    while (s <= 114) {
      final p = QuranPosition(s, a);
      if (end != null && _cmp(p, end) >= 0) break;
      out.add(p);
      if (a < sura(s).ayaCount) {
        a++;
      } else {
        s++;
        a = 1;
      }
    }
    return out;
  }

  List<String>? _normalized;

  Sura sura(int index) => suras[index - 1];

  /// نص الآية كما هو بالظبط من الملف.
  String rawVerse(int sura, int aya) => _verses[sura - 1][aya - 1];

  /// نص الآية للعرض: في أول آية من كل سورة (ما عدا الفاتحة والتوبة)
  /// Tanzil بيضيف البسملة في أولها، فبنعرضها كعنوان منفصل فوق السورة.
  /// المقارنة بدون تشكيل، لأن البسملة مكتوبة بأكتر من شكل في الرسم العثماني
  /// (مثلًا "بِّسْمِ" بالشدة في أول سورتي التين والقدر).
  /// النص المخزّن نفسه لا يتغير أبدًا.
  String displayVerse(int sura, int aya) {
    final t = rawVerse(sura, aya);
    if (aya == 1 && showsBasmalaHeader(sura)) {
      final words = t.split(' ');
      if (words.length > 4 &&
          normalizeArabic(words.take(4).join(' ')) == _basmalaNormalized) {
        return words.skip(4).join(' ');
      }
    }
    return t;
  }

  late final String _basmalaNormalized = normalizeArabic(basmala);

  bool showsBasmalaHeader(int sura) => sura != 1 && sura != 9;

  /// البسملة كما هي في نص Tanzil (أول آية في الفاتحة).
  /// بناخدها من النص نفسه بدل ما نكتبها بإيدينا، عشان ترتيب علامات التشكيل
  /// في Unicode يبقى مطابق بالظبط.
  String get basmala => rawVerse(1, 1);

  /// رقم الجزء لموضع معيّن.
  int juzOf(QuranPosition p) {
    var juz = 1;
    for (var i = 0; i < juzStarts.length; i++) {
      final s = juzStarts[i];
      if (p.sura > s.sura || (p.sura == s.sura && p.aya >= s.aya)) {
        juz = i + 1;
      }
    }
    return juz;
  }

  /// بحث بدون تشكيل.
  List<QuranSearchHit> search(String query, {int limit = 200}) {
    final q = normalizeArabic(query);
    if (q.length < 2) return const [];
    _normalized ??= [
      for (var s = 0; s < _verses.length; s++)
        for (var a = 0; a < _verses[s].length; a++)
          normalizeArabic(displayVerse(s + 1, a + 1)),
    ];
    final hits = <QuranSearchHit>[];
    var i = 0;
    for (var s = 0; s < _verses.length; s++) {
      for (var a = 0; a < _verses[s].length; a++, i++) {
        if (_normalized![i].contains(q)) {
          hits.add(
            QuranSearchHit(
              QuranPosition(s + 1, a + 1),
              displayVerse(s + 1, a + 1),
            ),
          );
          if (hits.length >= limit) return hits;
        }
      }
    }
    return hits;
  }
}

/// يقرأ المصحف من content/quran/ (Tanzil، الرسم العثماني) — بدون إنترنت.
class QuranRepository {
  QuranRepository._();

  static Future<QuranData>? _future;

  static Future<QuranData> load() => _future ??= _load();

  static Future<QuranData> _load() async {
    final text = await rootBundle.loadString('content/quran/quran-uthmani.txt');
    final meta = await rootBundle.loadString('content/quran/quran-data.xml');
    final parsed = await compute(parseQuranData, (text, meta));
    return QuranData._(parsed.$1, parsed.$2, parsed.$3, parsed.$4);
  }
}

String _attr(String tag, String name) =>
    RegExp('$name="([^"]*)"').firstMatch(tag)?.group(1) ?? '';

/// يحلل ملف النص وملف البيانات (عام عشان الاختبارات).
(List<Sura>, List<List<String>>, List<QuranPosition>, List<QuranPosition>)
parseQuranData((String, String) input) {
  final (text, meta) = input;

  final suras = <Sura>[
    for (final m in RegExp(r'<sura [^>]*>').allMatches(meta))
      Sura(
        index: int.parse(_attr(m.group(0)!, 'index')),
        name: _attr(m.group(0)!, 'name'),
        ayaCount: int.parse(_attr(m.group(0)!, 'ayas')),
        isMeccan: _attr(m.group(0)!, 'type') == 'Meccan',
        tName: _attr(m.group(0)!, 'tname'),
      ),
  ];

  final juz = <QuranPosition>[
    for (final m in RegExp(r'<juz [^>]*>').allMatches(meta))
      QuranPosition(
        int.parse(_attr(m.group(0)!, 'sura')),
        int.parse(_attr(m.group(0)!, 'aya')),
      ),
  ];

  final pages = <QuranPosition>[
    for (final m in RegExp(r'<page [^>]*>').allMatches(meta))
      QuranPosition(
        int.parse(_attr(m.group(0)!, 'sura')),
        int.parse(_attr(m.group(0)!, 'aya')),
      ),
  ];

  final verses = List.generate(114, (_) => <String>[]);
  for (final line in text.split('\n')) {
    if (line.isEmpty || line.startsWith('#')) continue;
    final first = line.indexOf('|');
    final second = line.indexOf('|', first + 1);
    if (first < 0 || second < 0) continue;
    final s = int.parse(line.substring(0, first));
    verses[s - 1].add(line.substring(second + 1));
  }

  return (suras, verses, juz, pages);
}
