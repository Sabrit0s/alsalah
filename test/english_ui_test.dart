import 'dart:io';

import 'package:alsalah/core/i18n/en.dart';
import 'package:alsalah/core/i18n/tr.dart';
import 'package:alsalah/core/settings/settings_service.dart';
import 'package:alsalah/features/adhkar/data/adhkar_repository.dart';
import 'package:alsalah/features/audio/presentation/listen_screen.dart';
import 'package:alsalah/features/quran/domain/quran_models.dart';
import 'package:alsalah/core/utils/time_format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// النصوص اللي قصدنا نسيبها بالعربي في الواجهة الإنجليزي (علامة المصحف وجزء من حديث).
const _keepArabic = {'۞', 'لا يزال لسانك رطبًا من ذكر الله'};

String _unescape(String s) => s
    .replaceAll(r"\'", "'")
    .replaceAll(r'\"', '"')
    .replaceAll(r'\n', '\n')
    .replaceAll(r'\$', r'$');

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
  });

  tearDown(() => AppLang.english.value = false);

  test('العربي هو الافتراضي، والإنجليزي بيتحفظ', () async {
    final s = SettingsService.instance;
    expect(s.language, 'ar');
    expect(tr('الإعدادات'), 'الإعدادات');
    await s.setLanguage('en');
    expect(AppLang.isEnglish, isTrue);
    expect(tr('الإعدادات'), 'Settings');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_language'), 'en');
    await s.setLanguage('ar');
    expect(tr('الإعدادات'), 'الإعدادات');
  });

  test('القيم بتتحط مكانها في الجملتين', () {
    expect(trf('{0} صفحة', [5]), '5 صفحة');
    AppLang.english.value = true;
    expect(trf('{0} صفحة', [5]), '5 pages');
    expect(trf('جملة مش مترجمة {0}', [1]), 'جملة مش مترجمة 1');
  });

  test('كل ترجمة فيها نفس أماكن القيم اللي في العربي', () {
    final ph = RegExp(r'\{\d\}');
    for (final e in kEn.entries) {
      final a = ph.allMatches(e.key).map((m) => m[0]).toList()..sort();
      final b = ph.allMatches(e.value).map((m) => m[0]).toList()..sort();
      expect(b, a, reason: e.key);
      expect(RegExp(r'[\u0600-\u06FF]').hasMatch(e.value), isFalse,
          reason: 'الترجمة فيها عربي: ${e.value}');
    }
  });

  test('كل نص في الواجهة ليه ترجمة', () {
    final lit = RegExp(r"\btrf?\(\s*'((?:[^'\\]|\\.)*)'");
    final missing = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (f.path.contains('core/i18n')) continue;
      for (final m in lit.allMatches(f.readAsStringSync())) {
        final key = _unescape(m[1]!);
        if (!RegExp(r'[\u0600-\u06FF]').hasMatch(key)) continue;
        if (_keepArabic.contains(key)) continue;
        if (!kEn.containsKey(key)) missing.add('${f.path}: $key');
      }
    }
    expect(missing, isEmpty, reason: missing.join('\n'));
  });

  test('الأرقام والوقت وأسماء السور والأقسام بالإنجليزي', () {
    const sura = Sura(index: 2, name: 'البقرة', ayaCount: 286, isMeccan: false, tName: 'Al-Baqara');
    expect(toArabicDigits(12), '١٢');
    expect(sura.name, 'البقرة');
    AppLang.english.value = true;
    expect(toArabicDigits(12), '12');
    expect(quranDigits(12), '١٢');
    expect(sura.name, 'Al-Baqara');
    expect(sura.arName, 'البقرة');
    expect(formatTime(DateTime(2026, 1, 1, 15, 5)), '3:05 PM');
    expect(AdhkarSection.morning.title, 'Morning adhkar');
  });

  testWidgets('شاشة الاستماع بالإنجليزي ومن الشمال لليمين', (tester) async {
    AppLang.english.value = true;
    await tester.pumpWidget(const MaterialApp(
      locale: Locale('en'),
      home: ListenScreen(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Listen'), findsOneWidget);
    expect(find.text('Playlists'), findsOneWidget);
    expect(Directionality.of(tester.element(find.text('Listen'))), TextDirection.ltr);
    AppLang.english.value = false;
  });
}
