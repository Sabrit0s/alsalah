import 'dart:async';

import 'package:adhan/adhan.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/tr.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/settings/settings_service.dart';
import '../../../core/utils/time_format.dart';
import '../domain/prayer_times_service.dart';

/// طريقة حساب المواقيت: الطريقة، ومذهب العصر، وتعديل بالدقايق لكل صلاة،
/// ومعاينة مواعيد النهارده وهي بتتغير.
class PrayerCalcScreen extends StatefulWidget {
  const PrayerCalcScreen({super.key});

  @override
  State<PrayerCalcScreen> createState() => _PrayerCalcScreenState();
}

class _PrayerCalcScreenState extends State<PrayerCalcScreen> {
  SettingsService get _s => SettingsService.instance;
  late PrayerCalcConfig _c = _s.prayerCalc;
  Timer? _reschedule;

  @override
  void dispose() {
    // لو فيه تغيير لسه ما اتجدولش، نجدوله دلوقتي.
    if (_reschedule?.isActive ?? false) {
      _reschedule!.cancel();
      _rescheduleNow();
    }
    super.dispose();
  }

  Future<void> _set(PrayerCalcConfig c) async {
    setState(() => _c = c);
    await _s.setPrayerCalc(c);
    // الإشعارات بتتجدول بعد ما المستخدم يخلص تعديل، مش مع كل ضغطة.
    _reschedule?.cancel();
    _reschedule = Timer(const Duration(milliseconds: 900), _rescheduleNow);
  }

  static Future<void> _rescheduleNow() async {
    try {
      await NotificationService.instance.rescheduleAll();
    } catch (e) {
      debugPrint('Reschedule after calc change failed: $e');
    }
  }

  void _offset(Prayer p, int delta) {
    final m = Map<Prayer, int>.of(_c.offsets);
    final v = ((m[p] ?? 0) + delta)
        .clamp(-PrayerCalcConfig.maxOffset, PrayerCalcConfig.maxOffset);
    if (v == 0) {
      m.remove(p);
    } else {
      m[p] = v;
    }
    _set(_c.copyWith(offsets: m));
  }

  String _signed(int v) => v == 0
      ? tr('من غير تعديل')
      : v > 0
          ? trf('+{0} دقيقة', [v])
          : trf('{0} دقيقة', [v]);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = _s.hasLocation
        ? PrayerTimesService(_s.latitude!, _s.longitude!, config: _c)
        : null;
    final today = service?.slotsFor(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('طريقة حساب المواقيت')),
        actions: [
          if (!_c.isDefault)
            TextButton(
              onPressed: () => _set(const PrayerCalcConfig()),
              child: Text(tr('الافتراضي')),
            ),
        ],
      ),
      body: ListView(
        padding: readableInsets(context, const EdgeInsets.fromLTRB(16, 8, 16, 24)),
        children: [
          if (today != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  alignment: WrapAlignment.spaceAround,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    for (final s in today)
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(s.nameAr, style: theme.textTheme.labelMedium),
                          Text(
                            formatTime(s.time),
                            style: theme.textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            )
          else
            Text(tr('حدّد موقعك من الإعدادات علشان تشوف المواعيد هنا.')),
          const SizedBox(height: 16),
          Text(tr('الطريقة'), style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            tr('اختار الطريقة المعتمدة في بلدك. في مصر: الهيئة المصرية العامة للمساحة.'),
            style: theme.textTheme.bodySmall,
          ),
          RadioGroup<CalculationMethod>(
            groupValue: _c.method,
            onChanged: (m) {
              if (m != null) _set(_c.copyWith(method: m));
            },
            child: Column(
              children: [
                for (final m in PrayerCalcConfig.methods)
                  RadioListTile<CalculationMethod>(
                    value: m,
                    contentPadding: EdgeInsets.zero,
                    title: Text(PrayerCalcConfig.methodName(m)),
                    subtitle: Text(PrayerCalcConfig.methodAngles(m)),
                  ),
              ],
            ),
          ),
          const Divider(height: 24),
          Text(tr('وقت العصر'), style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: false, label: Text(tr('الجمهور'))),
                ButtonSegment(value: true, label: Text(tr('الحنفي'))),
              ],
              selected: {_c.hanafiAsr},
              onSelectionChanged: (v) => _set(_c.copyWith(hanafiAsr: v.first)),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _c.hanafiAsr
                ? tr('العصر لما ظل الشيء يبقى مثليه (المذهب الحنفي).')
                : tr('العصر لما ظل الشيء يبقى مثله (الشافعي والمالكي والحنبلي).'),
            style: theme.textTheme.bodySmall,
          ),
          const Divider(height: 24),
          Text(tr('تعديل بالدقايق'), style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            tr('لو مواعيد المسجد اللي جنبك بتفرق دقيقة أو اتنين، ظبّطها هنا.'),
            style: theme.textTheme.bodySmall,
          ),
          for (final p in PrayerTimesService.displayOrder)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(prayerNameAr(p)),
              subtitle: Text(_signed(_c.offsets[p] ?? 0)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: tr('دقيقة أقل'),
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: (_c.offsets[p] ?? 0) > -PrayerCalcConfig.maxOffset
                        ? () => _offset(p, -1)
                        : null,
                  ),
                  IconButton(
                    tooltip: tr('دقيقة زيادة'),
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: (_c.offsets[p] ?? 0) < PrayerCalcConfig.maxOffset
                        ? () => _offset(p, 1)
                        : null,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
