import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../domain/mosque.dart';
import '../../../core/i18n/tr.dart';

class MosqueFinderException implements Exception {
  const MosqueFinderException(this.message);
  final String message;
}

/// بيدوّر على المساجد القريبة في OpenStreetMap عن طريق Overpass API.
/// الموقع بيتبعت مقرّب لحوالي 100 متر، ومفيش أي بيانات تانية.
///
/// السيرفر الأساسي ساعات بيبقى مضغوط وبيرفض الطلبات (502)، فبنجرّب
/// سيرفرات Overpass تانية بنفس بيانات OpenStreetMap بالترتيب.
class MosqueFinder {
  static final List<Uri> endpoints = [
    Uri.parse('https://overpass-api.de/api/interpreter'),
    Uri.parse('https://overpass.kumi.systems/api/interpreter'),
    Uri.parse('https://overpass.private.coffee/api/interpreter'),
    // آخر احتياطي (بتاع VK)، المستخدم وافق عليه يوم 20 ديسمبر.
    Uri.parse('https://maps.mail.ru/osm/tools/overpass/api/interpreter'),
  ];

  static const _perServerTimeout = Duration(seconds: 20);

  static Future<List<Mosque>> near(
    double lat,
    double lng, {
    http.Client? client,
  }) async {
    final c = client ?? http.Client();
    try {
      // بنبدأ بـ 2 كم، ولو قليلين نوسّع لـ 6 كم.
      var result = await _query(c, lat, lng, 2000);
      if (result.length < 3) {
        try {
          result = await _query(c, lat, lng, 6000);
        } on MosqueFinderException {
          if (result.isEmpty) rethrow;
        }
      }
      return result;
    } finally {
      if (client == null) c.close();
    }
  }

  static Future<List<Mosque>> _query(
    http.Client c,
    double lat,
    double lng,
    int radius,
  ) async {
    var offline = 0;
    int? lastStatus;
    for (final url in endpoints) {
      try {
        final res = await c
            .post(
              url,
              headers: {'User-Agent': 'AlSalah-app (com.ahmedsabry.alsalah)'},
              body: {'data': overpassQuery(lat, lng, radius)},
            )
            .timeout(_perServerTimeout);
        lastStatus = res.statusCode;
        // بعض السيرفرات بترجع صفحة HTML بدل JSON لما تكون مشغولة.
        final body = utf8.decode(res.bodyBytes, allowMalformed: true);
        if (res.statusCode != 200 || !body.trimLeft().startsWith('{')) {
          continue;
        }
        // السيرفر المضغوط بيرجع 200 وقايمة فاضية ومعاها "remark" فيها الخطأ
        // (زي انتهاء الوقت)، فده مش معناه إن مفيش مساجد.
        if (overpassHasError(body)) continue;
        return parseOverpass(body, lat, lng);
      } on SocketException {
        offline++;
      } on TimeoutException {
        // السيرفر بطيء، نجرّب اللي بعده.
      } on http.ClientException {
        offline++;
      } on FormatException {
        // رد مش مفهوم، نجرّب اللي بعده.
      }
    }
    if (offline == endpoints.length) {
      throw MosqueFinderException(tr('مفيش اتصال بالإنترنت. اتأكد من النت وجرّب تاني.'));
    }
    if (lastStatus != null && lastStatus != 200) {
      throw MosqueFinderException(trf('سيرفرات خريطة المساجد مضغوطة دلوقتي ({0}). جرّب تاني بعد شوية.', [lastStatus]));
    }
    throw MosqueFinderException(tr('سيرفرات خريطة المساجد مش بترد دلوقتي. جرّب تاني بعد شوية.'));
  }
}
