import 'package:material_ui/material_ui.dart';

import 'core/settings/settings_service.dart';
import 'core/theme/app_theme.dart';
import 'features/splash/presentation/splash_screen.dart';

class AlSalahApp extends StatelessWidget {
  const AlSalahApp({super.key});

  @override
  Widget build(BuildContext context) {
    // بيتبني تاني لما المستخدم يغيّر الوضع (تلقائي/نهاري/ليلي).
    return ListenableBuilder(
      listenable: SettingsService.instance.themeModeListenable,
      builder: (context, _) => MaterialApp(
        title: 'الصلاح',
        debugShowCheckedModeBanner: false,
        // التطبيق عربي بالكامل ومن اليمين للشمال.
        locale: const Locale('ar', 'EG'),
        supportedLocales: const [Locale('ar', 'EG')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: themeModeFromSetting(SettingsService.instance.themeMode),
        home: const SplashScreen(),
      ),
    );
  }
}
