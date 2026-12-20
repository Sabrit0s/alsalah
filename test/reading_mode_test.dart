import 'dart:io';

import 'package:alsalah/core/settings/settings_service.dart';
import 'package:alsalah/core/theme/app_theme.dart';
import 'package:alsalah/features/quran/data/quran_repository.dart';
import 'package:alsalah/features/quran/domain/quran_models.dart';
import 'package:alsalah/features/quran/presentation/page_reader_screen.dart';
import 'package:alsalah/features/quran/presentation/quran_index_screen.dart';
import 'package:alsalah/features/quran/presentation/sura_reader_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// وضعين القراية: صفحات المصحف (الافتراضي) وآيات متصلة.
void main() {
  final data = QuranData.fromSources(
    File('content/quran/quran-uthmani.txt').readAsStringSync(),
    File('content/quran/quran-data.xml').readAsStringSync(),
  );

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
  });
  setUp(() => SettingsService.instance.setQuranPageMode(true));

  test('الافتراضي صفحات المصحف، على صفحة الآية', () {
    expect(SettingsService.instance.quranPageMode, isTrue);
    final r = readerFor(data, const QuranPosition(2, 255));
    expect(r, isA<PageReaderScreen>());
    expect((r as PageReaderScreen).initialPosition, const QuranPosition(2, 255));
    expect(data.pageOf(const QuranPosition(2, 255)), 42);
  });

  test('آيات متصلة بتفتح السورة على الآية', () async {
    await SettingsService.instance.setQuranPageMode(false);
    final r = readerFor(data, const QuranPosition(18, 10));
    expect(r, isA<SuraReaderScreen>());
    expect((r as SuraReaderScreen).sura, 18);
    expect(r.initialAya, 10);
  });

  testWidgets('الاختيار فوق قايمة السور بيتحفظ', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: const Scaffold(body: ReadingModeSwitch()),
    ));
    expect(SettingsService.instance.quranPageMode, isTrue);
    await tester.tap(find.text('آيات متصلة'));
    await tester.pump();
    expect(SettingsService.instance.quranPageMode, isFalse);
    await tester.tap(find.text('صفحات المصحف'));
    await tester.pump();
    expect(SettingsService.instance.quranPageMode, isTrue);
  });
}
