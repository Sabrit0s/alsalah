import 'dart:convert';
import 'dart:io';

import 'package:alsalah/features/quran/data/tajweed.dart';
import 'package:alsalah/features/tafsir/data/extra_tafsir.dart';
import 'package:alsalah/features/tafsir/data/tafsir_repository.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('التفاسير اللي بتتحمّل: الملف موجود وبصمته مطابقة وكل الآيات فيه', () {
    final j = jsonDecode(File('content/tafsir/downloads.json').readAsStringSync()) as Map<String, dynamic>;
    final list = [for (final e in j['tafsirs'] as List) ExtraTafsir.fromJson(e as Map<String, dynamic>)];
    expect(list.map((t) => t.id), containsAll(['ar.saadi', 'ar.ibnkathir']));
    for (final t in list) {
      final bytes = File('downloads/tafsir/${t.file}').readAsBytesSync();
      expect(bytes.length, t.bytes, reason: t.id);
      expect(sha256.convert(bytes).toString(), t.sha256, reason: t.id);
      final m = TafsirRepository.parse(utf8.decode(gzip.decode(bytes)));
      expect(m.length, 6236, reason: t.id);
      // كل إشارة "@آية" لازم تروح لآية فيها نص.
      for (final e in m.entries) {
        if (e.value.startsWith('@')) {
          final r = ExtraTafsirRepository.resolve(m, e.key ~/ 1000, e.key % 1000);
          expect(r, isNotNull, reason: '${t.id} ${e.key}');
          expect(r!.withAya, lessThan(e.key % 1000));
        }
      }
    }
  });

  test('قراية التفسير: الفقرات والإشارة لآية قبلها', () {
    final m = TafsirRepository.parse('2|106|أول\\nتاني\n2|107|@106\n');
    expect(ExtraTafsirRepository.resolve(m, 2, 106)!.text, 'أول\nتاني');
    final r = ExtraTafsirRepository.resolve(m, 2, 107)!;
    expect(r.withAya, 106);
    expect(r.text, 'أول\nتاني');
  });

  test('ألوان التجويد: كل الآيات، والأماكن جوه نص الآية', () async {
    final raw = File('content/quran/tajweed.json').readAsStringSync();
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final ayat = j['ayat'] as Map<String, dynamic>;
    expect(ayat.length, 6236);
    final text = <String, String>{};
    for (final l in File('content/quran/quran-uthmani.txt').readAsLinesSync()) {
      if (l.isEmpty || l.startsWith('#')) continue;
      final p = l.split('|');
      text['${p[0]}:${p[1]}'] = p.sublist(2).join('|');
    }
    final rules = (j['rules'] as List).cast<String>();
    for (final r in rules) {
      expect(Tajweed.groupOf(r), isNotNull, reason: 'حكم من غير لون: $r');
    }
    for (final e in ayat.entries) {
      final len = text[e.key]!.length;
      for (final s in e.value as List) {
        expect(s[0], lessThan(s[1]));
        expect(s[1], lessThanOrEqualTo(len), reason: e.key);
      }
    }
    // أحكام معروفة: همزة الوصل في "ٱلْحَىُّ" في آية الكرسي، وقلقلة الدال في "أَحَدٌ".
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler(
      'flutter/assets',
      (m) async => ByteData.sublistView(utf8.encode(raw)),
    );
    await Tajweed.load();
    final k = text['2:255']!;
    final spans = Tajweed.spans(2, 255, k, 0, dark: false);
    expect(spans.map((s) => s.text).join(), k);
    expect(spans.any((s) => s.text == 'ٱ' && s.style?.color != null), isTrue);
    expect(spans.where((s) => s.style?.color != null).length, greaterThan(10));
    final ikhlas = text['112:1']!;
    final q = Tajweed.spans(112, 1, ikhlas, 0, dark: false);
    expect(q.any((s) => s.text == 'د' && s.style?.color != null), isTrue);
  });
}
