import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('كل شيخ في القايمة ليه ملف بصمات كامل ومن EveryAyah أو mp3quran', () {
    final list = jsonDecode(File('content/audio/reciters.json').readAsStringSync())
        as Map<String, dynamic>;
    final reciters = (list['reciters'] as List).cast<Map<String, dynamic>>();
    final ids = <String>{};
    for (final r in reciters) {
      final id = r['id'] as String;
      expect(ids.add(id), isTrue, reason: 'مكرر: $id');
      final f = File('content/audio/$id.json');
      expect(f.existsSync(), isTrue, reason: 'ناقص ملف $id.json');
      final m = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      expect(m['id'], id);
      if (r['type'] == 'surah') {
        expect(m['type'], 'surah');
        expect((m['base_url'] as String).startsWith('https://cdn.mp3quran.net/audio/'),
            isTrue);
        expect((m['files'] as Map).length, 114, reason: 'سور ناقصة عند $id');
      } else {
        expect(r.containsKey('type'), isFalse);
        expect((m['base_url'] as String).startsWith('https://everyayah.com/data/'),
            isTrue);
        expect((m['files'] as Map).length, 6236, reason: 'آيات ناقصة عند $id');
      }
      expect((m['missing'] as List), isEmpty, reason: 'ملفات ناقصة عند $id');
    }
    for (final name in ['ياسر الدوسري', 'ماهر المعيقلي', 'ناصر القطامي', 'فارس عباد', 'أحمد نعينع', 'إبراهيم الأخضر', 'عبد المحسن القاسم', 'مصطفى إسماعيل', 'محمد المحيسني', 'عادل الكلباني', 'خالد الجليل']) {
      expect(reciters.any((r) => r['name'] == name), isTrue, reason: name);
    }
    expect(reciters.length, greaterThanOrEqualTo(54));
  });
}
