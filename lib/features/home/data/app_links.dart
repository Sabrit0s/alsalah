/// روابط الويدجت والاختصارات جوه التطبيق (alsalah://...).
///
/// كل رابط بيتحول لنفس "payload" بتاع الإشعارات، فالرئيسية بتفتح الشاشة
/// بنفس الطريقة. أي رابط مش معروف بيتجاهل.
const String kPayloadOpenPrefix = 'open:';
const String kPayloadAyaPrefix = 'aya:';

/// الشاشات اللي ينفع تتفتح بالاسم.
const Set<String> kOpenTargets = {'quran', 'adhkar', 'qibla', 'prayers', 'listen'};

/// بيحوّل رابط الويدجت لـ payload، أو null لو مش معروف.
/// (alsalah://player ليه طريق تاني: شاشة التلاوة.)
String? payloadForLink(Uri uri) {
  if (uri.scheme != 'alsalah') return null;
  final seg = uri.pathSegments;
  switch (uri.host) {
    case 'open':
      if (seg.length == 1 && kOpenTargets.contains(seg[0])) {
        return '$kPayloadOpenPrefix${seg[0]}';
      }
    case 'aya':
      if (seg.length == 2) {
        final s = int.tryParse(seg[0]);
        final a = int.tryParse(seg[1]);
        if (s != null && a != null && s >= 1 && s <= 114 && a >= 1) {
          return '$kPayloadAyaPrefix$s:$a';
        }
      }
    case 'tasbih':
      if (seg.length == 1 && int.tryParse(seg[0]) != null) {
        return 'tasbih:${seg[0]}';
      }
  }
  return null;
}
