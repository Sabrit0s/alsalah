import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../quran/domain/quran_models.dart';
import '../data/quran_player.dart';

/// شريط التحكم في التلاوة (تحت شاشة السورة).
class PlayerBar extends StatelessWidget {
  const PlayerBar({super.key});

  @override
  Widget build(BuildContext context) {
    final p = QuranPlayer.instance;
    return ListenableBuilder(
      listenable: p,
      builder: (context, _) {
        if (!p.hasSession) return const SizedBox.shrink();
        return SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: const BoxDecoration(
              color: AppColors.green,
              borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        p.reciterName ?? '',
                        style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700),
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (p.currentAya != null)
                        Text(
                          [
                            if (p.suraName != null) 'سورة ${p.suraName}',
                            'آية ${toArabicDigits(p.currentAya!)}',
                          ].join(' — '),
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'تكرار الآية',
                  onPressed: p.toggleRepeat,
                  icon: Icon(
                    p.repeatAya ? Icons.repeat_one_on : Icons.repeat_one,
                    color: p.repeatAya ? AppColors.gold : Colors.white,
                  ),
                ),
                // الأسهم معكوسة لأن الواجهة من اليمين للشمال.
                IconButton(
                  tooltip: 'الآية السابقة',
                  onPressed: p.previous,
                  icon: const Icon(Icons.skip_next, color: Colors.white),
                ),
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: AppColors.gold),
                  tooltip: p.isPlaying ? 'إيقاف مؤقت' : 'تشغيل',
                  onPressed: p.toggle,
                  icon: Icon(
                    p.isPlaying ? Icons.pause : Icons.play_arrow,
                    color: AppColors.green,
                  ),
                ),
                IconButton(
                  tooltip: 'الآية التالية',
                  onPressed: p.next,
                  icon: const Icon(Icons.skip_previous, color: Colors.white),
                ),
                IconButton(
                  tooltip: 'إيقاف',
                  onPressed: p.stop,
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
