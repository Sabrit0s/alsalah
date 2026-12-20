import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../hijri/domain/hijri_date.dart';
import '../domain/fasting_plan.dart';
import '../../../core/i18n/tr.dart';

/// صيام التطوع: الأيام الجاية، والتذكير بالليل قبلها.
class FastingScreen extends StatefulWidget {
  const FastingScreen({super.key});

  @override
  State<FastingScreen> createState() => _FastingScreenState();
}

class _FastingScreenState extends State<FastingScreen> {
  SettingsService get _s => SettingsService.instance;

  Set<FastKind> get _kinds => FastKind.fromNames(_s.fastingKinds).toSet();

  Future<void> _apply(Future<void> Function() change) async {
    await change();
    await NotificationService.instance.rescheduleAll();
    if (mounted) setState(() {});
  }

  Future<void> _toggleKind(FastKind k, bool on) {
    final next = {..._kinds};
    on ? next.add(k) : next.remove(k);
    return _apply(() => _s.setFastingKinds([for (final x in next) x.name]));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kinds = _kinds;
    final now = DateTime.now();
    final upcoming = upcomingFasts(now, 60, kinds, adjust: _s.hijriAdjust);
    return Scaffold(
      appBar: AppBar(title: Text(tr('صيام التطوع'))),
      body: ListView(
        padding: readableInsets(context, const EdgeInsets.all(16)),
        children: [
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.notifications_active_outlined),
              title: Text(tr('ذكّرني بالليل قبل يوم الصيام')),
              subtitle: Text(trf('الساعة {0} بالليل', [kFastReminderHour - 12])),
              value: _s.fastingReminder,
              onChanged: (v) => _apply(() => _s.setFastingReminder(v)),
            ),
          ),
          const SizedBox(height: 8),
          for (final k in FastKind.values)
            CheckboxListTile(
              value: kinds.contains(k),
              onChanged: (v) => _toggleKind(k, v ?? false),
              title: Text(k.title),
              subtitle: Text(k.when),
            ),
          const SizedBox(height: 16),
          Text(tr('الأيام الجاية'), style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          if (upcoming.isEmpty)
            Text(tr('مفيش أيام في الشهرين الجايين من اللي اخترتهم.'), style: theme.textTheme.bodySmall),
          for (final (d, k) in upcoming.take(20))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                k == FastKind.mondayThursday ? Icons.event_repeat : Icons.star_outline,
                color: AppColors.gold,
              ),
              title: Text('${weekdayName(d)} ${formatGregorian(d)}'),
              subtitle: Text('${k.title} — ${formatHijri(hijriFromGregorian(d, adjust: _s.hijriAdjust))}'),
            ),
          const SizedBox(height: 16),
          Text(
            tr('رمضان والعيدين وأيام التشريق مش بيتذكّر فيهم بصيام تطوع. التواريخ الهجرية بالحساب (أم القرى) وممكن تفرق يوم عن الرؤية، وتقدر تظبطها من الإعدادات.'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
