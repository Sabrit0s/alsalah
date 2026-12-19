import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../quran/domain/quran_models.dart';
import '../../../core/utils/time_format.dart';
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
                        style: const TextStyle(
                          color: AppColors.gold,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (p.currentAya != null)
                        Text(
                          [
                            if (p.suraName != null) 'سورة ${p.suraName}',
                            'آية ${toArabicDigits(p.currentAya!)}',
                          ].join(' — '),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      if (_status(p) case final status?)
                        Text(
                          status,
                          style: const TextStyle(
                            color: AppColors.gold,
                            fontSize: 12,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'التكرار ومؤقّت النوم',
                  icon: Icon(
                    p.repeatAya
                        ? Icons.repeat_one_on
                        : p.repeatAll
                        ? Icons.repeat_on
                        : p.sleepMode != SleepMode.off
                        ? Icons.bedtime
                        : Icons.more_vert,
                    color:
                        p.repeatAya ||
                            p.repeatAll ||
                            p.sleepMode != SleepMode.off
                        ? AppColors.gold
                        : Colors.white,
                  ),
                  onSelected: (v) => _onMenu(context, p, v),
                  itemBuilder: (_) => [
                    CheckedPopupMenuItem(
                      value: 'aya',
                      checked: p.repeatAya,
                      child: const Text('تكرار الآية'),
                    ),
                    CheckedPopupMenuItem(
                      value: 'all',
                      checked: p.repeatAll,
                      child: Text(
                        p.queueTitle == null ? 'تكرار السورة' : 'تكرار القايمة',
                      ),
                    ),
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      value: 'sleep',
                      child: Text(
                        p.sleepMode == SleepMode.off
                            ? 'مؤقّت النوم'
                            : 'مؤقّت النوم (شغّال)',
                      ),
                    ),
                  ],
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

/// سطر صغير تحت اسم السورة: اسم القايمة ومؤقّت النوم.
String? _status(QuranPlayer p) {
  final parts = <String>[
    if (p.queueTitle != null) p.queueTitle!,
    if (p.sleepMode == SleepMode.suraEnd) 'هيقف آخر السورة',
    if (p.sleepMode == SleepMode.minutes && p.sleepAt != null)
      'هيقف الساعة ${formatTime(p.sleepAt!)}',
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

Future<void> _onMenu(BuildContext context, QuranPlayer p, String v) async {
  switch (v) {
    case 'aya':
      await p.toggleRepeat();
    case 'all':
      await p.setRepeatAll(!p.repeatAll);
    case 'sleep':
      final picked = await showModalBottomSheet<int>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'وقّف التلاوة بعد',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              for (final m in const [15, 30, 45, 60])
                ListTile(
                  leading: const Icon(Icons.timer_outlined),
                  title: Text('${toArabicDigits(m)} دقيقة'),
                  onTap: () => Navigator.pop(ctx, m),
                ),
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('آخر السورة'),
                onTap: () => Navigator.pop(ctx, 0),
              ),
              if (p.sleepMode != SleepMode.off)
                ListTile(
                  leading: const Icon(Icons.close),
                  title: const Text('إلغاء المؤقّت'),
                  onTap: () => Navigator.pop(ctx, -1),
                ),
            ],
          ),
        ),
      );
      if (picked == null) return;
      p.setSleep(picked < 0 ? null : picked);
  }
}
