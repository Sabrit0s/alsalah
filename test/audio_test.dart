import 'dart:convert';
import 'dart:io';

import 'package:alsalah/features/audio/domain/audio_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// اختبارات بصمات التلاوات: كل قارئ عنده 6236 آية، وكل ملف له حجم وبصمة SHA-256.
void main() {
  final reciters = (jsonDecode(File('content/audio/reciters.json').readAsStringSync())
          as Map<String, dynamic>)['reciters'] as List;

  test('54 تلاوة لـ 50 شيخ', () {
    expect(reciters.length, 54);
    expect({for (final r in reciters) (r as Map)['name']}.length, 50);
  });

  for (final r in reciters) {
    final id = (r as Map<String, dynamic>)['id'] as String;
    final perSurah = r['type'] == 'surah';
    test('بصمات القارئ: $id', () {
      final raw = File('content/audio/$id.json').readAsStringSync();
      final j = jsonDecode(raw) as Map<String, dynamic>;
      expect(j['missing'], isEmpty, reason: 'فيه ملفات ناقصة');
      final m = ReciterManifest.fromJson(j);
      expect(m.perSurah, perSurah);
      expect(Reciter.fromJson(r).perSurah, perSurah);
      if (perSurah) {
        // ملف لكل سورة من mp3quran، متسجّل كأنه "آية 0".
        expect(m.files.length, 114);
        expect(m.file(2, 0), isNotNull);
        expect(m.file(2, 1), isNull);
        expect(m.units(286), [0]);
        expect(m.suraBytes(2, 286), m.file(2, 0)!.size);
        expect(m.url(2, 0), startsWith('https://cdn.mp3quran.net/audio/'));
        expect(m.url(2, 0), endsWith('/002.mp3'));
        final total = m.files.values.fold<int>(0, (a, f) => a + f.size);
        expect(total, m.totalBytes);
        for (final f in m.files.values) {
          expect(f.size, greaterThan(100000));
          expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(f.sha256), isTrue);
        }
        return;
      }
      expect(m.units(7), [1, 2, 3, 4, 5, 6, 7]);
      expect(m.files.length, 6236);
      final hex = RegExp(r'^[0-9a-f]{64}$');
      var total = 0;
      for (final f in m.files.values) {
        expect(f.size, greaterThan(1000));
        expect(hex.hasMatch(f.sha256), isTrue);
        total += f.size;
      }
      expect(total, m.totalBytes);
      expect(m.url(2, 255), endsWith('/002255.mp3'));
      expect(m.url(2, 255), startsWith('https://everyayah.com/data/'));
    });
  }

  test('تنسيق الحجم', () {
    expect(formatMegabytes(5 * 1024 * 1024), '5.0 ميجا');
    expect(formatMegabytes(1200 * 1024 * 1024), '1.2 جيجا');
  });
}
