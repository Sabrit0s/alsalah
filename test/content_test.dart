import 'dart:convert';
import 'dart:io';

import 'package:alsalah/features/adhkar/data/adhkar_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// اختبارات سلامة المحتوى الشرعي: كل ملف يقرأ صح، وكل ذكر له نص ومصدر.
void main() {
  for (final section in AdhkarSection.values) {
    test('الأذكار: ${section.title}', () {
      final file = File('content/adhkar/${section.fileId}.json');
      expect(file.existsSync(), isTrue, reason: 'الملف مش موجود');
      final category = AdhkarCategory.fromJson(
        jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
      );
      expect(category.items, isNotEmpty);
      final ids = <String>{};
      for (final d in category.items) {
        expect(d.text.trim(), isNotEmpty, reason: 'نص فاضي في ${d.id}');
        expect(d.source.trim(), isNotEmpty, reason: 'مفيش مصدر لـ ${d.id}');
        expect(d.count, greaterThan(0));
        expect(ids.add(d.id), isTrue, reason: 'id مكرر: ${d.id}');
      }
    });
  }

  test('ملف الإهداء', () {
    final j = jsonDecode(File('content/dedication.json').readAsStringSync())
        as Map<String, dynamic>;
    expect(j['name'], 'المهندس صلاح سالم منصور');
    expect((j['duas'] as List), isNotEmpty);
  });
}
