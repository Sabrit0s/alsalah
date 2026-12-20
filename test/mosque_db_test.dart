import 'dart:convert';
import 'dart:io';

import 'package:alsalah/features/mosques/data/mosque_db.dart';
import 'package:alsalah/features/mosques/domain/mosque.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 3 مساجد حوالين التحرير وواحد في إسكندرية.
  final raw = jsonEncode({
    'date': '2026-12-20',
    'm': [
      [3004440, 3123570, 'مسجد أ'],
      [3004600, 3123700, ''],
      [3006000, 3125000, 'مسجد ب'],
      [3120010, 2991870, 'مسجد إسكندرية'],
    ]..sort((a, b) => (a[0] as int).compareTo(b[0] as int)),
  });
  final db = MosqueDb.parse(raw);

  test('القايمة بتتقري صح', () {
    expect(db.length, 4);
    expect(db.date, '2026-12-20');
  });

  test('أقرب المساجد في الدايرة بس، ومترتبة بالمسافة', () {
    final l = db.near(30.0444, 31.2357, 2000);
    expect(l.map((m) => m.name), ['مسجد أ', '']);
    expect(l.first.distanceMeters, lessThan(5));
    final wide = db.near(30.0444, 31.2357, 6000);
    expect(wide.length, 3);
    expect(wide.any((m) => m.name == 'مسجد إسكندرية'), isFalse);
  });

  test('مصر جوه التغطية، ولندن لأ', () {
    expect(MosqueDb.covers(30.04, 31.23), isTrue);
    expect(MosqueDb.covers(51.5, -0.12), isFalse);
  });

  test('دمج السيرفرات: المسجد المتكرر (في حدود 40 متر) ما بيتكررش', () {
    final base = db.near(30.0444, 31.2357, 2000);
    final extra = [
      const Mosque(name: 'نفس مسجد أ', lat: 30.04441, lng: 31.23571, distanceMeters: 1),
      Mosque(name: 'جديد', lat: 30.0500, lng: 31.2357,
          distanceMeters: distanceMeters(30.0444, 31.2357, 30.05, 31.2357)),
    ];
    final m = mergeMosques(base, extra);
    expect(m.length, 3);
    expect(m.last.name, 'جديد');
  });

  test('ملف مساجد مصر الحقيقي: مترتب، وجواه مساجد في القاهرة، ومعاه الرخصة', () {
    final realRaw = File(MosqueDb.asset).readAsStringSync();
    final j = jsonDecode(realRaw) as Map;
    expect(j['license'], contains('OpenStreetMap'));
    final real = MosqueDb.parse(realRaw);
    expect(real.length, greaterThan(1000));
    for (var i = 1; i < real.length; i++) {
      expect(real.lat[i], greaterThanOrEqualTo(real.lat[i - 1]));
    }
    expect(real.near(30.0444, 31.2357, 6000), isNotEmpty);
  });
}
