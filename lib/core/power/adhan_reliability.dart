import 'package:material_ui/material_ui.dart';

import '../i18n/tr.dart';
import '../settings/settings_service.dart';
import '../theme/app_theme.dart';
import 'power_service.dart';

/// حالة الأذان مع توفير البطارية: كارت في الرئيسية لو محتاج، وسطر في الإعدادات.
class AdhanReliability extends StatefulWidget {
  const AdhanReliability({super.key, this.inSettings = false});

  /// في الإعدادات بيظهر دايمًا (بالحالة)، وفي الرئيسية بس لو فيه مشكلة.
  final bool inSettings;

  @override
  State<AdhanReliability> createState() => _AdhanReliabilityState();
}

class _AdhanReliabilityState extends State<AdhanReliability>
    with WidgetsBindingObserver {
  bool? _exempt;
  bool _autostart = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // لما يرجع من شاشة الإعدادات بتاعة الموبايل نشوف الحالة تاني.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final exempt = await PowerService.isExempt();
    final maker = await PowerService.manufacturer();
    if (!mounted) return;
    setState(() {
      _exempt = exempt;
      _autostart = PowerService.needsAutostart(maker);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = SettingsService.instance;
    final exempt = _exempt;
    if (!PowerService.supported || exempt == null) return const SizedBox.shrink();
    if (widget.inSettings) {
      return Column(
        children: [
          ListTile(
            leading: Icon(
              exempt ? Icons.battery_charging_full : Icons.battery_alert_outlined,
              color: exempt ? Colors.green : AppColors.gold,
            ),
            title: Text(tr('الأذان وتوفير البطارية')),
            subtitle: Text(exempt
                ? tr('التطبيق مستثنى من توفير البطارية، فالأذان هيوصل في ميعاده.')
                : tr('توفير البطارية ممكن يأخّر الأذان. اضغط هنا واختار "السماح".')),
            onTap: exempt ? null : PowerService.requestExemption,
          ),
          if (_autostart)
            ListTile(
              leading: const Icon(Icons.play_circle_outline),
              title: Text(tr('التشغيل التلقائي')),
              subtitle: Text(tr('في موبايلك لازم تفعّل "التشغيل التلقائي" للصلاح علشان التنبيهات تفضل شغالة.')),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: PowerService.openAutostart,
            ),
        ],
      );
    }
    if (exempt || !s.prayerAlerts || s.batteryTipDismissed) {
      return const SizedBox.shrink();
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.battery_alert_outlined, color: AppColors.gold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr('علشان الأذان يوصل في ميعاده، اسمح للصلاح يشتغل مع توفير البطارية.'),
                  ),
                ),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 4,
              children: [
                TextButton(
                  onPressed: () => s.setBatteryTipDismissed(true),
                  child: Text(tr('مش دلوقتي')),
                ),
                if (_autostart)
                  TextButton(
                    onPressed: PowerService.openAutostart,
                    child: Text(tr('التشغيل التلقائي')),
                  ),
                FilledButton(
                  onPressed: PowerService.requestExemption,
                  child: Text(tr('السماح')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
