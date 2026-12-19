import 'dart:convert';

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
}
