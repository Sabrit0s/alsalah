import 'dart:io';

import 'package:alsalah/features/quran/data/quran_repository.dart';
import 'package:alsalah/features/quran/data/selected_ayat_repository.dart';
import 'package:alsalah/features/quran/domain/ayah_selection.dart';
import 'package:flutter_test/flutter_test.dart';

/// اختبارات الآيات المختارة (آية اليوم والتذكيرات).
void main() {
  final data = QuranData.fromSources(
    File('content/quran/quran-uthmani.txt').readAsStringSync(),
    File('content/quran/quran-data.xml').readAsStringSync(),
  );
  final ayat = parseSelectedAyat(
    File('content/quran/selected_ayat.json').readAsStringSync(),
  );

  test('كل مرجع موجود في المصحف ومفيش تكرار', () {
    expect(ayat, isNotEmpty);
    expect(ayat.toSet().length, ayat.length, reason: 'فيه مرجع مكرر');
    for (final r in ayat) {
      expect(r.sura, inInclusiveRange(1, 114), reason: '$r');
      expect(r.from, greaterThanOrEqualTo(1), reason: '$r');
      expect(r.to, lessThanOrEqualTo(data.sura(r.sura).ayaCount),
          reason: '$r');
    }
  });

  test('النص من Tanzil كما هو (نفس الآيات بالظبط)', () {
    for (final r in ayat) {
      final plain = passagePlainText(data, r);
      for (var a = r.from; a <= r.to; a++) {
        expect(plain.contains(data.displayVerse(r.sura, a)), isTrue);
      }
    }
  });

  test('البسملة مش جزء من نص المقطع (الإخلاص)', () {
    final r = AyahRef.parse('112:1-4');
    expect(passagePlainText(data, r).startsWith(data.displayVerse(112, 1)),
        isTrue);
    expect(normalizeArabicStart(passagePlainText(data, r)), 'قل');
  });

  test('قراءة المراجع', () {
    expect(AyahRef.parse('2:255'), const AyahRef(2, 255, 255));
    expect(AyahRef.parse('94:5-6'), const AyahRef(94, 5, 6));
    expect(() => AyahRef.parse('94:6-5'), throwsFormatException);
    expect(() => AyahRef.parse('94'), throwsFormatException);
  });

  test('آية اليوم ثابتة طول اليوم، ومختلفة في الأيام المتتالية', () {
    final n = ayat.length;
    final a = dailyIndex(DateTime(2026, 12, 18, 0, 5), n);
    expect(dailyIndex(DateTime(2026, 12, 18, 23, 55), n), a);
    final seen = <int>{};
    for (var d = 0; d < n; d++) {
      final i = dailyIndex(DateTime(2026, 12, 18).add(Duration(days: d)), n);
      expect(i, inInclusiveRange(0, n - 1));
      seen.add(i);
    }
    expect(seen.length, n, reason: 'كل الآيات لازم تظهر قبل ما تتكرر');
  });

  test('اسم المرجع', () {
    expect(ayahRefLabel(const AyahRef(94, 5, 6), 'الشرح'),
        'سورة الشرح — الآيات ٥–٦');
    expect(ayahRefLabel(const AyahRef(2, 255, 255), 'البقرة'),
        'سورة البقرة — آية ٢٥٥');
  });
}

String normalizeArabicStart(String s) =>
    s.split(' ').first.replaceAll(RegExp('[\u064B-\u065F\u0670\u06D6-\u06ED]'), '');
