import 'package:http/http.dart' as http;

import '../domain/mosque.dart';
import '../../../core/i18n/tr.dart';

class MosqueFinderException implements Exception {
  const MosqueFinderException(this.message);
  final String message;
}

/// بيدوّر على المساجد القريبة في OpenStreetMap عن طريق Overpass API.
/// الموقع بيتبعت مقرّب لحوالي 100 متر، ومفيش أي بيانات تانية.
class MosqueFinder {
  static final _endpoint = Uri.parse('https://overpass-api.de/api/interpreter');

  static Future<List<Mosque>> near(double lat, double lng) async {
    // بنبدأ بـ 2 كم، ولو قليلين نوسّع لـ 6 كم.
    var result = await _query(lat, lng, 2000);
    if (result.length < 3) result = await _query(lat, lng, 6000);
    return result;
  }

  static Future<List<Mosque>> _query(double lat, double lng, int radius) async {
    final http.Response res;
    try {
      res = await http
          .post(
            _endpoint,
            headers: {'User-Agent': 'AlSalah-app (com.ahmedsabry.alsalah)'},
            body: {'data': overpassQuery(lat, lng, radius)},
          )
          .timeout(const Duration(seconds: 30));
    } catch (_) {
      throw MosqueFinderException(tr('مفيش إنترنت، أو السيرفر مش بيرد. جرّب تاني بعد شوية.'));
    }
    if (res.statusCode == 429 || res.statusCode == 504) {
      throw MosqueFinderException(tr('السيرفر عليه ضغط دلوقتي. جرّب تاني بعد دقيقة.'));
    }
    if (res.statusCode != 200) {
      throw MosqueFinderException(trf('حصلت مشكلة في السيرفر ({0}). جرّب تاني بعد شوية.', [res.statusCode]));
    }
    return parseOverpass(res.body, lat, lng);
  }
}
