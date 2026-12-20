import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../data/adhkar_repository.dart';
import 'adhkar_reader_screen.dart';
import 'tasbih_screen.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/i18n/tr.dart';

class AdhkarHomeScreen extends StatelessWidget {
  const AdhkarHomeScreen({super.key});

  /// الصباح قبل العصر، والمساء بعده (اقتراح بس، المستخدم يختار براحته).
  AdhkarSection get _suggested =>
      DateTime.now().hour < 15 ? AdhkarSection.morning : AdhkarSection.evening;

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final suggested = _suggested;

    return Scaffold(
      appBar: AppBar(title: Text(tr('الأذكار'))),
      body: ListView(
        padding: readableInsets(context, const EdgeInsets.all(20)),
        children: [
          // اقتراح حسب الوقت
          InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () =>
                _open(context, AdhkarReaderScreen(section: suggested)),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.green, AppColors.greenLight],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  Text(suggested.emoji, style: const TextStyle(fontSize: 40)),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('وقتها دلوقتي'),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.75),
                          ),
                        ),
                        Text(
                          suggested.title,
                          style: const TextStyle(
                            color: AppColors.gold,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Colors.white),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          for (final s in AdhkarSection.values)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                leading: Text(s.emoji, style: const TextStyle(fontSize: 28)),
                title: Text(
                  s.title,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(context, AdhkarReaderScreen(section: s)),
              ),
            ),
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              leading: const Text('📿', style: TextStyle(fontSize: 28)),
              title: Text(
                tr('السبحة'),
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(context, const TasbihScreen()),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            tr('الأذكار من كتاب "حصن المسلم" للشيخ سعيد بن علي بن وهف القحطاني رحمه الله، ومع كل ذكر مصدره.'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
