import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/tr.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/settings/settings_service.dart';
import '../../../core/share/share_image.dart';
import '../../../core/theme/app_theme.dart';
import '../../hijri/domain/hijri_date.dart';
import '../../quran/domain/quran_models.dart';
import '../domain/prayer_times_service.dart';

/// جدول مواقيت الشهر كامل حسب موقعك، وتقدر تشاركه أو تطبعه كصورة.
class MonthlyTimetableScreen extends StatefulWidget {
  const MonthlyTimetableScreen({super.key, this.today});

  final DateTime? today;

  @override
  State<MonthlyTimetableScreen> createState() => _MonthlyTimetableScreenState();
}

/// صف يوم واحد: التاريخ ومواعيد الست أوقات.
class TimetableDay {
  const TimetableDay(this.date, this.times);
  final DateTime date;
  final List<DateTime> times;
}

/// مواعيد كل أيام الشهر (الفجر، الشروق، الظهر، العصر، المغرب، العشاء).
List<TimetableDay> monthTimetable(PrayerTimesService service, int year, int month) {
  final days = DateTime(year, month + 1, 0).day;
  return [
    for (var d = 1; d <= days; d++)
      () {
        final date = DateTime(year, month, d);
        final t = service.timesFor(date);
        return TimetableDay(date, [t.fajr, t.sunrise, t.dhuhr, t.asr, t.maghrib, t.isha]);
      }(),
  ];
}

/// "5:14" من غير ص/م عشان الجدول يبقى مقروء (العمود نفسه بيقول الصبح ولا بالليل).
String shortTime(DateTime t) {
  final l = t.toLocal();
  var h = l.hour % 12;
  if (h == 0) h = 12;
  final m = l.minute.toString().padLeft(2, '0');
  return AppLang.isEnglish ? '$h:$m' : '${toArabicDigits(h)}:${m.split('').map((c) => toArabicDigits(int.parse(c))).join()}';
}

class _MonthlyTimetableScreenState extends State<MonthlyTimetableScreen> {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final now = widget.today ?? DateTime.now();
    _month = DateTime(now.year, now.month);
  }

  void _shift(int by) => setState(() => _month = DateTime(_month.year, _month.month + by));

  List<String> get _headers =>
      [tr('اليوم'), tr('الفجر'), tr('الشروق'), tr('الظهر'), tr('العصر'), tr('المغرب'), tr('العشاء')];

  String get _place {
    final s = SettingsService.instance;
    return s.cityName == null ? tr('موقعك') : tr(s.cityName!);
  }

  String get _title =>
      trf('مواقيت الصلاة — {0} {1}', [gregorianMonthNames[_month.month - 1], toArabicDigits(_month.year)]);

  Widget _table(BuildContext context, List<TimetableDay> rows, DateTime today, {bool compact = false}) {
    final theme = Theme.of(context);
    final size = compact ? 10.5 : 13.0;
    Widget cell(String t, {bool bold = false, Color? color}) => Padding(
          padding: EdgeInsets.symmetric(vertical: compact ? 3 : 7),
          child: Text(
            t,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: size, fontWeight: bold ? FontWeight.w700 : null, color: color),
          ),
        );
    return Table(
      columnWidths: const {0: FlexColumnWidth(1.5)},
      border: TableBorder(horizontalInside: BorderSide(color: theme.dividerColor, width: 0.5)),
      children: [
        TableRow(
          decoration: BoxDecoration(color: theme.colorScheme.surfaceContainerHighest),
          children: [for (final h in _headers) cell(h, bold: true)],
        ),
        for (final r in rows)
          TableRow(
            decoration: BoxDecoration(
              color: _sameDay(r.date, today) ? AppColors.gold.withValues(alpha: 0.2) : null,
            ),
            children: [
              cell('${toArabicDigits(r.date.day)} ${weekdayName(r.date)}',
                  color: r.date.weekday == DateTime.friday ? AppColors.gold : null),
              for (final t in r.times) cell(shortTime(t)),
            ],
          ),
      ],
    );
  }

  void _share(List<TimetableDay> rows, DateTime today) {
    showShareImageDialog(
      context,
      fileName: 'alsalah-${_month.year}-${_month.month}',
      text: _title,
      card: Builder(
        builder: (context) => Container(
          color: Theme.of(context).colorScheme.surface,
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              Text('$_place • ${PrayerCalcConfig.methodName(PrayerCalcConfig.active.method)}',
                  style: const TextStyle(fontSize: 11)),
              const SizedBox(height: 6),
              _table(context, rows, today, compact: true),
              const SizedBox(height: 6),
              Text(tr('من تطبيق الصلاح'), style: const TextStyle(fontSize: 10, color: AppColors.gold)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = SettingsService.instance;
    final today = widget.today ?? DateTime.now();
    if (!s.hasLocation) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('مواقيت الشهر'))),
        body: Center(child: Text(tr('حدد موقعك من الإعدادات الأول'))),
      );
    }
    final rows = monthTimetable(PrayerTimesService(s.latitude!, s.longitude!), _month.year, _month.month);
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('مواقيت الشهر')),
        actions: [
          IconButton(
            tooltip: tr('مشاركة أو طباعة'),
            icon: const Icon(Icons.share_outlined),
            onPressed: () => _share(rows, today),
          ),
        ],
      ),
      body: ListView(
        padding: readableInsets(context, const EdgeInsets.all(8)),
        children: [
          Row(
            children: [
              IconButton(
                tooltip: tr('الشهر اللي فات'),
                icon: const Icon(Icons.chevron_right),
                onPressed: () => _shift(-1),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '${gregorianMonthNames[_month.month - 1]} ${toArabicDigits(_month.year)}',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(_place, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              IconButton(
                tooltip: tr('الشهر الجاي'),
                icon: const Icon(Icons.chevron_left),
                onPressed: () => _shift(1),
              ),
            ],
          ),
          _table(context, rows, today),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              trf('محسوبة بطريقة {0}. لمشاركة الجدول أو طباعته اضغط زرار المشاركة فوق.', [PrayerCalcConfig.methodName(PrayerCalcConfig.active.method)]),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
