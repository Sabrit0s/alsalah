import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../domain/mosque.dart';

/// مساجد مصر جوه التطبيق (من OpenStreetMap، ODbL)، علشان "أقرب مسجد" يشتغل
/// من غير نت ومن غير ما الموقع يتبعت لأي حد.
class MosqueDb {
  MosqueDb._(this.lat, this.lng, this.names, this.date);

  /// خط العرض والطول × 100000، مترتبين بخط العرض.
  final Int32List lat;
  final Int32List lng;
  final List<String> names;
  final String date;

  int get length => lat.length;

  static const String asset = 'content/mosques/egypt.json';
  static Future<MosqueDb?>? _future;

  /// بيتحمّل مرة واحدة (في isolate تاني علشان الشاشة ما تقفش).
  static Future<MosqueDb?> load() => _future ??= () async {
        try {
          final raw = await rootBundle.loadString(asset);
          return await compute(parse, raw);
        } catch (e) {
          debugPrint('Mosque DB not available: $e');
          return null;
        }
      }();

  static MosqueDb parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final rows = j['m'] as List;
    final la = Int32List(rows.length), lo = Int32List(rows.length);
    final names = List<String>.filled(rows.length, '');
    for (var i = 0; i < rows.length; i++) {
      final r = rows[i] as List;
      la[i] = (r[0] as num).toInt();
      lo[i] = (r[1] as num).toInt();
      names[i] = r.length > 2 ? (r[2] as String? ?? '') : '';
    }
    return MosqueDb._(la, lo, names, (j['date'] ?? '').toString());
  }

  /// الموقع جوه مصر تقريبًا (المنطقة اللي القاعدة بتغطيها).
  static bool covers(double lat, double lng) =>
      lat >= 21.5 && lat <= 32.0 && lng >= 24.5 && lng <= 37.0;

  /// المساجد في دايرة [radiusMeters] مترتبة بالمسافة.
  List<Mosque> near(double fromLat, double fromLng, int radiusMeters, {int limit = 60}) {
    final dLat = radiusMeters / 111320.0;
    final cos = math.cos(fromLat * math.pi / 180).abs().clamp(0.01, 1.0);
    final dLng = radiusMeters / (111320.0 * cos);
    final lo = _lowerBound(((fromLat - dLat) * 1e5).floor());
    final hiLat = ((fromLat + dLat) * 1e5).ceil();
    final minLng = ((fromLng - dLng) * 1e5).floor(), maxLng = ((fromLng + dLng) * 1e5).ceil();
    final out = <Mosque>[];
    for (var i = lo; i < length && lat[i] <= hiLat; i++) {
      if (lng[i] < minLng || lng[i] > maxLng) continue;
      final la = lat[i] / 1e5, ln = lng[i] / 1e5;
      final d = distanceMeters(fromLat, fromLng, la, ln);
      if (d <= radiusMeters) {
        out.add(Mosque(name: names[i], lat: la, lng: ln, distanceMeters: d));
      }
    }
    out.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    return out.length > limit ? out.sublist(0, limit) : out;
  }

  int _lowerBound(int v) {
    var a = 0, b = length;
    while (a < b) {
      final m = (a + b) >> 1;
      if (lat[m] < v) {
        a = m + 1;
      } else {
        b = m;
      }
    }
    return a;
  }
}

/// بيضيف مساجد [extra] اللي مش موجودة في [base] (نفس المكان في حدود 40 متر)،
/// ويرتّب الكل بالمسافة.
List<Mosque> mergeMosques(List<Mosque> base, List<Mosque> extra) {
  final out = [...base];
  for (final m in extra) {
    final dup = out.any((b) => distanceMeters(b.lat, b.lng, m.lat, m.lng) < 40);
    if (!dup) out.add(m);
  }
  out.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
  return out;
}
