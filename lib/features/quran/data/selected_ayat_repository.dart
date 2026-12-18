import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../domain/ayah_selection.dart';
import '../domain/quran_models.dart';
import 'quran_repository.dart';

/// الآيات المختارة لآية اليوم والتذكيرات (من content/quran/selected_ayat.json).
class SelectedAyatRepository {
  SelectedAyatRepository._();

  static Future<List<AyahRef>>? _future;

  static Future<List<AyahRef>> load() => _future ??= _load();

  static Future<List<AyahRef>> _load() async {
    final raw = await rootBundle.loadString('content/quran/selected_ayat.json');
    return parseSelectedAyat(raw);
  }
}

/// يحلل الملف (عام عشان الاختبارات).
List<AyahRef> parseSelectedAyat(String raw) {
  final j = jsonDecode(raw) as Map<String, dynamic>;
  return [for (final s in j['ayat'] as List) AyahRef.parse(s as String)];
}

/// نص المقطع للعرض، من نص Tanzil كما هو، وبعد كل آية رقمها.
String passageText(QuranData data, AyahRef r) => [
      for (var a = r.from; a <= r.to; a++)
        '${data.displayVerse(r.sura, a)} ﴿${toArabicDigits(a)}﴾',
    ].join(' ');

/// نص المقطع للإشعار: الآيات من غير أرقام (الإشعار فيه المرجع في العنوان).
String passagePlainText(QuranData data, AyahRef r) => [
      for (var a = r.from; a <= r.to; a++) data.displayVerse(r.sura, a),
    ].join(' ');
