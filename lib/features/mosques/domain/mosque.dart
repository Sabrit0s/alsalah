import 'dart:convert';
import 'dart:math' as math;
import '../../../core/i18n/tr.dart';

/// مسجد من بيانات OpenStreetMap.
class Mosque {
  const Mosque({
    required this.name,
    required this.lat,
    required this.lng,
    required this.distanceMeters,
  });

  /// الاسم زي ما هو متسجّل (فاضي لو مش متسجّل).
  final String name;
  final double lat;
  final double lng;
  final double distanceMeters;
}

/// المسافة بين نقطتين بالمتر (Haversine).
double distanceMeters(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.sin(dLng / 2) * math.sin(dLng / 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(a)));
}

/// بنقرّب الموقع لـ 3 أرقام عشرية (حوالي 100 متر) قبل ما يتبعت برا الموبايل.
double roundForPrivacy(double v) => (v * 1000).roundToDouble() / 1000;

/// استعلام Overpass: المساجد (place_of_worship + religion=muslim) في دايرة.
String overpassQuery(double lat, double lng, int radiusMeters) {
  final la = roundForPrivacy(lat).toStringAsFixed(3);
  final lo = roundForPrivacy(lng).toStringAsFixed(3);
  final around = 'around:$radiusMeters,$la,$lo';
  return '[out:json][timeout:25];'
      '(nwr["amenity"="place_of_worship"]["religion"="muslim"]($around););'
      'out center 60;';
}

/// رد Overpass فيه خطأ (زي "runtime error: Query timed out") مع قايمة فاضية.
bool overpassHasError(String body) {
  try {
    final j = jsonDecode(body);
    return j is Map && j['remark'] is String && (j['remark'] as String).contains('error');
  } catch (_) {
    return true;
  }
}

/// رابط يفتح المساجد اللي حواليك في خرائط جوجل (تطبيق الخرائط على الموبايل
/// لو موجود). على أندرويد بنستخدم geo: عشان يدوّر حوالين المكان ده بالظبط.
Uri googleMapsMosquesUri({double? lat, double? lng, required bool android}) {
  if (android && lat != null && lng != null) {
    return Uri.parse('geo:${lat.toStringAsFixed(5)},${lng.toStringAsFixed(5)}?q=${Uri.encodeComponent('مسجد')}');
  }
  if (lat != null && lng != null) {
    return Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('مسجد')}&center=${lat.toStringAsFixed(5)},${lng.toStringAsFixed(5)}',
    );
  }
  return Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('مسجد قريب مني')}');
}

/// بيقرا رد Overpass ويرتّب المساجد من الأقرب للأبعد.
List<Mosque> parseOverpass(String body, double fromLat, double fromLng) {
  final j = jsonDecode(body);
  if (j is! Map || j['elements'] is! List) return const [];
  final out = <Mosque>[];
  final seen = <String>{};
  for (final e in j['elements'] as List) {
    if (e is! Map) continue;
    final center = e['center'];
    final lat = (e['lat'] ?? (center is Map ? center['lat'] : null)) as num?;
    final lng = (e['lon'] ?? (center is Map ? center['lon'] : null)) as num?;
    if (lat == null || lng == null) continue;
    final tags = e['tags'] is Map ? e['tags'] as Map : const {};
    final name = (tags['name:ar'] ?? tags['name'] ?? '').toString().trim();
    // نفس المسجد ممكن يتسجّل كنقطة ومبنى.
    final key = '${name}_${lat.toStringAsFixed(4)}_${lng.toStringAsFixed(4)}';
    if (!seen.add(key)) continue;
    out.add(Mosque(
      name: name,
      lat: lat.toDouble(),
      lng: lng.toDouble(),
      distanceMeters: distanceMeters(fromLat, fromLng, lat.toDouble(), lng.toDouble()),
    ));
  }
  out.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
  return out;
}

/// "350 متر" أو "1.2 كم".
String formatDistance(double m) {
  if (m < 1000) return trf('{0} متر', [(m / 10).round() * 10]);
  return trf('{0} كم', [(m / 1000).toStringAsFixed(1)]);
}
