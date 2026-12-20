import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import '../../../core/i18n/tr.dart';

/// كتاب أحاديث مدمج في التطبيق (من غير إنترنت).
enum HadithBook {
  nawawi(
    'content/hadith/ara-nawawi.json',
    'الأربعون النووية',
    'للإمام النووي رحمه الله',
  ),
  qudsi(
    'content/hadith/ara-qudsi.json',
    'الأربعون القدسية',
    'أحاديث قدسية مختارة',
  );

  const HadithBook(this.asset, this._title, this._subtitle);
  final String asset;
  final String _title;
  String get title => tr(_title);
  final String _subtitle;
  String get subtitle => tr(_subtitle);
}

class Hadith {
  const Hadith({required this.number, required this.text});
  final int number;

  /// النص كما هو في المصدر، والتخريج والدرجة جوه آخره زي ما في الكتاب.
  final String text;
}

/// بيقرا الأحاديث من content/hadith/ (منقولة حرفيًا من مشروع hadith-api).
class HadithRepository {
  HadithRepository._();

  static final Map<HadithBook, List<Hadith>> _cache = {};

  /// للعرض بس: فواصل السطور اللي في المصدر بصيغة HTML بتبقى سطر جديد.
  /// الكلام نفسه ما بيتغيرش.
  static String displayText(String raw) =>
      raw.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n').trim();

  static List<Hadith> parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return [
      for (final h in (j['hadiths'] as List).cast<Map<String, dynamic>>())
        if ((h['text'] as String? ?? '').trim().isNotEmpty)
          Hadith(
            number: (h['hadithnumber'] as num).toInt(),
            text: displayText(h['text'] as String),
          ),
    ];
  }

  static Future<List<Hadith>> load(HadithBook book) async {
    final cached = _cache[book];
    if (cached != null) return cached;
    return _cache[book] = parse(await rootBundle.loadString(book.asset));
  }
}
