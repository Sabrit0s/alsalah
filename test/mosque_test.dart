import 'dart:io';

import 'package:alsalah/features/mosques/data/mosque_finder.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:alsalah/features/mosques/domain/mosque.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('المسافة: من التحرير للأزهر حوالي 2.8 كم', () {
    final d = distanceMeters(30.0444, 31.2357, 30.0459, 31.2627);
    expect(d, inInclusiveRange(2500, 3000));
    expect(distanceMeters(30, 31, 30, 31), 0);
  });

  test('الموقع بيتقرّب قبل ما يتبعت', () {
    expect(roundForPrivacy(30.044417), 30.044);
    final q = overpassQuery(30.044417, 31.235712, 2000);
    expect(q, contains('around:2000,30.044,31.236'));
    expect(q, isNot(contains('30.0444')));
    expect(q, contains('"religion"="muslim"'));
  });

  test('قراءة رد Overpass: بالترتيب، ومن غير تكرار', () {
    const body = '''
{"elements":[
 {"type":"node","id":1,"lat":30.050,"lon":31.236,"tags":{"amenity":"place_of_worship","religion":"muslim","name":"مسجد بعيد"}},
 {"type":"way","id":2,"center":{"lat":30.045,"lon":31.236},"tags":{"name":"Near Mosque","name:ar":"مسجد قريب"}},
 {"type":"node","id":3,"lat":30.045,"lon":31.236,"tags":{"name:ar":"مسجد قريب"}},
 {"type":"node","id":4,"lat":30.046,"lon":31.236,"tags":{}},
 {"type":"relation","id":5,"tags":{"name":"من غير مكان"}}
]}''';
    final list = parseOverpass(body, 30.0444, 31.2357);
    expect(list.map((m) => m.name).toList(), ['مسجد قريب', '', 'مسجد بعيد']);
    expect(list.first.distanceMeters, lessThan(list.last.distanceMeters));
    expect(parseOverpass('{"x":1}', 0, 0), isEmpty);
  });

  test('كتابة المسافة', () {
    expect(formatDistance(347), '350 متر');
    expect(formatDistance(1234), '1.2 كم');
  });

  const okBody = '{"elements":[{"type":"node","id":1,"lat":30.045,"lon":31.236,"tags":{"name":"Masjid"}}]}';

  test('لو السيرفر الأساسي مضغوط بنجرّب اللي بعده', () async {
    final hosts = <String>[];
    final client = MockClient((req) async {
      hosts.add(req.url.host);
      if (req.url.host == 'overpass-api.de') return http.Response('# 502 busy', 502);
      if (req.url.host == 'overpass.kumi.systems') return http.Response('<html>busy</html>', 200);
      return http.Response(okBody, 200);
    });
    final list = await MosqueFinder.near(30.0444, 31.2357, client: client);
    expect(list, isNotEmpty);
    expect(hosts.take(3), ['overpass-api.de', 'overpass.kumi.systems', 'overpass.private.coffee']);
  });

  test('من غير نت بنقول مفيش إنترنت، ولو السيرفرات مضغوطة بنقول كده', () async {
    final offline = MockClient((_) async => throw const SocketException('no route'));
    expect(
      () => MosqueFinder.near(30.0, 31.0, client: offline),
      throwsA(isA<MosqueFinderException>().having((e) => e.message, 'message', contains('مفيش اتصال'))),
    );
    final busy = MockClient((_) async => http.Response('busy', 502));
    expect(
      () => MosqueFinder.near(30.0, 31.0, client: busy),
      throwsA(isA<MosqueFinderException>().having((e) => e.message, 'message', contains('مضغوطة'))),
    );
  });

  test('رد Overpass فيه خطأ مع قايمة فاضية بيتعامل كفشل مش "مفيش مساجد"', () {
    expect(overpassHasError('{"elements":[],"remark":"runtime error: Query timed out"}'), isTrue);
    expect(overpassHasError('{"elements":[]}'), isFalse);
    expect(overpassHasError('<html>'), isTrue);
  });

  test('السيرفر المضغوط اللي بيرجع قايمة فاضية بخطأ بنعدّيه', () async {
    final hosts = <String>[];
    final client = MockClient((req) async {
      hosts.add(req.url.host);
      if (req.url.host == 'overpass-api.de') {
        return http.Response('{"elements":[],"remark":"runtime error: Query timed out"}', 200);
      }
      return http.Response(okBody, 200);
    });
    final list = await MosqueFinder.near(30.0444, 31.2357, client: client);
    expect(list, isNotEmpty);
    expect(hosts.first, 'overpass-api.de');
  });

  test('رابط خرائط جوجل للمساجد', () {
    expect(googleMapsMosquesUri(lat: 30.04442, lng: 31.23571, android: true).toString(),
        startsWith('geo:30.04442,31.23571?q='));
    expect(googleMapsMosquesUri(android: false).host, 'www.google.com');
  });
}
