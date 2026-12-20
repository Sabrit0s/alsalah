import 'package:alsalah/core/settings/settings_service.dart';
import 'package:alsalah/core/theme/app_theme.dart';
import 'package:alsalah/core/i18n/tr.dart';
import 'package:alsalah/features/home/presentation/home_widgets.dart';
import 'package:alsalah/features/prayer_times/domain/prayer_times_service.dart';
import 'package:alsalah/features/quran/presentation/quran_index_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'user_name': 'أحمد',
      'location_lat': 30.0444,
      'location_lng': 31.2357,
      'location_city': 'القاهرة',
    });
    await SettingsService.init();
  });

  for (final size in const [Size(411, 914), Size(360, 640), Size(320, 600)]) {
    for (final english in [false, true]) {
    for (final (name, screen) in [
      ('home', _homeParts()),
      ('quran', const QuranIndexScreen()),
    ]) {
      testWidgets('من غير overflow: $name على ${size.width}${english ? ' (en)' : ''}', (tester) async {
        AppLang.english.value = english;
        addTearDown(() => AppLang.english.value = false);
        tester.view.physicalSize = size * 3;
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar', 'EG'),
          supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: screen,
        ));
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        // أي overflow بيطلع كخطأ في الاختبار نفسه مع مكانه.
      });
    }
    }
  }
}

/// أجزاء الرئيسية الجديدة (الشاشة نفسها محتاجة الإشعارات والتحميلات).
Widget _homeParts() => Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          HomeHero(
            greeting: 'صباح الخير يا أحمد',
            slogan: 'لا يزال لسانك رطبًا من ذكر الله',
            dateLine: 'الأحد 29 جمادى الآخرة 1448 هـ · 20 ديسمبر 2026',
            service: PrayerTimesService(30.0444, 31.2357),
            now: DateTime(2026, 12, 20, 13, 0),
            onTapPrayers: () {},
            onTapDate: () {},
            onSetLocation: () {},
          ),
          Row(
            children: [
              for (final l in [tr('المصحف'), tr('الاستماع'), tr('الأذكار'), tr('القبلة')])
                Expanded(
                  child: QuickAction(icon: Icons.star, label: l, color: Colors.green, onTap: () {}),
                ),
            ],
          ),
          HomeSection(title: tr('الصلاة'), tiles: [
            for (final l in [tr('المواقيت'), tr('القبلة'), tr('متابعة الصلوات'), tr('أقرب مسجد')])
              HomeTileData(Icons.star, l, () {}),
          ]),
        ],
      ),
    );
