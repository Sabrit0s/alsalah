import 'quran_models.dart';
import '../../../core/i18n/tr.dart';

/// مقطع من المصحف: سورة + من آية لحد آية (ممكن آية واحدة).
///
/// بيتكتب في content/quran/selected_ayat.json بالشكل "2:255" أو "94:5-6".
/// الملف فيه المراجع بس؛ النص بيتقري من نص Tanzil (ما بنكتبش أي نص قرآني).
class AyahRef {
  const AyahRef(this.sura, this.from, this.to);

  final int sura;
  final int from;
  final int to;

  QuranPosition get start => QuranPosition(sura, from);

  static AyahRef parse(String s) {
    final parts = s.trim().split(':');
    if (parts.length != 2) throw FormatException(trf('مرجع غلط: {0}', [s]));
    final sura = int.parse(parts[0]);
    final range = parts[1].split('-');
    final from = int.parse(range[0]);
    final to = range.length > 1 ? int.parse(range[1]) : from;
    if (range.length > 2 || to < from) throw FormatException(trf('مرجع غلط: {0}', [s]));
    return AyahRef(sura, from, to);
  }

  @override
  String toString() => from == to ? '$sura:$from' : '$sura:$from-$to';

  @override
  bool operator ==(Object other) =>
      other is AyahRef &&
      other.sura == sura &&
      other.from == from &&
      other.to == to;

  @override
  int get hashCode => Object.hash(sura, from, to);
}

/// اختيار ثابت لكل يوم: كل الناس يشوفوا نفس الآية في نفس اليوم،
/// والأيام المتتالية بتنقل بخطوة ثابتة عشان الآيات ما تبقاش بترتيب المصحف.
int dailyIndex(DateTime date, int count) {
  if (count <= 0) throw ArgumentError.value(count, 'count');
  final day = DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(2026, 1, 1)).inDays;
  return _step(day, count);
}

/// اختيار ثابت لكل تذكير (رقم التذكير من بداية العد)، بخطوة مختلفة عن آية اليوم.
int reminderIndex(int slot, int count) {
  if (count <= 0) throw ArgumentError.value(count, 'count');
  return _step(slot * 7 + 3, count);
}

int _step(int n, int count) => (n * 37) % count;

/// "سورة البقرة — آية ٢٥٥" أو "سورة الشرح — الآيات ٥–٦".
String ayahRefLabel(AyahRef r, String suraName) => r.from == r.to
    ? trf('سورة {0} — آية {1}', [suraName, toArabicDigits(r.from)])
    : trf('سورة {0} — الآيات {1}–{2}', [suraName, toArabicDigits(r.from), toArabicDigits(r.to)]);
