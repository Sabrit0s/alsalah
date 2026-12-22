import 'dart:convert';
import 'dart:io';

import 'package:alsalah/core/location/location_auto_update.dart';
import 'package:alsalah/features/onboarding/presentation/location_picker.dart';
import 'package:alsalah/features/prayer_times/data/egypt_places.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final raw = jsonDecode(File('content/places/egypt.json').readAsStringSync())
      as Map<String, dynamic>;
  final govs = EgyptPlaces.parse(raw);

  test('ملف الأماكن فيه الـ 27 محافظة ومدن كتير', () {
    expect(govs.length, 27);
    final total = govs.fold<int>(0, (n, g) => n + g.places.length);
    expect(total, greaterThan(200));
    for (final g in govs) {
      expect(g.places, isNotEmpty, reason: g.name);
      for (final c in g.places) {
        // جوه مصر.
        expect(c.latitude, inInclusiveRange(21.5, 32), reason: c.name);
        expect(c.longitude, inInclusiveRange(24.5, 37), reason: c.name);
      }
    }
  });

  test('عاصمة المحافظة أول اختيار', () {
    String first(String gov) => govs.firstWhere((g) => g.name == gov).places.first.name;
    expect(first('الشرقية'), 'الزقازيق');
    expect(first('الدقهلية'), 'المنصورة');
    expect(first('الغربية'), 'طنطا');
    expect(first('أسوان'), 'أسوان');
  });

  test('الموقع القديم المحفوظ بيتلاقي في القائمة الجديدة', () {
    final found = EgyptPlaces.find('الشرقية - الزقازيق', 30.5877, 31.5020);
    expect(found?.$1.name, 'الشرقية');
  });

  test('التحديث التلقائي بس لما يبعد أكتر من 10 كيلو', () {
    // القاهرة للجيزة: حوالي 4 كيلو، مفيش تحديث.
    expect(
      LocationAutoUpdate.shouldUpdate(
          savedLat: 30.0444, savedLng: 31.2357, lat: 30.0131, lng: 31.2089),
      isFalse,
    );
    // القاهرة للزقازيق: حوالي 70 كيلو، يتحدّث.
    expect(
      LocationAutoUpdate.shouldUpdate(
          savedLat: 30.0444, savedLng: 31.2357, lat: 30.5877, lng: 31.5020),
      isTrue,
    );
    // مفيش موقع محفوظ: مبنحفظش لوحدنا.
    expect(
      LocationAutoUpdate.shouldUpdate(savedLat: null, savedLng: null, lat: 30, lng: 31),
      isFalse,
    );
  });

  test('البحث بيتجاهل الهمزات والتاء المربوطة وال', () {
    expect(normalizePlace('المنصورة'), normalizePlace('منصوره'));
    expect(normalizePlace('أسيوط'), normalizePlace('اسيوط'));
  });
}
