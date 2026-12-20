import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';

import '../../features/prayer_times/data/egypt_cities.dart';
import '../i18n/tr.dart';

/// مكان المستخدم من الموبايل.
class LocationFix {
  const LocationFix({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.approximate,
  });

  final double latitude;
  final double longitude;

  /// نص قطر الدايرة اللي المكان جواها (من الموبايل).
  final double accuracyMeters;

  /// المستخدم ادّى إذن "تقريبي" بس (أندرويد 12+ و iOS 14+).
  final bool approximate;
}

class LocationFailure implements Exception {
  const LocationFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// تحديد المكان بدقة: بنطلب أدق قراية (GPS/واي فاي) الأول، ولو اتأخرت
/// بنرضى بآخر مكان الموبايل عرفه لو جديد، وبعدين بدقة متوسطة.
/// (الإعداد القديم كان "دقة قليلة"، ودي على أندرويد ممكن تبعد كيلومترات.)
class LocationService {
  LocationService._();

  static Future<LocationFix> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw LocationFailure(
        tr('خدمة الموقع مقفولة. افتحها من إعدادات الموبايل، أو اختار محافظتك من القائمة.'),
      );
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      throw LocationFailure(tr('مفيش إذن للموقع. تقدر تختار محافظتك من القائمة.'));
    }
    var approximate = false;
    try {
      approximate =
          await Geolocator.getLocationAccuracy() == LocationAccuracyStatus.reduced;
    } catch (_) {}

    Position? pos;
    try {
      pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (_) {}
    if (pos == null) {
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null &&
            DateTime.now().difference(last.timestamp) < const Duration(minutes: 10)) {
          pos = last;
        }
      } catch (_) {}
    }
    if (pos == null) {
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 15),
          ),
        );
      } catch (_) {}
    }
    if (pos == null) {
      throw LocationFailure(
        tr('الموبايل ما عرفش يحدد مكانك دلوقتي. جرّب جنب شباك أو افتح الواي فاي، أو اختار محافظتك من القائمة.'),
      );
    }
    return LocationFix(
      latitude: pos.latitude,
      longitude: pos.longitude,
      accuracyMeters: pos.accuracy,
      approximate: approximate,
    );
  }

  /// بيفتح إعدادات التطبيق علشان المستخدم يغيّر الإذن لـ "دقيق".
  static Future<void> openSettings() => Geolocator.openAppSettings();
}

/// المسافة بالكيلومتر بين نقطتين (هافرساين).
double distanceKm(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.sin(dLng / 2) * math.sin(dLng / 2);
  return 2 * r * math.asin(math.sqrt(a));
}

/// أقرب محافظة للمكان (علشان المستخدم يتأكد إن المكان صح)، أو null لو برا مصر.
City? nearestCity(double lat, double lng) {
  City? best;
  var bestKm = double.infinity;
  for (final c in egyptCities) {
    final d = distanceKm(lat, lng, c.latitude, c.longitude);
    if (d < bestKm) {
      bestKm = d;
      best = c;
    }
  }
  return bestKm <= 150 ? best : null;
}

/// سطر يوضّح المكان اللي اتحدد: "قريب من الجيزة • الدقة حوالي 20 متر".
String describeFix(LocationFix f) {
  final city = nearestCity(f.latitude, f.longitude);
  final parts = <String>[
    if (city != null) trf('قريب من {0}', [tr(city.name)]),
    trf('الدقة حوالي {0} متر', [f.accuracyMeters.round()]),
  ];
  return parts.join(' • ');
}
