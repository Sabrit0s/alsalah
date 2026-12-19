import 'package:adhan/adhan.dart';
import 'package:material_ui/material_ui.dart';

import '../../qibla/presentation/qibla_screen.dart';

import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/time_format.dart';
import '../domain/prayer_times_service.dart';
import '../../../core/layout/responsive.dart';
import '../../ramadan/presentation/imsakiya_screen.dart';

class PrayerTimesScreen extends StatelessWidget {
  const PrayerTimesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = SettingsService.instance;
    final theme = Theme.of(context);

    if (!s.hasLocation) {
      return Scaffold(
        appBar: AppBar(title: const Text('مواقيت الصلاة')),
        body: const Center(child: Text('حدد موقعك من الإعدادات الأول')),
      );
    }

    final now = DateTime.now();
    final service = PrayerTimesService(s.latitude!, s.longitude!);
    final slots = service.slotsFor(now);
    final next = service.nextPrayer(now);
    final qibla = Qibla(Coordinates(s.latitude!, s.longitude!)).direction;

    return Scaffold(
      appBar: AppBar(
        title: const Text('مواقيت الصلاة'),
        actions: [
          IconButton(
            tooltip: 'إمساكية رمضان',
            icon: const Icon(Icons.nightlight_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ImsakiyaScreen()),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: readableInsets(context, const EdgeInsets.all(20)),
        children: [
          Row(
            children: [
              Icon(Icons.location_on_outlined, color: theme.colorScheme.secondary),
              const SizedBox(width: 6),
              Text(s.cityName ?? 'موقعك', style: theme.textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 16),
          for (final slot in slots)
            _PrayerRow(
              slot: slot,
              isNext: slot.prayer == next.prayer &&
                  slot.time.day == next.time.day,
            ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.explore_outlined),
              title: const Text('اتجاه القبلة'),
              subtitle: Text(
                '${qibla.toStringAsFixed(1)}° من الشمال باتجاه عقارب الساعة',
              ),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const QiblaScreen()),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'طريقة الحساب: الهيئة المصرية العامة للمساحة',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _PrayerRow extends StatelessWidget {
  const _PrayerRow({required this.slot, required this.isNext});

  final PrayerSlot slot;
  final bool isNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: isNext
            ? AppColors.green
            : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Text(
            slot.nameAr,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: isNext ? AppColors.gold : null,
            ),
          ),
          const Spacer(),
          Text(
            formatTime(slot.time),
            style: TextStyle(
              fontSize: 18,
              color: isNext ? Colors.white : null,
            ),
          ),
        ],
      ),
    );
  }
}
