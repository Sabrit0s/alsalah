import 'package:material_ui/material_ui.dart';

import 'core/settings/settings_service.dart';
import 'core/theme/app_theme.dart';
import 'features/splash/presentation/splash_screen.dart';
import 'core/i18n/tr.dart';

class AlSalahApp extends StatelessWidget {
  const AlSalahApp({super.key});

  @override
  Widget build(BuildContext context) {
    // بيتبني تاني لما المستخدم يغيّر الوضع (تلقائي/نهاري/ليلي) أو اللغة.
    return ListenableBuilder(
      listenable: Listenable.merge([
        SettingsService.instance.themeModeListenable,
        AppLang.english,
      ]),
      builder: (context, _) {
        final english = AppLang.isEnglish;
        return MaterialApp(
          // المفتاح بيتغير مع اللغة فكل الشاشات بتتبني من الأول بالنصوص الجديدة.
          key: ValueKey(english ? 'en' : 'ar'),
          title: tr('الصلاح'),
          debugShowCheckedModeBanner: false,
          // عربي من اليمين للشمال، أو إنجليزي من الشمال لليمين لو المستخدم اختار.
          locale: english ? const Locale('en') : const Locale('ar', 'EG'),
          supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: themeModeFromSetting(SettingsService.instance.themeMode),
          home: const SplashScreen(),
        );
      },
    );
  }
}
