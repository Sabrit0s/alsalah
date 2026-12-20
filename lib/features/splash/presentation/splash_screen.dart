import 'dart:async';
import '../../../core/i18n/tr.dart';

import 'package:material_ui/material_ui.dart';

import '../../../core/content/content_repository.dart';
import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../home/presentation/home_screen.dart';
import '../../onboarding/presentation/onboarding_screen.dart';

/// شاشة الإهداء: تظهر مع كل فتح للتطبيق.
/// صدقة جارية على روح المهندس صلاح سالم منصور.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  static const Duration displayDuration = Duration(seconds: 3);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  late final Future<(Dedication, AppInfo)> _content;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _content = (ContentRepository.dedication(), ContentRepository.appInfo()).wait;
    _timer = Timer(SplashScreen.displayDuration, _goNext);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _goNext() {
    if (!mounted) return;
    final next = SettingsService.instance.onboarded
        ? const HomeScreen()
        : const OnboardingScreen();
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => next,
        transitionsBuilder: (_, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 600),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.green,
      body: SafeArea(
        child: FutureBuilder<(Dedication, AppInfo)>(
          future: _content,
          builder: (context, snap) {
            if (!snap.hasData) return const SizedBox.shrink();
            final (d, info) = snap.data!;
            return TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 900),
              builder: (context, v, child) =>
                  Opacity(opacity: v, child: child),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  children: [
                    const Spacer(flex: 3),
                    Text(
                      d.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.goldSoft,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      d.name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.gold,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 28),
                    Container(width: 60, height: 1.5, color: AppColors.gold),
                    const SizedBox(height: 28),
                    for (final dua in d.duas) ...[
                      Text(
                        dua.text,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: AppFonts.scripture,
                          color: Colors.white,
                          fontSize: 21,
                          height: 1.9,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    const Spacer(flex: 4),
                    Text(
                      '${tr(info.developerLabel)}: ${tr(info.developer)}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
