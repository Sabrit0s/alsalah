import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

class Dua {
  const Dua({required this.text, this.source});
  final String text;
  final String? source;

  factory Dua.fromJson(Map<String, dynamic> j) =>
      Dua(text: j['text'] as String, source: j['source'] as String?);
}

class Dedication {
  const Dedication({
    required this.title,
    required this.name,
    required this.duas,
    required this.fridayEnabledByDefault,
    required this.fridayTextMale,
    required this.fridayTextFemale,
  });

  final String title;
  final String name;
  final List<Dua> duas;
  final bool fridayEnabledByDefault;
  final String fridayTextMale;
  final String fridayTextFemale;

  factory Dedication.fromJson(Map<String, dynamic> j) {
    final f = j['friday_reminder'] as Map<String, dynamic>;
    return Dedication(
      title: j['title'] as String,
      name: j['name'] as String,
      duas: (j['duas'] as List)
          .map((e) => Dua.fromJson(e as Map<String, dynamic>))
          .toList(),
      fridayEnabledByDefault: f['enabled_by_default'] as bool? ?? true,
      fridayTextMale: f['text_male'] as String,
      fridayTextFemale: f['text_female'] as String,
    );
  }
}

class AppInfo {
  const AppInfo({
    required this.nameAr,
    required this.nameEn,
    required this.slogan,
    required this.developer,
    required this.developerLabel,
    required this.version,
  });

  final String nameAr;
  final String nameEn;
  final String slogan;
  final String developer;
  final String developerLabel;
  final String version;

  factory AppInfo.fromJson(Map<String, dynamic> j) => AppInfo(
        nameAr: j['name_ar'] as String,
        nameEn: j['name_en'] as String,
        slogan: j['slogan'] as String,
        developer: j['developer'] as String,
        developerLabel: j['developer_label'] as String,
        version: j['version'] as String,
      );
}

/// يقرأ ملفات المحتوى من فولدر content/ (مدمجة في التطبيق).
/// لا يوجد أي نص شرعي مكتوب داخل الكود.
class ContentRepository {
  ContentRepository._();

  static Dedication? _dedication;
  static AppInfo? _appInfo;

  static Future<Dedication> dedication() async {
    return _dedication ??= Dedication.fromJson(
      await _loadJson('content/dedication.json'),
    );
  }

  static Future<AppInfo> appInfo() async {
    return _appInfo ??= AppInfo.fromJson(
      await _loadJson('content/app_info.json'),
    );
  }

  static Future<Map<String, dynamic>> _loadJson(String path) async {
    final raw = await rootBundle.loadString(path);
    return jsonDecode(raw) as Map<String, dynamic>;
  }
}
