import 'dart:convert';
import 'dart:io';

import 'package:alsalah/features/audio/domain/audio_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// اختبارات بصمات التلاوات: كل قارئ عنده 6236 آية، وكل ملف له حجم وبصمة SHA-256.
void main() {
  final reciters = (jsonDecode(File('content/audio/reciters.json').readAsStringSync())
          as Map<String, dynamic>)['reciters'] as List;

  test('43 تلاوة', () => expect(reciters.length, 43));

  for (final r in reciters) {
    final id = (r as Map<String, dynamic>)['id'] as String;
    test('بصمات القارئ: $id', () {
      final raw = File('content/audio/$id.json').readAsStringSync();
      final j = jsonDecode(raw) as Map<String, dynamic>;
      expect(j['missing'], isEmpty, reason: 'فيه آيات ناقصة');
      final m = ReciterManifest.fromJson(j);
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
