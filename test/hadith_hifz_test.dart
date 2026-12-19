import 'dart:io';

import 'package:alsalah/features/audio/data/quran_player.dart';
import 'package:alsalah/features/hadith/data/hadith_repository.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('الأحاديث', () {
    for (final book in HadithBook.values) {
      test('${book.title}: الملف زي ما اتحمّل وكامل', () {
        final f = File(book.asset);
        final sha = File('${book.asset}.sha256').readAsStringSync().split(' ').first;
        expect(sha256.convert(f.readAsBytesSync()).toString(), sha);
        final list = HadithRepository.parse(f.readAsStringSync());
        expect(list.length, greaterThanOrEqualTo(40));
        expect(list.map((h) => h.number).toSet().length, list.length);
        expect(list.every((h) => !h.text.contains('<br')), isTrue);
      });
    }

    test('أول حديث في النووية: إنما الأعمال بالنيات', () {
      final list = HadithRepository.parse(
          File(HadithBook.nawawi.asset).readAsStringSync());
      expect(list.first.number, 1);
      expect(list.first.text, contains('إنَّمَا الْأَعْمَالُ بِالنِّيَّاتِ'));
    });

    test('العرض بيغيّر فواصل السطور بس', () {
      expect(HadithRepository.displayText('أ<br>ب<BR/>ج '), 'أ\nب\nج');
    });
  });

  group('ترتيب التكرار في الحفظ', () {
    test('كل آية مرتين والمقطع مرتين', () {
      expect(
        hifzOrder(fromAya: 1, toAya: 3, verseRepeat: 2, rangeRepeat: 2),
        [1, 1, 2, 2, 3, 3, 1, 1, 2, 2, 3, 3],
      );
    });

    test('آية واحدة مرة واحدة', () {
      expect(hifzOrder(fromAya: 5, toAya: 5), [5]);
    });
  });
}
