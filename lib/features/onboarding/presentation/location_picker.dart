import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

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

  Future<void> _useGps() async {
    setState(() {
      _locating = true;
      _error = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw tr('خدمة الموقع مقفولة. افتحها من إعدادات الموبايل، أو اختار محافظتك من القائمة.');
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        throw tr('مفيش إذن للموقع. تقدر تختار محافظتك من القائمة.');
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 25),
        ),
      );
      await _s.setLocation(
        latitude: pos.latitude,
        longitude: pos.longitude,
        cityName: 'موقعي الحالي',
      );
      widget.onSaved?.call();
    } catch (e) {
      setState(() => _error = e is String
          ? e
          : tr('معرفناش نحدد الموقع. اختار محافظتك من القائمة.'));
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _pickCity(City c) async {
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
