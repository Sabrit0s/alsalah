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

  /// بنسأل كل السيرفرات مع بعض، وأول رد سليم هو اللي بناخده؛ كده المستخدم
  /// بيستنى أسرع سيرفر بس بدل ما يستنى كل واحد يفشل ورا التاني.
  static Future<List<Mosque>> _query(
    http.Client c,
    double lat,
    double lng,
    int radius,
  ) {
    final done = Completer<List<Mosque>>();
    var left = endpoints.length;
    var offline = 0;
    int? lastStatus;

    void finishOne() {
      left--;
      if (left > 0 || done.isCompleted) return;
      if (offline == endpoints.length) {
        done.completeError(
          MosqueFinderException(tr('مفيش اتصال بالإنترنت. اتأكد من النت وجرّب تاني.')),
        );
      } else if (lastStatus != null && lastStatus != 200) {
        done.completeError(MosqueFinderException(
          trf('سيرفرات خريطة المساجد مضغوطة دلوقتي ({0}). جرّب تاني بعد شوية.', [lastStatus]),
        ));
      } else {
        done.completeError(MosqueFinderException(
          tr('سيرفرات خريطة المساجد مش بترد دلوقتي. جرّب تاني بعد شوية.'),
        ));
      }
    }

    for (final url in endpoints) {
      () async {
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
          if (res.statusCode != 200 || !body.trimLeft().startsWith('{')) return;
          // السيرفر المضغوط بيرجع 200 وقايمة فاضية ومعاها "remark" فيها الخطأ
          // (زي انتهاء الوقت)، فده مش معناه إن مفيش مساجد.
          if (overpassHasError(body)) return;
          final list = parseOverpass(body, lat, lng);
          if (!done.isCompleted) done.complete(list);
        } on SocketException {
          offline++;
        } on TimeoutException {
          // السيرفر بطيء.
        } on http.ClientException {
          offline++;
        } on FormatException {
          // رد مش مفهوم.
        } finally {
          finishOne();
        }
      }();
    }
    return done.future;
  }
}
