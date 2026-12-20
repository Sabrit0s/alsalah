import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/theme/app_theme.dart';
import '../../quran/domain/quran_models.dart';
import '../data/duas_repository.dart';
import '../../../core/i18n/tr.dart';

/// أسماء الله الحسنى.
class NamesScreen extends StatelessWidget {
  const NamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('أسماء الله الحسنى'))),
      body: Directionality(textDirection: TextDirection.rtl, child: FutureBuilder<List<String>>(
        future: DuasRepository.names(),
        builder: (context, snap) {
          final names = snap.data;
          if (names == null) return const Center(child: CircularProgressIndicator());
          return LayoutBuilder(
            builder: (context, box) => GridView.builder(
              padding: readableInsets(context, const EdgeInsets.all(12)),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: box.maxWidth >= 540 ? 4 : 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.4,
              ),
              itemCount: names.length,
              itemBuilder: (context, i) => Container(
                decoration: BoxDecoration(
                  color: AppColors.green,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.gold, width: 1),
                ),
                alignment: Alignment.center,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      names[i],
                      style: const TextStyle(
                        fontFamily: AppFonts.scripture,
                        color: AppColors.gold,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      toArabicDigits(i + 1),
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      )),
    );
  }
}
