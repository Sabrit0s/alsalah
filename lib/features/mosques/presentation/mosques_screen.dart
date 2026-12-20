import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter_map/flutter_map.dart';

import '../../../core/location/location_service.dart';

import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../data/mosque_db.dart';
import '../data/mosque_finder.dart';
import '../domain/mosque.dart';
import '../../../core/i18n/tr.dart';

/// أقرب مسجد: خريطة OpenStreetMap وقايمة بالمسافة وزرار للاتجاهات.
/// الشاشة الوحيدة اللي بتبعت الموقع برا الموبايل، وده بعد موافقة المستخدم.
class MosquesScreen extends StatefulWidget {
  const MosquesScreen({super.key});

  @override
  State<MosquesScreen> createState() => _MosquesScreenState();
}

class _MosquesScreenState extends State<MosquesScreen> {
  SettingsService get _s => SettingsService.instance;
  final _map = MapController();

  LatLng? _me;
  bool _usingSaved = false;
  List<Mosque>? _mosques;
  String? _error;
  bool _loading = false;

  /// القايمة اللي جوه التطبيق ظاهرة، وبنسأل السيرفرات على أي مسجد زيادة.
  bool _checkingServers = false;
  int? _selected;

  @override
  void initState() {
    super.initState();
    if (_s.mosquesConsent) _load();
  }

  /// دقة مكانك (لو اتحدد من الموبايل)، علشان ننبّه لو كانت ضعيفة.
  LocationFix? _fix;

  Future<LatLng> _locate() async {
    try {
      final fix = await LocationService.current();
      _fix = fix;
      _usingSaved = false;
      return LatLng(fix.latitude, fix.longitude);
    } catch (_) {
      // هنكمّل بالموقع المحفوظ.
    }
    _fix = null;
    if (_s.hasLocation) {
      _usingSaved = true;
      return LatLng(_s.latitude!, _s.longitude!);
    }
    throw MosqueFinderException(
      tr(
        'محتاجين موقعك. افتح خدمة الموقع واسمح للتطبيق بيها، أو حدّد مدينتك من الإعدادات.',
      ),
    );
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    List<Mosque>? offline;
    try {
      final me = await _locate();
      // 1) المساجد اللي جوه التطبيق: على طول ومن غير نت.
      final db = await MosqueDb.load();
      if (db != null && MosqueDb.covers(me.latitude, me.longitude)) {
        var l = db.near(me.latitude, me.longitude, 2000);
        if (l.length < 3) l = db.near(me.latitude, me.longitude, 6000);
        offline = l;
        if (!mounted) return;
        setState(() {
          _me = me;
          _mosques = l;
          _selected = null;
          _loading = false;
          _checkingServers = true;
        });
        _fit();
      }
      // 2) سيرفرات الخريطة: بنزوّد أي مسجد مش في القايمة (لو النت موجود).
      try {
        final online = await MosqueFinder.near(me.latitude, me.longitude);
        if (!mounted) return;
        setState(() {
          _me = me;
          _mosques = offline == null ? online : mergeMosques(offline, online);
        });
        if (offline == null) _fit();
      } on MosqueFinderException catch (e) {
        if (offline == null) rethrow;
        debugPrint(
          'Mosque servers unavailable, using built-in list: ${e.message}',
        );
      }
    } on MosqueFinderException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _checkingServers = false;
        });
      }
    }
  }

  void _fit() {
    final me = _me;
    final list = _mosques;
    if (me == null || list == null) return;
    final points = [me, for (final m in list.take(8)) LatLng(m.lat, m.lng)];
    if (points.length < 2) {
      _map.move(me, 16);
      return;
    }
    _map.fitCamera(
      CameraFit.coordinates(
        coordinates: points,
        padding: const EdgeInsets.all(40),
        maxZoom: 17,
      ),
    );
  }

  void _select(int i) {
    final m = _mosques![i];
    setState(() => _selected = i);
    _map.move(LatLng(m.lat, m.lng), 17);
  }

  Future<void> _directions(Mosque m) async {
    // خرائط جوجل لو موجودة على الموبايل، وإلا بتفتح في المتصفح.
    final url = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${m.lat},${m.lng}&travelmode=walking',
    );
    final ok = await launchUrl(url, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('مفيش تطبيق خرائط يفتح الاتجاهات.'))),
      );
    }
  }

  /// بيفتح "مساجد" حوالين مكانك في خرائط جوجل. مكانك بيتبعت لتطبيق الخرائط
  /// على موبايلك بس لما تدوس الزرار.
  Future<void> _openGoogleMaps() async {
    final me = _me;
    final lat = me?.latitude ?? (_s.hasLocation ? _s.latitude : null);
    final lng = me?.longitude ?? (_s.hasLocation ? _s.longitude : null);
    final android = defaultTargetPlatform == TargetPlatform.android;
    var ok = false;
    try {
      ok = await launchUrl(
        googleMapsMosquesUri(lat: lat, lng: lng, android: android),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (!ok && android) {
      try {
        ok = await launchUrl(
          googleMapsMosquesUri(lat: lat, lng: lng, android: false),
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {}
    }
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('مفيش تطبيق خرائط يفتح الاتجاهات.'))),
      );
    }
  }

  Widget _googleMapsButton() => FilledButton.tonalIcon(
    onPressed: _openGoogleMaps,
    icon: const Icon(Icons.map_outlined),
    label: Text(tr('افتح المساجد في خرائط جوجل')),
  );

  Future<void> _agree() async {
    await _s.setMosquesConsent(true);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('أقرب مسجد')),
        actions: [
          IconButton(
            tooltip: tr('افتح المساجد في خرائط جوجل'),
            onPressed: _openGoogleMaps,
            icon: const Icon(Icons.map_outlined),
          ),
          if (_s.mosquesConsent)
            IconButton(
              tooltip: tr('تحديث'),
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: !_s.mosquesConsent ? _consent(context) : _body(context),
    );
  }

  Widget _consent(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.mosque_outlined,
                size: 64,
                color: AppColors.gold,
              ),
              const SizedBox(height: 16),
              Text(tr('أقرب مسجد ليك'), style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              Text(
                tr(
                  'في مصر، المساجد بتظهر على طول من قايمة جوه التطبيق (من بيانات OpenStreetMap) من غير ما موقعك يخرج من الموبايل. وعلشان نزوّد أي مسجد جديد، موقعك بيتبعت مقرّب لحوالي 100 متر لسيرفرات Overpass، ومن غير أي بيانات تانية، وده بيحصل بس وانت فاتح الشاشة دي.\n\nبعض المساجد ممكن ماتكونش متسجّلة على الخريطة.',
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _agree,
                icon: const Icon(Icons.near_me),
                label: Text(tr('اعرض المساجد القريبة')),
              ),
              const SizedBox(height: 10),
              _googleMapsButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final theme = Theme.of(context);
    final me = _me;
    final list = _mosques ?? const <Mosque>[];
    final map = FlutterMap(
      mapController: _map,
      options: MapOptions(
        initialCenter:
            me ??
            (_s.hasLocation
                ? LatLng(_s.latitude!, _s.longitude!)
                : const LatLng(30.0444, 31.2357)),
        initialZoom: 14,
        onMapReady: _fit,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.ahmedsabry.alsalah',
        ),
        MarkerLayer(
          markers: [
            for (var i = 0; i < list.length; i++)
              Marker(
                point: LatLng(list[i].lat, list[i].lng),
                width: 40,
                height: 40,
                child: GestureDetector(
                  onTap: () => _select(i),
                  child: Icon(
                    Icons.mosque,
                    size: _selected == i ? 40 : 30,
                    color: _selected == i ? AppColors.gold : AppColors.green,
                  ),
                ),
              ),
            if (me != null)
              Marker(
                point: me,
                width: 22,
                height: 22,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.blue,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                ),
              ),
          ],
        ),
        // ذكر المصدر (مطلوب من OpenStreetMap).
        Align(
          alignment: AlignmentDirectional.bottomEnd,
          child: GestureDetector(
            onTap: () => launchUrl(
              Uri.parse('https://www.openstreetmap.org/copyright'),
              mode: LaunchMode.externalApplication,
            ),
            child: Container(
              margin: const EdgeInsets.all(6),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              color: Colors.white.withValues(alpha: 0.85),
              child: const Text(
                '© OpenStreetMap contributors',
                textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: 11, color: Colors.black87),
              ),
            ),
          ),
        ),
      ],
    );

    Widget listPart;
    if (_loading && _mosques == null) {
      listPart = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      listPart = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _load, child: Text(tr('جرّب تاني'))),
            ],
          ),
        ),
      );
    } else if (list.isEmpty) {
      listPart = Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr('ملقيناش مساجد متسجّلة على الخريطة في حدود 6 كم منك.'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              _googleMapsButton(),
            ],
          ),
        ),
      );
    } else {
      listPart = ListView.separated(
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: list.length + 1,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _checkingServers
                        ? tr(
                            'المساجد من القايمة اللي في التطبيق، وبنسأل سيرفرات الخريطة على أي مسجد زيادة…',
                          )
                        : _usingSaved
                        ? tr(
                            'الموبايل ما عرفش يحدد مكانك دلوقتي، فالمسافات من موقعك المحفوظ في الإعدادات.',
                          )
                        : (_fix != null &&
                              (_fix!.approximate || _fix!.accuracyMeters > 500))
                        ? tr(
                            'مكانك متحدد بشكل تقريبي، فالمسافات ممكن تكون مش مظبوطة. اسمح بالموقع الدقيق من إعدادات التطبيق.',
                          )
                        : tr('المسافات في خط مستقيم من مكانك.'),
                    style: theme.textTheme.bodySmall,
                  ),
                  // مساجد كتير في مصر مش متسجّلة على OpenStreetMap، فلو القايمة
                  // قليلة بنقترح خرائط جوجل على طول.
                  if (list.length < 5) ...[
                    const SizedBox(height: 8),
                    Text(
                      tr(
                        'مساجد كتير مش متسجّلة على الخريطة المفتوحة. لو ملقيتش مسجدك، دوّر في خرائط جوجل.',
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    _googleMapsButton(),
                  ],
                ],
              ),
            );
          }
          final m = list[i - 1];
          return ListTile(
            selected: _selected == i - 1,
            leading: const Icon(Icons.mosque_outlined, color: AppColors.gold),
            title: Text(
              m.name.isEmpty ? tr('مسجد (من غير اسم على الخريطة)') : m.name,
            ),
            subtitle: Text(formatDistance(m.distanceMeters)),
            onTap: () => _select(i - 1),
            trailing: IconButton(
              tooltip: tr('الاتجاهات'),
              icon: const Icon(Icons.directions_walk),
              onPressed: () => _directions(m),
            ),
          );
        },
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth > 760;
        if (wide) {
          return Row(
            children: [
              Expanded(flex: 3, child: map),
              SizedBox(width: 360, child: listPart),
            ],
          );
        }
        return Column(
          children: [
            SizedBox(height: box.maxHeight * 0.45, child: map),
            Expanded(child: listPart),
          ],
        );
      },
    );
  }
}
