import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'package:alsalah/features/hadith/data/explained_hadith_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('قراءة حديث من الموسوعة كما هو', () {
    final raw = jsonEncode({
      'categories': [
        {'id': '1', 'title': 'الفضائل', 'parent_id': null},
        {'id': '2', 'title': 'فرعي', 'parent_id': '1'},
      ],
      'hadeeths': [
        {
          'id': '2962',
          'title': 'عنوان',
          'hadeeth': ' نص الحديث ',
          'attribution': 'متفق عليه',
          'grade': 'صحيح',
          'explanation': 'الشرح',
          'hints': ['فائدة 1', '', 'فائدة 2'],
          'categories': ['1', '2'],
        },
        {'id': '5', 'hadeeth': 'من غير شرح', 'explanation': ''},
        {'id': 'x', 'hadeeth': 'رقم غلط'},
      ],
    });
    final book = parseExplainedHadiths(raw);
    expect(book.hadiths.length, 1);
    final h = book.hadiths.single;
    expect(h.id, 2962);
    expect(h.text, 'نص الحديث');
    expect(h.grade, 'صحيح');
    expect(h.hints, ['فائدة 1', 'فائدة 2']);
    expect(h.categories, [1, 2]);
    expect(book.byId(2962), same(h));
    expect(book.categories.map((c) => c.parentId).toList(), [null, 1]);
    // مفيش قسم "الفضائل والآداب" هنا، فالتذكير من كل الأحاديث.
    expect(book.reminderPool, book.hadiths);
  });

  test('التذكير من قسم الفضائل والآداب وفروعه بس', () {
    final raw = jsonEncode({
      'categories': [
        {'id': '4', 'title': 'الفقه وأصوله', 'parent_id': null},
        {'id': '5', 'title': 'الفضائل والآداب', 'parent_id': null},
        {'id': '50', 'title': 'فرع', 'parent_id': '5'},
        {'id': '500', 'title': 'فرع الفرع', 'parent_id': '50'},
      ],
      'hadeeths': [
        {'id': '1', 'hadeeth': 'فقه', 'explanation': 'ش', 'categories': ['4']},
        {'id': '2', 'hadeeth': 'آداب', 'explanation': 'ش', 'categories': ['500']},
      ],
    });
    final book = parseExplainedHadiths(raw);
    expect(book.reminderPool.map((h) => h.id).toList(), [2]);
  });

  test('كل تذكير بحديث مختلف، وبيلف على كل الأحاديث', () {
    const count = 500;
    final seen = <int>{};
    for (var day = 0; day < 250; day++) {
      for (var k = 0; k < 2; k++) {
        final i = hadithIndexFor(20000 + day, k, 2, count);
        expect(i, inInclusiveRange(0, count - 1));
        seen.add(i);
      }
    }
    expect(seen.length, count);
    expect(hadithIndexFor(1, 0, 1, 0), 0);
  });

  test('ملف الموسوعة اللي في التطبيق: سليم وبصمته مطابقة', () {
    final f = File(ExplainedHadithRepository.asset);
    final bytes = f.readAsBytesSync();
    final expected = File('${ExplainedHadithRepository.asset}.sha256')
        .readAsStringSync()
        .split(' ')
        .first;
    expect(sha256.convert(bytes).toString(), expected);
    final book = parseExplainedHadiths(utf8.decode(bytes));
    expect(book.hadiths.length, greaterThan(3000));
    expect(book.reminderPool.length, inInclusiveRange(500, book.hadiths.length - 1));
    expect(book.hadiths.every((h) => h.grade.isNotEmpty), isTrue);
  });
}
