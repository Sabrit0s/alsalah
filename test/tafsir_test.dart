import 'dart:io';

import 'package:alsalah/features/tafsir/data/tafsir_repository.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final source in TafsirSource.values) {
    test('${source.title}: كامل وسليم', () {
      final file = File(source.asset);
      final sha = File('${source.asset}.sha256').readAsStringSync().split(' ').first;
      expect(sha256.convert(file.readAsBytesSync()).toString(), sha,
          reason: 'الملف اتغير عن نسخة Tanzil');
      final map = TafsirRepository.parse(file.readAsStringSync());
      expect(map.length, 6236);
      expect(map[1 * 1000 + 1], isNotEmpty);
      expect(map[114 * 1000 + 6], isNotEmpty);
    });
  }

  test('سطور الترخيص (#) مش بتتحسب', () {
    final m = TafsirRepository.parse('# header\n1|1|نص|فيه شرطة\n\nbad\n2|3|x');
    expect(m, {1001: 'نص|فيه شرطة', 2003: 'x'});
  });
}
