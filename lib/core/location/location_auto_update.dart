import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../features/prayer_times/data/egypt_places.dart';
import '../notifications/notification_service.dart';
import '../settings/settings_service.dart';
import 'location_service.dart';

/// تحديث الموقع لوحده: لما المستخدم يفتح التطبيق في مكان بيبعد أكتر من
/// [thresholdKm] عن الموقع المحفوظ، بنحفظ المكان الجديد ونظبط المواقيت والأذان.
///
/// بيشتغل والتطبيق مفتوح بس، ومش بيطلب إذن الموقع أبدًا: لو المستخدم ما اداش
/// الإذن قبل كده (اختار محافظته من القائمة) مبنعملش حاجة.
class LocationAutoUpdate {
  LocationAutoUpdate._();

  static const thresholdKm = 10.0;
  static const _minGap = Duration(minutes: 15);
  static DateTime? _lastCheck;

  /// اسم المكان الجديد بعد آخر تحديث (الشاشة الرئيسية بتوريه للمستخدم).
  static final ValueNotifier<String?> updated = ValueNotifier(null);

  static bool shouldUpdate({
    required double? savedLat,
    required double? savedLng,
    required double lat,
    required double lng,
  }) {
    if (savedLat == null || savedLng == null) return false;
    return distanceKm(savedLat, savedLng, lat, lng) > thresholdKm;
  }

  /// اسم المكان: أقرب مدينة لو قريبة، وإلا "موقعي الحالي".
  static String nameFor(double lat, double lng) =>
      EgyptPlaces.nearest(lat, lng)?.name ?? 'موقعي الحالي';

  /// بيرجّع اسم المكان الجديد لو اتحدّث، وإلا null.
  static Future<String?> check() async {
    final s = SettingsService.instance;
    if (kIsWeb || !s.autoLocation || !s.hasLocation) return null;
    final now = DateTime.now();
    if (_lastCheck != null && now.difference(_lastCheck!) < _minGap) return null;
    _lastCheck = now;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      final perm = await Geolocator.checkPermission();
      if (perm != LocationPermission.whileInUse && perm != LocationPermission.always) {
        return null;
      }
      Position? pos;
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null && now.difference(last.timestamp) < const Duration(minutes: 30)) {
          pos = last;
        }
      } catch (_) {}
      pos ??= await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (!shouldUpdate(
        savedLat: s.latitude,
        savedLng: s.longitude,
        lat: pos.latitude,
        lng: pos.longitude,
      )) {
        return null;
      }
      await EgyptPlaces.load();
      final name = nameFor(pos.latitude, pos.longitude);
      await s.setLocation(latitude: pos.latitude, longitude: pos.longitude, cityName: name);
      await NotificationService.instance.rescheduleAll();
      updated.value = name;
      return name;
    } catch (_) {
      return null;
    }
  }
}
