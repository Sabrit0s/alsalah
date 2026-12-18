import 'dart:io';

import 'package:alsalah/features/quran/data/quran_repository.dart';
import 'package:alsalah/features/quran/domain/quran_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// اختبارات سلامة نص المصحف.
void main() {
  final text = File('content/quran/quran-uthmani.txt').readAsStringSync();
  final meta = File('content/quran/quran-data.xml').readAsStringSync();
  final data = QuranData.fromSources(text, meta);

  test('114 سورة و30 جزء', () {
    expect(data.suras.length, 114);
    expect(data.juzStarts.length, 30);
    expect(data.sura(1).name, 'الفاتحة');
    expect(data.sura(114).name, 'الناس');
  });

  test('عدد آيات كل سورة مطابق للبيانات، والإجمالي 6236', () {
    var total = 0;
    for (final s in data.suras) {
      for (var a = 1; a <= s.ayaCount; a++) {
        expect(data.rawVerse(s.index, a), isNotEmpty);
      }
      total += s.ayaCount;
    }
    expect(total, 6236);
  });

  test('البسملة: عنوان منفصل، ما عدا الفاتحة والتوبة', () {
    expect(data.showsBasmalaHeader(1), isFalse);
    expect(data.showsBasmalaHeader(9), isFalse);
    // الفاتحة: البسملة آية رقم 1 وتفضل زي ما هي.
    expect(data.displayVerse(1, 1), data.basmala);
    // باقي السور (ما عدا التوبة): البسملة تتشال من أول آية وتتعرض كعنوان.
    for (var s = 2; s <= 114; s++) {
      if (s == 9) continue;
      expect(data.rawVerse(s, 1).startsWith('${data.basmala} '), isTrue,
          reason: 'سورة $s');
      expect(data.displayVerse(s, 1).startsWith(data.basmala), isFalse,
          reason: 'سورة $s');
    }
    // التوبة: مفيش بسملة.
    expect(data.rawVerse(9, 1).startsWith(data.basmala), isFalse);
    // سورة النمل ٣٠: البسملة جزء من الآية ولازم تفضل.
    expect(data.displayVerse(27, 30).contains(data.basmala), isTrue);
  });

  test('البحث بدون تشكيل', () {
    final hits = data.search('قل هو الله احد');
    expect(hits.any((h) => h.position == const QuranPosition(112, 1)), isTrue);
  });

  test('الأجزاء', () {
    expect(data.juzOf(const QuranPosition(1, 1)), 1);
    expect(data.juzOf(const QuranPosition(114, 1)), 30);
  });

  test('الأرقام العربية', () {
    expect(toArabicDigits(286), '٢٨٦');
  });
}
