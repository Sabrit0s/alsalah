import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/time_format.dart';
import '../../hijri/domain/hijri_date.dart';
import '../../prayer_times/domain/prayer_times_service.dart';
import '../../quran/domain/quran_models.dart';
import '../domain/ramadan_plan.dart';
import '../../../core/i18n/tr.dart';

/// إمساكية رمضان: الإمساك والفجر والمغرب لكل يوم، حسب موقعك.
class ImsakiyaScreen extends StatelessWidget {
  const ImsakiyaScreen({super.key, this.today});

  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    final s = SettingsService.instance;
    final now = today ?? DateTime.now();
    final theme = Theme.of(context);
    final (year, first, length) = upcomingRamadan(now, adjust: s.hijriAdjust);
    final until = daysUntilRamadan(now, first);

    return Scaffold(
      appBar: AppBar(title: Text(trf('إمساكية رمضان {0} هـ', [toArabicDigits(year)]))),
      body: !s.hasLocation
          ? Center(child: Text(tr('حدد موقعك من الإعدادات عشان نحسب الإمساكية')))
          : ListView(
              padding: readableInsets(context, const EdgeInsets.all(12)),
              children: [
                Card(
                  color: AppColors.green,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      until > 0
                          ? trf('باقي {0} يوم على رمضان، أوله يوم {1} {2}', [toArabicDigits(until), weekdayName(first), formatGregorian(first)])
                          : tr('رمضان كريم 🌙'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.gold, fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                  child: Text(
                    trf('المواعيد لـ {0}، والإمساك قبل الفجر بـ {1} دقايق احتياطًا. أول الشهر بالحساب (أم القرى)، وممكن يتغير يوم حسب رؤية الهلال، وتقدر تظبطه من إعدادات التقويم الهجري.', [s.cityName == null ? tr('موقعك') : tr(s.cityName!), toArabicDigits(kImsakMinutesBeforeFajr)]),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                _Row(
                  cells: [tr('اليوم'), tr('التاريخ'), tr('الإمساك'), tr('الفجر'), tr('المغرب')],
                  header: true,
                ),
                for (final d in imsakiya(PrayerTimesService(s.latitude!, s.longitude!), first, length))
                  _Row(
                    highlight: _sameDay(d.date, now),
                    cells: [
                      toArabicDigits(d.day),
                      '${weekdayName(d.date)} ${d.date.day}/${d.date.month}',
                      formatTime(d.imsak),
                      formatTime(d.fajr),
                      formatTime(d.maghrib),
                    ],
                  ),
              ],
            ),
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _Row extends StatelessWidget {
  const _Row({required this.cells, this.header = false, this.highlight = false});
  final List<String> cells;
  final bool header;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = header
        ? theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)
        : theme.textTheme.bodyMedium;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        color: highlight
            ? AppColors.gold.withValues(alpha: 0.18)
            : header
                ? theme.colorScheme.surfaceContainerHighest
                : null,
        border: Border(bottom: BorderSide(color: theme.dividerColor, width: 0.5)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < cells.length; i++)
            Expanded(
              flex: i == 1 ? 3 : 2,
              child: Text(cells[i], textAlign: TextAlign.center, style: style),
            ),
        ],
      ),
    );
  }
}
