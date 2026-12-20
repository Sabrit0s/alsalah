import 'package:material_ui/material_ui.dart';

import '../../../core/location/location_service.dart';
import '../../../core/settings/settings_service.dart';
import '../../prayer_times/data/egypt_cities.dart';
import '../../../core/i18n/tr.dart';

/// اختيار الموقع: GPS أو محافظة من القائمة.
/// يُستخدم في صفحة الترحيب وفي الإعدادات.
class LocationPicker extends StatefulWidget {
  const LocationPicker({super.key, this.onSaved});

  final VoidCallback? onSaved;

  @override
  State<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<LocationPicker> {
  bool _locating = false;
  String? _error;

  SettingsService get _s => SettingsService.instance;

  /// آخر مكان اتحدد بالـ GPS في الشاشة دي (علشان نوريه للمستخدم يتأكد منه).
  LocationFix? _fix;

  Future<void> _useGps() async {
    setState(() {
      _locating = true;
      _error = null;
    });
    try {
      final fix = await LocationService.current();
      await _s.setLocation(
        latitude: fix.latitude,
        longitude: fix.longitude,
        cityName: 'موقعي الحالي',
      );
      if (mounted) setState(() => _fix = fix);
      widget.onSaved?.call();
    } on LocationFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = tr('معرفناش نحدد الموقع. اختار محافظتك من القائمة.'));
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _pickCity(City c) async {
    _fix = null;
    await _s.setLocation(
      latitude: c.latitude,
      longitude: c.longitude,
      cityName: c.name,
    );
    if (mounted) setState(() => _error = null);
    widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = egyptCities
        .where((c) => c.name == _s.cityName)
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: _locating ? null : _useGps,
          icon: _locating
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.my_location),
          label: Text(_locating ? tr('جاري تحديد الموقع...') : tr('حدد موقعي تلقائيًا')),
        ),
        const SizedBox(height: 16),
        Text(tr('أو اختار محافظتك:'), style: theme.textTheme.bodyMedium),
        const SizedBox(height: 8),
        DropdownButtonFormField<City>(
          initialValue: selected,
          isExpanded: true,
          hint: Text(tr('اختار المحافظة')),
          items: [
            for (final c in egyptCities)
              DropdownMenuItem(value: c, child: Text(tr(c.name))),
          ],
          onChanged: (c) {
            if (c != null) _pickCity(c);
          },
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        ],
        if (_s.hasLocation && _error == null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.check_circle, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(trf('تم: {0}', [_s.cityName == null ? tr('موقعك') : tr(_s.cityName!)]))),
            ],
          ),
          if (_fix case final fix?) ...[
            const SizedBox(height: 4),
            Text(describeFix(fix), style: theme.textTheme.bodySmall),
            if (fix.approximate || fix.accuracyMeters > 1000) ...[
              const SizedBox(height: 8),
              Text(
                fix.approximate
                    ? tr('انت سمحت بالموقع التقريبي بس، فالمكان ممكن يبعد كيلومترات. للمواقيت ده كفاية، بس لأقرب مسجد اختار "الموقع الدقيق".')
                    : tr('الموبايل حدد مكانك بدقة ضعيفة. جرّب تاني جنب شباك أو والواي فاي مفتوح.'),
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
              ),
              if (fix.approximate)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: LocationService.openSettings,
                    icon: const Icon(Icons.gps_fixed),
                    label: Text(tr('افتح إذن الموقع')),
                  ),
                ),
            ],
          ],
        ],
        const SizedBox(height: 12),
        Text(
          tr('🔒 موقعك بيُستخدم لحساب المواقيت على الموبايل بس، ومش بيتبعت لأي مكان.'),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
