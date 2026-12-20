import 'package:material_ui/material_ui.dart';

import '../../../core/notifications/notification_service.dart';
import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../home/presentation/home_screen.dart';
import 'location_picker.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/i18n/tr.dart';

/// صفحة الترحيب: تظهر مرة واحدة في أول تشغيل.
/// الاسم ← النوع ← الموقع ← الإشعارات.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  final _nameCtrl = TextEditingController(
    text: SettingsService.instance.userName ?? '',
  );
  int _index = 0;
  Gender? _gender = SettingsService.instance.gender;

  static const int _count = 4;

  SettingsService get _s => SettingsService.instance;

  @override
  void dispose() {
    _pages.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    FocusScope.of(context).unfocus();
    if (_index == 0) await _s.setUserName(_nameCtrl.text);
    if (_index == 1) await _s.setGender(_gender);
    if (_index < _count - 1) {
      await _pages.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
    } else {
      await _finish();
    }
  }

  Future<void> _finish() async {
    await _s.setOnboarded();
    await NotificationService.instance.rescheduleAll();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
    );
  }

  Future<void> _enableNotifications() async {
    await NotificationService.instance.requestPermissions();
    await _finish();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (_index == 0)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  icon: const Icon(Icons.translate),
                  label: Text(AppLang.isEnglish ? 'العربية' : 'English'),
                  onPressed: () => SettingsService.instance
                      .setLanguage(AppLang.isEnglish ? 'ar' : 'en'),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                children: [
                  for (var i = 0; i < _count; i++)
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: i <= _index
                              ? AppColors.gold
                              : theme.colorScheme.outlineVariant,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) => setState(() => _index = i),
                children: [
                  _Step(
                    icon: Icons.waving_hand_outlined,
                    title: tr('أهلًا بيك في الصلاح'),
                    subtitle: tr('نحب نناديك بإيه؟'),
                    child: TextField(
                      controller: _nameCtrl,
                      textInputAction: TextInputAction.next,
                      maxLength: 30,
                      decoration: InputDecoration(
                        hintText: tr('اكتب اسمك (اختياري)'),
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      onSubmitted: (_) => _next(),
                    ),
                  ),
                  _Step(
                    icon: Icons.people_outline,
                    title: tr('عشان نكلمك صح'),
                    subtitle: tr('بنستخدمها في صيغة الإشعارات بس (اقرأ / اقرئي)'),
                    child: Row(
                      children: [
                        Expanded(
                          child: _ChoiceCard(
                            label: tr('ذكر'),
                            icon: Icons.man_outlined,
                            selected: _gender == Gender.male,
                            onTap: () => setState(() => _gender = Gender.male),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _ChoiceCard(
                            label: tr('أنثى'),
                            icon: Icons.woman_outlined,
                            selected: _gender == Gender.female,
                            onTap: () =>
                                setState(() => _gender = Gender.female),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _Step(
                    icon: Icons.location_on_outlined,
                    title: tr('مكانك فين؟'),
                    subtitle: tr('عشان نحسب مواقيت الصلاة بدقة'),
                    child: LocationPicker(onSaved: () => setState(() {})),
                  ),
                  _Step(
                    icon: Icons.notifications_active_outlined,
                    title: tr('التنبيهات'),
                    subtitle: trf('هنفكّرك بالأذان وبأذكار الصباح والمساء{0}', [_s.userName != null ? tr(' باسمك') : '']),
                    child: FilledButton.icon(
                      onPressed: _enableNotifications,
                      icon: const Icon(Icons.notifications_outlined),
                      label: Text(tr('فعّل التنبيهات')),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Row(
                children: [
                  if (_index > 0)
                    TextButton(
                      onPressed: () => _pages.previousPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOut,
                      ),
                      child: Text(tr('رجوع')),
                    ),
                  const Spacer(),
                  if (_index == 2 && !_s.hasLocation)
                    TextButton(onPressed: _next, child: Text(tr('تخطي')))
                  else
                    TextButton(
                      onPressed: _next,
                      child: Text(
                        _index == _count - 1 ? tr('مش دلوقتي') : tr('التالي'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: readableInsets(
        context,
        const EdgeInsets.fromLTRB(24, 48, 24, 24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(icon, size: 56, color: AppColors.gold),
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 32),
          child,
        ],
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.gold : theme.colorScheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
          color: selected ? AppColors.gold.withValues(alpha: 0.12) : null,
        ),
        child: Column(
          children: [
            Icon(icon, size: 40, color: theme.colorScheme.primary),
            const SizedBox(height: 8),
            Text(label, style: theme.textTheme.titleMedium),
          ],
        ),
      ),
    );
  }
}
