import 'dart:io';

import 'package:alsalah/features/duas/data/duas_repository.dart';
import 'package:alsalah/features/quran/presentation/sura_reader_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('حصن المسلم: 11 قسم، ومفيش فصل مكرر مع الأذكار', () {
    final cats = DuasRepository.parseDuas(File('content/adhkar/duas.json').readAsStringSync());
    expect(cats.length, 11);
    final ids = [for (final c in cats) for (final ch in c.chapters) ch.id];
    expect(ids.toSet().length, ids.length);
    expect(ids, isNot(contains(27))); // الصباح
    expect(ids, isNot(contains(28))); // المساء
    expect(ids, isNot(contains(25))); // بعد الصلاة
    expect(ids, isNot(contains(29))); // النوم
    final items = [for (final c in cats) for (final ch in c.chapters) ...ch.items];
    expect(items.length, greaterThan(200));
    expect(items.every((i) => i.text.trim().isNotEmpty), isTrue);
  });

  test('أسماء الله الحسنى: 99 اسم', () {
    final names = DuasRepository.parseNames(File('content/adhkar/names.json').readAsStringSync());
    expect(names.length, 99);
    expect(names.first, 'الله');
    expect(names.toSet().length, 99);
  });

  testWidgets('كارت مشاركة الآية', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Center(
          child: AyahShareCard(text: 'نص', aya: 5, reference: 'سورة الفاتحة — آية ٥'),
        ),
      ),
    ));
    expect(find.text('سورة الفاتحة — آية ٥'), findsOneWidget);
    expect(find.textContaining('تطبيق الصلاح'), findsOneWidget);
    expect(find.textContaining('م. أحمد محمد صبري'), findsOneWidget);
  });
}
