import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../quran/domain/quran_models.dart' show toArabicDigits;
import '../domain/hijri_date.dart';
import '../../../core/i18n/tr.dart';

/// التقويم الهجري: شهر هجري كامل وجنب كل يوم التاريخ الميلادي،
/// ومعلّم عليه رمضان والعيدين ويوم عرفة.
class HijriCalendarScreen extends StatefulWidget {
  const HijriCalendarScreen({super.key, this.today});

  /// للاختبارات بس، عشان نثبّت النهارده.
  final DateTime? today;

  @override
  State<HijriCalendarScreen> createState() => _HijriCalendarScreenState();
}

class _HijriCalendarScreenState extends State<HijriCalendarScreen> {
  SettingsService get _s => SettingsService.instance;

  late DateTime _today;
  late int _year;
  late int _month;

  @override
  void initState() {
    super.initState();
    final now = widget.today ?? DateTime.now();
    _today = DateTime(now.year, now.month, now.day);
    _goToToday();
    _s.addListener(_onSettings);
  }

  @override
  void dispose() {
    _s.removeListener(_onSettings);
    super.dispose();
  }

  void _onSettings() {
    if (mounted) setState(_goToToday);
  }

  void _goToToday() {
    final h = hijriFromGregorian(_today, adjust: _s.hijriAdjust);
    _year = h.year;
    _month = h.month;
  }

  void _shift(int by) {
    final (y, m) = shiftHijriMonth(_year, _month, by);
    setState(() {
      _year = y;
      _month = m;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final adjust = _s.hijriAdjust;
    final todayHijri = hijriFromGregorian(_today, adjust: adjust);
    final length = hijriMonthLength(_year, _month);
    final first = gregorianFromHijri(_year, _month, 1, adjust: adjust);
    final last = DateTime(first.year, first.month, first.day + length - 1);
    final blanks = leadingBlanksFromSaturday(first);
    final occasions = <(String, DateTime)>[
      for (var d = 1; d <= length; d++)
        if (hijriOccasion(HijriDate(_year, _month, d)) case final name?)
          (name, DateTime(first.year, first.month, first.day + d - 1)),
    ];
    final atStart = _year == kHijriMinYear && _month == 1;
    final atEnd = _year == kHijriMaxYear && _month == 12;
    final showingToday =
        _year == todayHijri.year && _month == todayHijri.month;

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('التقويم الهجري')),
        actions: [
          if (!showingToday)
            IconButton(
              tooltip: tr('الشهر الحالي'),
              icon: const Icon(Icons.today_outlined),
              onPressed: () => setState(_goToToday),
            ),
        ],
      ),
      body: ListView(
        padding: readableInsets(context, const EdgeInsets.all(16)),
        children: [
          _TodayCard(today: _today, hijri: todayHijri),
          const SizedBox(height: 16),
          Row(
            children: [
              IconButton(
                tooltip: tr('الشهر اللي قبله'),
                icon: const Icon(Icons.chevron_left),
                onPressed: atStart ? null : () => _shift(-1),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      trf('{0} {1} هـ', [hijriMonthNames[_month - 1], toArabicDigits(_year)]),
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      _gregorianSpan(first, last),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: tr('الشهر اللي بعده'),
                icon: const Icon(Icons.chevron_right),
                onPressed: atEnd ? null : () => _shift(1),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final name in weekHeaderFromSaturday)
                Expanded(
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            childAspectRatio: 0.9,
            children: [
              for (var i = 0; i < blanks; i++) const SizedBox.shrink(),
              for (var d = 1; d <= length; d++)
                _DayCell(
                  hijri: HijriDate(_year, _month, d),
                  gregorian:
                      DateTime(first.year, first.month, first.day + d - 1),
                  isToday: todayHijri == HijriDate(_year, _month, d),
                ),
            ],
          ),
          if (_month == 9 || occasions.isNotEmpty) ...[
            const SizedBox(height: 16),
            if (_month == 9)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.nights_stay_outlined,
                    color: AppColors.gold),
                title: Text(tr('شهر رمضان')),
                subtitle: Text(
                  trf('{0} يوم بالحساب، من {1}', [toArabicDigits(length), formatGregorian(first)]),
                ),
              ),
            for (final (name, date) in occasions)
              if (name != tr('أول رمضان'))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.star_outline,
                      color: AppColors.gold),
                  title: Text(name),
                  subtitle:
                      Text('${weekdayName(date)} ${formatGregorian(date)}'),
                ),
          ],
          const SizedBox(height: 12),
          Text(
            trf('الحساب بتقويم أم القرى، وممكن يفرق يوم عن الرؤية المعلنة في بلدك. تقدر تظبطه من الإعدادات، والتظبيط دلوقتي: {0}.', [hijriAdjustLabel(adjust)]),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.secondary,
            ),
          ),
        ],
      ),
    );
  }

  String _gregorianSpan(DateTime a, DateTime b) {
    String m(DateTime d) => gregorianMonthNames[d.month - 1];
    if (a.year != b.year) {
      return '${m(a)} ${toArabicDigits(a.year)} – ${m(b)} ${toArabicDigits(b.year)}';
    }
    if (a.month != b.month) {
      return '${m(a)} – ${m(b)} ${toArabicDigits(b.year)}';
    }
    return '${m(a)} ${toArabicDigits(a.year)}';
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.today, required this.hijri});

  final DateTime today;
  final HijriDate hijri;

  @override
  Widget build(BuildContext context) {
    final occasion = hijriOccasion(hijri);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.green, AppColors.greenLight],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            trf('النهارده {0}', [weekdayName(today)]),
            style: TextStyle(color: Colors.white.withValues(alpha: 0.75)),
          ),
          const SizedBox(height: 6),
          Text(
            formatHijri(hijri),
            style: const TextStyle(
              color: AppColors.gold,
              fontSize: 26,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            formatGregorian(today),
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
          if (occasion != null) ...[
            const SizedBox(height: 8),
            Text(
              occasion,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.hijri,
    required this.gregorian,
    required this.isToday,
  });

  final HijriDate hijri;
  final DateTime gregorian;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final occasion = hijriOccasion(hijri);
    final Color background;
    final Color foreground;
    if (isToday) {
      background = scheme.primary;
      foreground = scheme.onPrimary;
    } else if (isRamadan(hijri)) {
      background = AppColors.gold.withValues(alpha: 0.18);
      foreground = scheme.onSurface;
    } else {
      background = scheme.surfaceContainerHighest.withValues(alpha: 0.5);
      foreground = scheme.onSurface;
    }
    final label = '${toArabicDigits(hijri.day)} ${hijri.monthName}'
        '${occasion == null ? '' : '${tr('، ')}$occasion'}';
    return Semantics(
      label: trf('{0}، {1}', [label, formatGregorian(gregorian)]),
      excludeSemantics: true,
      child: Tooltip(
        message: occasion ?? formatGregorian(gregorian),
        child: Container(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(10),
            border: occasion == null
                ? null
                : Border.all(color: AppColors.gold, width: 2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                toArabicDigits(hijri.day),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                toArabicDigits(gregorian.day),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: foreground.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
