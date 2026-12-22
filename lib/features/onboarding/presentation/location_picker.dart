import 'package:material_ui/material_ui.dart';

import '../../../core/location/location_service.dart';
import '../../../core/settings/settings_service.dart';
import '../../prayer_times/data/egypt_cities.dart';
import '../../prayer_times/data/egypt_places.dart';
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

  List<Governorate> _govs = EgyptPlaces.governorates;
  Governorate? _gov;

  @override
  void initState() {
    super.initState();
    _gov = EgyptPlaces.find(_s.cityName, _s.latitude, _s.longitude)?.$1;
    EgyptPlaces.load().then((g) {
      if (!mounted) return;
      setState(() {
        _govs = g;
        _gov = EgyptPlaces.find(_s.cityName, _s.latitude, _s.longitude)?.$1;
      });
    });
  }

  Future<void> _useGps() async {
    setState(() {
      _locating = true;
      _error = null;
    });
    try {
      final fix = await LocationService.current();
      await EgyptPlaces.load();
      final near = EgyptPlaces.nearest(fix.latitude, fix.longitude);
      await _s.setLocation(
        latitude: fix.latitude,
        longitude: fix.longitude,
        cityName: near?.name ?? 'موقعي الحالي',
      );
      if (mounted) {
        setState(() {
          _fix = fix;
          _gov = EgyptPlaces.find(near?.name, near?.latitude, near?.longitude)?.$1 ?? _gov;
        });
      }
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

  /// [done]: المستخدم خلّص اختيار (الشاشة اللي فاتحة الاختيار تقدر تقفل).
  /// اختيار المحافظة بس بيحفظ العاصمة ويسيب له فرصة يختار مدينته.
  Future<void> _pickCity(City c, {bool done = true}) async {
    _fix = null;
    await _s.setLocation(
      latitude: c.latitude,
      longitude: c.longitude,
      cityName: c.name,
    );
    if (mounted) {
      setState(() {
        _error = null;
        _gov = EgyptPlaces.find(c.name, c.latitude, c.longitude)?.$1 ?? _gov;
      });
    }
    if (done) widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final saved = EgyptPlaces.find(_s.cityName, _s.latitude, _s.longitude);
    final gov = _gov == null ? null : _govs.where((g) => g.name == _gov!.name).firstOrNull;
    final city = saved != null && gov != null && saved.$1.name == gov.name
        ? gov.places.where((c) => c.name == saved.$2.name).firstOrNull
        : null;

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
        Text(tr('أو اختار مدينتك:'), style: theme.textTheme.bodyMedium),
        const SizedBox(height: 8),
        Autocomplete<(Governorate, City)>(
          displayStringForOption: (o) => '${tr(o.$2.name)} - ${tr(o.$1.name)}',
          optionsBuilder: (v) {
            final q = normalizePlace(v.text);
            if (q.isEmpty) return const Iterable.empty();
            return [
              for (final g in _govs)
                for (final c in g.places)
                  if (normalizePlace(c.name).contains(q) ||
                      normalizePlace(tr(c.name)).contains(q))
                    (g, c),
            ].take(30);
          },
          onSelected: (o) => _pickCity(o.$2),
          fieldViewBuilder: (context, controller, focus, onSubmit) => TextField(
            controller: controller,
            focusNode: focus,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: tr('ابحث باسم المدينة أو المركز'),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: ValueKey('gov-${gov?.name}'),
          initialValue: gov?.name,
          isExpanded: true,
          hint: Text(tr('اختار المحافظة')),
          items: [
            for (final g in _govs)
              DropdownMenuItem(value: g.name, child: Text(tr(g.name))),
          ],
          onChanged: (name) {
            final g = _govs.where((g) => g.name == name).firstOrNull;
            if (g == null) return;
            setState(() => _gov = g);
            // العاصمة أول اختيار، والمستخدم يقدر يغيّرها للمدينة بتاعته.
            _pickCity(g.places.first, done: g.places.length == 1);
          },
        ),
        if (gov != null && gov.places.length > 1) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: ValueKey('city-${gov.name}-${city?.name}'),
            initialValue: city?.name,
            isExpanded: true,
            hint: Text(tr('اختار المدينة أو المركز')),
            items: [
              for (final c in gov.places)
                DropdownMenuItem(value: c.name, child: Text(tr(c.name))),
            ],
            onChanged: (name) {
              final c = gov.places.where((c) => c.name == name).firstOrNull;
              if (c != null) _pickCity(c);
            },
          ),
          if (widget.onSaved != null)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: widget.onSaved,
                child: Text(tr('تمام')),
              ),
            ),
        ],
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

/// لتسهيل البحث: بنشيل التشكيل ونوحّد الألف والتاء المربوطة والياء.
String normalizePlace(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '')
    .replaceAll(RegExp('[إأآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .replaceAll(RegExp(r'^ال'), '')
    .replaceAll(' ال', ' ')
    .trim();
