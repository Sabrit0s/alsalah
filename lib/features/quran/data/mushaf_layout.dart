import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'quran_repository.dart';

/// عنصر في سطر من سطور المصحف المطبوع.
sealed class MushafToken {
  const MushafToken();
}

/// كلمة: رقمها في الآية (من 1).
class WordToken extends MushafToken {
  const WordToken(this.sura, this.aya, this.position);
  final int sura;
  final int aya;
  final int position;
}

/// علامة نهاية الآية ﴿رقم﴾.
class AyahEndToken extends MushafToken {
  const AyahEndToken(this.sura, this.aya);
  final int sura;
  final int aya;
}

/// عنوان السورة.
class SuraHeaderToken extends MushafToken {
  const SuraHeaderToken(this.sura);
  final int sura;
}

class BasmalaToken extends MushafToken {
  const BasmalaToken();
}

/// علامة ربع الحزب ۞.
class QuarterToken extends MushafToken {
  const QuarterToken();
}

/// سطور مصحف المدينة (طبعة 1441): 604 صفحة، 15 سطر (أول صفحتين 8).
/// الملف فيه أرقام الكلمات بس؛ نص كل كلمة من نص Tanzil ([verseWords]).
class MushafLayout {
  MushafLayout._(this.pages);

  /// pages[page-1][line-1] = عناصر السطر بالترتيب.
  final List<List<List<MushafToken>>> pages;

  static MushafLayout? _cached;

  Map<int, int>? _ayaPage;

  /// الصفحة اللي فيها أول كلمة من الآية (عشان المصحف يقلب مع التلاوة).
  int? pageOfAya(int sura, int aya) {
    final index = _ayaPage ??= () {
      final m = <int, int>{};
      for (var p = 0; p < pages.length; p++) {
        for (final line in pages[p]) {
          for (final t in line) {
            if (t is WordToken) m.putIfAbsent(t.sura * 1000 + t.aya, () => p + 1);
          }
        }
      }
      return m;
    }();
    return index[sura * 1000 + aya];
  }

  static MushafToken _parse(String t) {
    if (t == 'b') return const BasmalaToken();
    if (t.startsWith('h')) return SuraHeaderToken(int.parse(t.substring(1)));
    if (t.startsWith('e')) {
      final p = t.substring(1).split(':');
      return AyahEndToken(int.parse(p[0]), int.parse(p[1]));
    }
    if (t.startsWith('?')) return const QuarterToken();
    final p = t.split(':');
    return WordToken(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
  }

  static MushafLayout parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return MushafLayout._([
      for (final page in (j['pages'] as List))
        [
          for (final line in (page as List))
            [for (final t in (line as List)) _parse(t as String)],
        ],
    ]);
  }

  static Future<MushafLayout> load() async => _cached ??= parse(
    await rootBundle.loadString('content/quran/mushaf_layout.json'),
  );
}

/// علامات الوقف المكتوبة لوحدها في نص Tanzil (بتتلزق في الكلمة اللي قبلها).
final RegExp _standaloneMark = RegExp(
  '^[\u0600-\u061F\u06D4-\u06ED\u08D3-\u08FF]+\$',
);
const String _sajdah = '\u06E9';
const String _quarter = '\u06DE';

/// كلمات الآية للعرض في المصحف المطبوع، بنفس ترقيم كلمات تقسيم السطور:
/// علامات الوقف بتتلزق في الكلمة اللي قبلها، وعلامة السجدة ۩ كلمة لوحدها،
/// وعلامة الربع ۞ بتتشال لأن السطر نفسه فيه علامة الربع. النص نفسه ما بيتغيرش.
List<String> verseWords(QuranData data, int sura, int aya) {
  final out = <String>[];
  String? pendingPrefix;
  for (final t in data.displayVerse(sura, aya).split(' ')) {
    if (t.isEmpty || t == _quarter) continue;
    if (t != _sajdah && _standaloneMark.hasMatch(t)) {
      if (out.isEmpty) {
        pendingPrefix = pendingPrefix == null ? t : '$pendingPrefix $t';
      } else {
        out[out.length - 1] = '${out.last} $t';
      }
      continue;
    }
    out.add(pendingPrefix == null ? t : '$pendingPrefix $t');
    pendingPrefix = null;
  }
  return out;
}
