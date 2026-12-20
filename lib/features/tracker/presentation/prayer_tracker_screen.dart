import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/theme/app_theme.dart';
import '../../quran/domain/quran_models.dart';
import '../data/prayer_log_store.dart';
import '../domain/prayer_log.dart';
import '../../../core/i18n/tr.dart';

List<String> get _weekdays => [tr('الاتنين'), tr('التلات'), tr('الأربع'), tr('الخميس'), tr('الجمعة'), tr('السبت'), tr('الحد')];

Color markColor(PrayerMark m, ColorScheme c) => switch (m) {
      PrayerMark.mosque => AppColors.gold,
      PrayerMark.prayed => AppColors.greenLight,
      PrayerMark.madeUp => Colors.teal,
      PrayerMark.missed => c.error,
      PrayerMark.none => c.surfaceContainerHighest,
    };

IconData markIcon(PrayerMark m) => switch (m) {
      PrayerMark.mosque => Icons.mosque,
      PrayerMark.prayed => Icons.check,
      PrayerMark.madeUp => Icons.history,
      PrayerMark.missed => Icons.close,
      PrayerMark.none => Icons.remove,
    };

/// بيسأل المستخدم عن حالة صلاة.
Future<void> pickMark(BuildContext context, DateTime day, int prayer) async {
  final store = PrayerLogStore.instance;
  final current = store.log.mark(day, prayer);
  final picked = await showModalBottomSheet<PrayerMark>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            trf('صلاة {0} — {1} {2}/{3}', [kFivePrayers[prayer], _weekdays[day.weekday - 1], toArabicDigits(day.day), toArabicDigits(day.month)]),
            style: Theme.of(ctx).textTheme.titleMedium,
          ),
          for (final m in [
            PrayerMark.mosque,
            PrayerMark.prayed,
            PrayerMark.missed,
            if (current == PrayerMark.missed || current == PrayerMark.madeUp) PrayerMark.madeUp,
            PrayerMark.none,
          ])
            ListTile(
              leading: Icon(markIcon(m), color: m == PrayerMark.none ? null : markColor(m, Theme.of(ctx).colorScheme)),
              title: Text(m == PrayerMark.none ? tr('امسح العلامة') : m.label),
              trailing: m == current ? const Icon(Icons.radio_button_checked) : null,
              onTap: () => Navigator.pop(ctx, m),
            ),
        ],
      ),
    ),
  );
  if (picked != null) await store.set(day, prayer, picked);
}

/// صف الخمس صلوات ليوم واحد (بيتستخدم في الرئيسية وفي الشاشة).
class DayPrayersRow extends StatelessWidget {
  const DayPrayersRow({super.key, required this.day, this.compact = false});
  final DateTime day;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final store = PrayerLogStore.instance;
    final c = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final marks = store.log.marks(day);
        return Row(
          children: [
            for (var i = 0; i < 5; i++)
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => pickMark(context, day, i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: compact ? 15 : 18,
                          backgroundColor: markColor(marks[i], c),
                          child: Icon(
                            markIcon(marks[i]),
                            size: compact ? 16 : 20,
                            color: marks[i] == PrayerMark.none ? c.onSurfaceVariant : Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(kFivePrayers[i], style: Theme.of(context).textTheme.labelSmall),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// متابعة الصلوات: النهارده، والأسبوع، والفوايت.
class PrayerTrackerScreen extends StatelessWidget {
  const PrayerTrackerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = PrayerLogStore.instance;
    final theme = Theme.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = [for (var i = 6; i >= 0; i--) DateTime(today.year, today.month, today.day - i)];
    return Scaffold(
      appBar: AppBar(title: Text(tr('متابعة الصلوات'))),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final log = store.log;
          final week = log.stats(days.first, today);
          final streak = log.streak(today);
          final owed = log.outstanding();
          return ListView(
            padding: readableInsets(context, const EdgeInsets.all(16)),
            children: [
              Text(tr('النهارده'), style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: DayPrayersRow(day: today),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _Stat(label: tr('صلوات الأسبوع'), value: trf('{0} من {1}', [toArabicDigits(week.done), toArabicDigits(week.total)])),
                  _Stat(label: tr('في المسجد'), value: toArabicDigits(week.mosque)),
                  _Stat(label: tr('أيام كاملة ورا بعض'), value: toArabicDigits(streak)),
                ],
              ),
              const SizedBox(height: 16),
              Text(tr('آخر 7 أيام'), style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(tr('اضغط على أي صلاة عشان تغيّر علامتها.'), style: theme.textTheme.bodySmall),
              const SizedBox(height: 8),
              for (final d in days.reversed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 72,
                        child: Text(
                          d == today ? tr('النهارده') : '${_weekdays[d.weekday - 1]} ${toArabicDigits(d.day)}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      Expanded(child: DayPrayersRow(day: d, compact: true)),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              Text(tr('الصلوات اللي فاتتك'), style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              if (owed.isEmpty)
                Text(tr('مفيش صلوات عليك من اللي متعلّم عليها "فاتتني".'), style: theme.textTheme.bodySmall)
              else ...[
                Text(trf('{0} صلاة. لما تقضي واحدة دوس "قضيتها".', [toArabicDigits(owed.length)]),
                    style: theme.textTheme.bodySmall),
                for (final (d, i) in owed.take(30))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.close, color: theme.colorScheme.error),
                    title: Text('${kFivePrayers[i]} — ${_weekdays[d.weekday - 1]} ${toArabicDigits(d.day)}/${toArabicDigits(d.month)}'),
                    trailing: TextButton(
                      onPressed: () => store.set(d, i, PrayerMark.madeUp),
                      child: Text(tr('قضيتها')),
                    ),
                  ),
              ],
              const SizedBox(height: 16),
              Text(
                tr('السجل ده على موبايلك بس، ومحدش بيشوفه غيرك.'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Column(
            children: [
              Text(value, style: theme.textTheme.titleLarge?.copyWith(color: AppColors.gold)),
              const SizedBox(height: 4),
              Text(label, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
