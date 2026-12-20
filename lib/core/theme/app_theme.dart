import 'package:material_ui/material_ui.dart';
import '../i18n/tr.dart';

/// ألوان الهوية: أخضر داكن + ذهبي.
class AppColors {
  AppColors._();

  static const Color green = Color(0xFF0F3D2E);
  static const Color greenLight = Color(0xFF1E5A45);
  static const Color gold = Color(0xFFC9A227);
  static const Color goldSoft = Color(0xFFE8D79A);
  static const Color cream = Color(0xFFFAF7EF);
  static const Color nightBg = Color(0xFF0B1F18);
  static const Color nightCard = Color(0xFF13302A);
}

/// خطوط التطبيق (مدمجة داخل التطبيق، تعمل بدون إنترنت).
class AppFonts {
  AppFonts._();

  /// خط الواجهة.
  static const String ui = 'Tajawal';

  /// خط النصوص الشرعية (الآيات والأدعية).
  static const String scripture = 'Amiri';

  /// خط المصحف (مصمم للرسم العثماني).
  static const String quran = 'AmiriQuran';
}

/// اختيارات شكل التطبيق في الإعدادات، بالترتيب.
List<(String, String)> get themeModeOptions => <(String, String)>[
  ('system', tr('تلقائي (حسب الموبايل)')),
  ('light', tr('نهاري')),
  ('dark', tr('ليلي')),
];

/// يحوّل الإعداد المحفوظ لـ [ThemeMode]؛ أي قيمة مش معروفة = حسب الموبايل.
ThemeMode themeModeFromSetting(String value) => switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.green,
      primary: AppColors.green,
      secondary: AppColors.gold,
      surface: AppColors.cream,
      brightness: Brightness.light,
    );
    return _base(scheme).copyWith(scaffoldBackgroundColor: AppColors.cream);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.green,
      primary: AppColors.goldSoft,
      secondary: AppColors.gold,
      surface: AppColors.nightBg,
      brightness: Brightness.dark,
    );
    return _base(scheme).copyWith(scaffoldBackgroundColor: AppColors.nightBg);
  }

  static ThemeData _base(ColorScheme scheme) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: AppFonts.ui,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.primary,
        elevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: AppFonts.ui,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: scheme.primary,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          textStyle: const TextStyle(
            fontFamily: AppFonts.ui,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        filled: true,
      ),
    );
  }
}
