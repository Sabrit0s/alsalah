import '../../../core/i18n/tr.dart';
/// بيانات سورة من ملف Tanzil (quran-data.xml).
class Sura {
  const Sura({
    required this.index,
    required String name,
    required this.ayaCount,
    required this.isMeccan,
    this.tName = '',
  }) : arName = name;

  final int index;

  /// الاسم العربي زي ما هو في Tanzil (ده اللي بيظهر في المصحف نفسه).
  final String arName;

  /// الاسم بالحروف اللاتينية من Tanzil (tname)، للواجهة الإنجليزي.
  final String tName;

  /// الاسم اللي بيظهر في الواجهة حسب اللغة.
  String get name => AppLang.isEnglish && tName.isNotEmpty ? tName : arName;
  final int ayaCount;
  final bool isMeccan;
}

/// موضع في المصحف (سورة + آية).
class QuranPosition {
  const QuranPosition(this.sura, this.aya);
  final int sura;
  final int aya;

  @override
  bool operator ==(Object other) =>
      other is QuranPosition && other.sura == sura && other.aya == aya;

  @override
  int get hashCode => Object.hash(sura, aya);

  static QuranPosition? tryParse(String s) {
    final parts = s.split(':');
    if (parts.length != 2) return null;
    final a = int.tryParse(parts[0]);
    final b = int.tryParse(parts[1]);
    return (a == null || b == null) ? null : QuranPosition(a, b);
  }
}

/// نتيجة بحث.
class QuranSearchHit {
  const QuranSearchHit(this.position, this.text);
  final QuranPosition position;
  final String text;
}

/// الأرقام العربية: 12 ← ١٢
/// الأرقام بالعربي في الواجهة العربي، وبالإنجليزي في الواجهة الإنجليزي.
String toArabicDigits(int n) => AppLang.isEnglish ? '$n' : quranDigits(n);

/// أرقام عربية دايمًا (لعلامات نهاية الآية جوه نص المصحف).
String quranDigits(int n) {
  const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return n.toString().split('').map((c) => digits[int.parse(c)]).join();
}

/// تبسيط النص للبحث: إزالة التشكيل وعلامات الرسم العثماني وتوحيد الألف والياء.
/// (للبحث فقط — النص المعروض لا يتغير أبدًا.)
String normalizeArabic(String s) {
  final noMarks = s.replaceAll(
    RegExp('[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'),
    '',
  );
  return noMarks
      .replaceAll(RegExp('[ٱأإآ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
