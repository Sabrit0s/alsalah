import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import '../../../core/i18n/tr.dart';

/// ذكر واحد. النص منقول حرفيًا من المصدر بدون تعديل.
class Dhikr {
  const Dhikr({
    required this.id,
    required this.text,
    required this.count,
    required this.source,
    this.virtue,
  });

  final String id;
  final String text;

  /// عدد مرات التكرار.
  final int count;

  /// الفضل الوارد (إن وجد).
  final String? virtue;

  /// التخريج / المصدر.
  final String source;

  factory Dhikr.fromJson(Map<String, dynamic> j) => Dhikr(
        id: j['id'] as String,
        text: j['text'] as String,
        count: (j['count'] as num?)?.toInt() ?? 1,
        virtue: j['virtue'] as String?,
        source: j['source'] as String? ?? '',
      );
}

class AdhkarCategory {
  const AdhkarCategory({
    required this.id,
    required this.title,
    required this.items,
  });

  final String id;
  final String title;
  final List<Dhikr> items;

  factory AdhkarCategory.fromJson(Map<String, dynamic> j) => AdhkarCategory(
        id: j['id'] as String,
        title: j['title'] as String,
        items: (j['items'] as List)
            .map((e) => Dhikr.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// أقسام الأذكار المتاحة (بالترتيب اللي بيظهر للمستخدم).
enum AdhkarSection {
  morning('morning', 'أذكار الصباح', '☀️'),
  evening('evening', 'أذكار المساء', '🌙'),
  afterPrayer('after_prayer', 'الأذكار بعد الصلاة', '🕌'),
  sleep('sleep', 'أذكار النوم', '🛏️');

  const AdhkarSection(this.fileId, this._title, this.emoji);
  final String fileId;
  final String _title;
  String get title => tr(_title);
  final String emoji;
}

/// يقرأ الأذكار من content/adhkar/ (مدمجة في التطبيق، تعمل بدون إنترنت).
class AdhkarRepository {
  AdhkarRepository._();

  static final Map<AdhkarSection, AdhkarCategory> _cache = {};

  static Future<AdhkarCategory> load(AdhkarSection section) async {
    final cached = _cache[section];
    if (cached != null) return cached;
    final raw =
        await rootBundle.loadString('content/adhkar/${section.fileId}.json');
    final category =
        AdhkarCategory.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    _cache[section] = category;
    return category;
  }
}
