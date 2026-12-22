import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../core/i18n/tr.dart';
import '../../../core/location/location_service.dart' show distanceKm;
import 'egypt_cities.dart';

/// محافظة ومدنها ومراكزها (العاصمة الأول).
class Governorate {
  const Governorate(this.name, this.places);
  final String name;
  final List<City> places;
}

/// مدن ومراكز مصر لاختيار الموقع من غير GPS، من OpenStreetMap
/// (content/places/egypt.json). لو الملف مش موجود بنرجع لعواصم المحافظات.
class EgyptPlaces {
  EgyptPlaces._();

  static List<Governorate>? _govs;

  static List<Governorate> get governorates => _govs ?? fallback;

  /// عواصم المحافظات بس (القائمة القديمة).
  static List<Governorate> get fallback => [
        for (final c in egyptCities) Governorate(c.name.split(' - ').first, [c]),
      ];

  static Future<List<Governorate>> load() async {
    if (_govs != null) return _govs!;
    try {
      final raw = jsonDecode(await rootBundle.loadString('content/places/egypt.json'));
      _govs = parse(raw as Map<String, dynamic>);
    } catch (_) {
      _govs = fallback;
    }
    return _govs!;
  }

  static List<Governorate> parse(Map<String, dynamic> raw) {
    final res = <Governorate>[];
    for (final g in (raw['governorates'] as List)) {
      final places = <City>[];
      for (final p in (g['places'] as List)) {
        final name = p['n'] as String;
        places.add(City(name, (p['lat'] as num).toDouble(), (p['lng'] as num).toDouble()));
        final en = (p['en'] as String?) ?? '';
        if (en.isNotEmpty) kEnExtra.putIfAbsent(name, () => en);
      }
      if (places.isNotEmpty) res.add(Governorate(g['gov'] as String, places));
    }
    return res.isEmpty ? fallback : res;
  }

  /// أقرب مدينة للمكان لو في حدود [maxKm]، علشان نسمّي الموقع اللي اتحدد بالـ GPS.
  static City? nearest(double lat, double lng, {double maxKm = 15}) {
    City? best;
    var bestKm = maxKm;
    for (final g in governorates) {
      for (final c in g.places) {
        final d = distanceKm(lat, lng, c.latitude, c.longitude);
        if (d <= bestKm) {
          bestKm = d;
          best = c;
        }
      }
    }
    return best;
  }

  /// المحافظة والمدينة المحفوظين (بالاسم والإحداثيات)، علشان نختارهم في القائمة.
  static (Governorate, City)? find(String? name, double? lat, double? lng) {
    if (name == null) return null;
    for (final g in governorates) {
      for (final c in g.places) {
        if (c.name == name &&
            (lat == null || lng == null || distanceKm(lat, lng, c.latitude, c.longitude) < 1)) {
          return (g, c);
        }
      }
    }
    // القائمة القديمة كانت بتحفظ "المحافظة - العاصمة".
    final gov = name.split(' - ').first;
    for (final g in governorates) {
      if (g.name == gov) return (g, g.places.first);
    }
    return null;
  }
}
