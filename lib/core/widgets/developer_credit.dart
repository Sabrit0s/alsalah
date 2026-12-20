import 'package:material_ui/material_ui.dart';

import '../i18n/tr.dart';

/// اسم المطور بالعربي (والإنجليزي من الترجمة).
const String kDeveloperName = 'م. أحمد محمد صبري';

/// سطر حقوق النشر: "© 2026 م. أحمد محمد صبري". حقوق التطبيق وتصميمه؛
/// القرآن والحديث والتلاوات بأسماء مصادرها في "عن الصلاح".
String developerCopyright() => '© 2026 ${tr(kDeveloperName)}';

/// سطر هادي في آخر الشاشة فيه حقوق النشر.
class DeveloperCredit extends StatelessWidget {
  const DeveloperCredit({super.key, this.padding = const EdgeInsets.fromLTRB(16, 20, 16, 12)});

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: padding,
      child: Text(
        developerCopyright(),
        textAlign: TextAlign.center,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
