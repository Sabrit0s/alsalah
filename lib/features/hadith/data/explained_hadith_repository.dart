import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// حديث مع شرحه، من الموسوعة الحديثية المترجمة (HadeethEnc.com).
/// النص كله زي ما هو في المصدر، من غير أي تعديل.
class ExplainedHadith {
  const ExplainedHadith({
    required this.id,
    required this.title,
    required this.text,
    required this.attribution,
    required this.grade,
    required this.explanation,
    required this.hints,
    required this.reference,
    required this.categories,
  });

  final int id;
  final String title;
  final String text;

  /// الراوي والتخريج (زي "متفق عليه").
  final String attribution;

  /// الدرجة (زي "صحيح").
  final String grade;
  final String explanation;

  /// من فوائد الحديث.
  final List<String> hints;

  /// المراجع (كتب الحديث والشروح).
  final String reference;
  final List<int> categories;

  static ExplainedHadith? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = int.tryParse('${j['id']}');
    final text = j['hadeeth'];
    if (id == null || text is! String || text.trim().isEmpty) return null;
    String str(String k) => j[k] is String ? (j[k] as String).trim() : '';
    return ExplainedHadith(
      id: id,
      title: str('title'),
      text: text.trim(),
      attribution: str('attribution'),
      grade: str('grade'),
      explanation: str('explanation'),
      hints: [
        if (j['hints'] is List)
          for (final h in j['hints'] as List)
            if (h is String && h.trim().isNotEmpty) h.trim(),
      ],
      reference: str('reference'),
      categories: [
        if (j['categories'] is List)
          for (final c in j['categories'] as List) ?int.tryParse('$c'),
      ],
    );
  }
}

/// قسم من أقسام الموسوعة.
class HadithCategory {
  const HadithCategory(this.id, this.title, this.parentId);
  final int id;
  final String title;
  final int? parentId;
}

class ExplainedHadithBook {
  ExplainedHadithBook(this.hadiths, this.categories) {
    // التذكير من قسم "الفضائل والآداب" (كل فروعه)، ولو مش موجود من كل الأحاديث.
    final roots = [
      for (final c in categories)
        if (c.parentId == null && c.title.trim() == kReminderRootCategory) c.id,
    ];
    final ids = <int>{...roots};
    var grew = true;
    while (grew) {
      grew = false;
      for (final c in categories) {
        if (c.parentId != null && ids.contains(c.parentId) && ids.add(c.id)) grew = true;
      }
    }
    final pool = [
      for (final h in hadiths)
        if (h.categories.any(ids.contains)) h,
    ];
    reminderPool = pool.isEmpty ? hadiths : pool;
  }

  final List<ExplainedHadith> hadiths;
  final List<HadithCategory> categories;

  /// الأحاديث اللي بتتبعت في الإشعار.
  late final List<ExplainedHadith> reminderPool;

  ExplainedHadith? byId(int id) {
    for (final h in hadiths) {
      if (h.id == id) return h;
    }
    return null;
  }
}

ExplainedHadithBook parseExplainedHadiths(String raw) {
  final j = jsonDecode(raw) as Map<String, dynamic>;
  final hadiths = [
    for (final e in j['hadeeths'] as List) ?ExplainedHadith.fromJson(e),
  ]
    // الإشعار بيعرض بس اللي معاه شرح.
    ..removeWhere((h) => h.explanation.isEmpty);
  final cats = [
    for (final c in (j['categories'] as List? ?? const []))
      if (c is Map && int.tryParse('${c['id']}') != null)
        HadithCategory(
          int.parse('${c['id']}'),
          '${c['title'] ?? ''}',
          int.tryParse('${c['parent_id']}'),
        ),
  ];
  return ExplainedHadithBook(hadiths, cats);
}

/// القسم اللي أحاديث التذكير بتيجي منه.
const String kReminderRootCategory = 'الفضائل والآداب';

class ExplainedHadithRepository {
  static const asset = 'content/hadith/hadeethenc-ar.json';
  static Future<ExplainedHadithBook>? _book;

  static Future<ExplainedHadithBook> load() => _book ??= () async {
        final raw = await rootBundle.loadString(asset);
        return compute(parseExplainedHadiths, raw);
      }();
}

/// حديث كل تذكير: بيتغيّر مع كل تذكير ومع كل يوم، وبيلف على كل الأحاديث.
/// [day] عدد الأيام من 1970، و[slot] رقم التذكير في اليوم.
int hadithIndexFor(int day, int slot, int slotsPerDay, int count) {
  if (count <= 0) return 0;
  final n = day * slotsPerDay + slot;
  // خطوة أولية كبيرة عشان الأحاديث اللي ورا بعض في الموسوعة ماتجيش ورا بعض.
  const step = 7919;
  return (n * step) % count;
}
