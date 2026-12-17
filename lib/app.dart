import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/splash/presentation/splash_screen.dart';

class AlSalahApp extends StatelessWidget {
  const AlSalahApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'الصلاح',
      debugShowCheckedModeBanner: false,
      // التطبيق عربي بالكامل ومن اليمين للشمال.
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: const SplashScreen(),
    );
  }
}
