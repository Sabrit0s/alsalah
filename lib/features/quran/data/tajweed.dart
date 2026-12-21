import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/tr.dart';

/// ألوان أحكام التجويد. النص نفسه من Tanzil زي ما هو، والألوان بتتحط فوقه
/// من أماكن الحروف المحسوبة من بيانات quran.com (`content/quran/tajweed.json`).
class TajweedGroup {
  const TajweedGroup(this.name, this.light, this.dark, this.rules);
  final String name;
  final Color light;
  final Color dark;
  final List<String> rules;
}

/// المجموعات زي ألوان مصاحف التجويد المعروفة.
const List<TajweedGroup> kTajweedGroups = [
  TajweedGroup('مد لازم 6 حركات', Color(0xFF9B1B1B), Color(0xFFFF8A80), ['madda_necessary']),
  TajweedGroup('مد واجب 4 أو 5 حركات', Color(0xFFD32F2F), Color(0xFFFF6E6E), ['madda_obligatory']),
  TajweedGroup('مد جائز 2 أو 4 أو 6 حركات', Color(0xFFE67E00), Color(0xFFFFB74D), ['madda_permissible']),
  TajweedGroup('مد طبيعي حركتين', Color(0xFFB08800), Color(0xFFE6C34A), ['madda_normal']),
  TajweedGroup('غنة وإخفاء وإدغام بغنة وإقلاب', Color(0xFF2E7D32), Color(0xFF81C784),
      ['ghunnah', 'ikhafa', 'ikhafa_shafawi', 'idgham_ghunnah', 'idgham_shafawi', 'iqlab']),
  TajweedGroup('قلقلة', Color(0xFF1565C0), Color(0xFF64B5F6), ['qalaqah']),
  TajweedGroup('ما لا يُلفظ وإدغام بلا غنة', Color(0xFF8E8E8E), Color(0xFF9E9E9E),
      ['ham_wasl', 'laam_shamsiyah', 'slnt', 'idgham_wo_ghunnah', 'idgham_mutajanisayn', 'idgham_mutaqaribayn']),
];

class Tajweed {
  Tajweed._();

  /// "سورة:آية" → [[من، لحد، رقم الحكم]...]، والأحكام بالترتيب.
  static Map<String, List<List<int>>>? _ayat;
  static List<String> _rules = const [];
  static final Map<String, TajweedGroup> _groupOf = {
    for (final g in kTajweedGroups)
      for (final r in g.rules) r: g,
  };

  static bool get isLoaded => _ayat != null;

  static Future<void> load() async {
    if (_ayat != null) return;
    final raw = await rootBundle.loadString('content/quran/tajweed.json');
    final (rules, ayat) = await compute(_parse, raw);
    _rules = rules;
    _ayat = ayat;
  }

  static (List<String>, Map<String, List<List<int>>>) _parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final rules = [for (final r in j['rules'] as List) r as String];
    final ayat = <String, List<List<int>>>{
      for (final e in (j['ayat'] as Map<String, dynamic>).entries)
        e.key: [
          for (final s in e.value as List) [for (final x in s as List) (x as num).toInt()],
        ],
    };
    return (rules, ayat);
  }

  static TajweedGroup? groupOf(String rule) => _groupOf[rule];

  /// نص من الآية (بيبدأ عند [offset] في نص Tanzil الكامل) متلوّن بالأحكام.
  /// لو البيانات مش محمّلة بيرجع النص زي ما هو.
  static List<TextSpan> spans(
    int sura,
    int aya,
    String text,
    int offset, {
    required bool dark,
  }) {
    final list = _ayat?['$sura:$aya'];
    if (list == null || list.isEmpty) return [TextSpan(text: text)];
    final end = offset + text.length;
    final out = <TextSpan>[];
    var pos = offset;
    for (final s in list) {
      final a = s[0] < offset ? offset : s[0];
      final b = s[1] > end ? end : s[1];
      if (b <= a || a < pos) continue;
      final g = _groupOf[_rules[s[2]]];
      if (g == null) continue;
      if (a > pos) out.add(TextSpan(text: text.substring(pos - offset, a - offset)));
      out.add(TextSpan(
        text: text.substring(a - offset, b - offset),
        style: TextStyle(color: dark ? g.dark : g.light),
      ));
      pos = b;
    }
    if (pos < end) out.add(TextSpan(text: text.substring(pos - offset)));
    return out;
  }
}

/// ورقة بتشرح الألوان.
Future<void> showTajweedLegend(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        children: [
          Text(tr('ألوان التجويد'), style: Theme.of(ctx).textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          for (final g in kTajweedGroups)
            ListTile(
              dense: true,
              leading: CircleAvatar(radius: 9, backgroundColor: dark ? g.dark : g.light),
              title: Text(tr(g.name)),
            ),
          Text(
            tr('الألوان مأخوذة من بيانات التجويد في quran.com، ومتطابقة حرف بحرف على نص المصحف من غير ما النص يتغير.'),
            style: Theme.of(ctx).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}
