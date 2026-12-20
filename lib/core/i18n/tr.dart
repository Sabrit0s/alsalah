import 'package:flutter/foundation.dart';

import 'en.dart';

/// لغة الواجهة: عربي (الأصل) أو إنجليزي. المحتوى الشرعي نفسه (القرآن والأحاديث
/// والأذكار والأدعية) بيفضل زي ما هو بالعربي في اللغتين.
class AppLang {
  AppLang._();

  static final ValueNotifier<bool> english = ValueNotifier(false);

  static bool get isEnglish => english.value;
}

/// النص بلغة الواجهة. المفتاح هو النص العربي نفسه.
String tr(String ar) => AppLang.isEnglish ? (kEn[ar] ?? ar) : ar;

/// زي [tr] لنص فيه أماكن {0} و{1}... بتتملي بالقيم.
String trf(String ar, List<Object?> args) {
  var s = tr(ar);
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', '${args[i]}');
  }
  return s;
}
