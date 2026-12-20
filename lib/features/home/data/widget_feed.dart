import '../../../core/i18n/tr.dart';
import '../../adhkar/domain/short_dhikr.dart';
import '../../quran/data/selected_ayat_repository.dart';
import '../../quran/domain/ayah_selection.dart';
import '../../quran/data/quran_repository.dart';
import '../../reminders/domain/ayah_reminder_plan.dart';
import '../../reminders/domain/dhikr_reminder_plan.dart';

/// اللي ويدجت "آية وذكر" بيعرضه، محسوب من نفس قوايم التذكيرات.
///
/// كل صف بيبدأ بوقته (ملّي ثانية)، والويدجت بيعرض آخر صف وقته جه،
/// وبيصحّي نفسه على وقت الصف اللي بعده. النصوص من المصحف وقايمة الأذكار
/// الموثقة زي ما هي، من غير أي تعديل.
class WidgetFeed {
  WidgetFeed._();

  /// فواصل ما بتظهرش في نص القرآن ولا الأذكار.
  static const String field = '\u001F';
  static const String row = '\u001E';

  static String encode(List<List<String>> rows) => rows
      .map((r) => r.map((s) => s.replaceAll(field, ' ').replaceAll(row, ' ')).join(field))
      .join(row);

  static List<List<String>> decode(String s) => s.isEmpty
      ? const []
      : [for (final r in s.split(row)) r.split(field)];

  /// آية اليوم في أول كل يوم، وبعدها آيات التذكير في مواعيدها (لو شغال).
  /// الصف: وقت | العنوان | النص | سورة/آية.
  static List<List<String>> ayahRows({
    required DateTime now,
    required int days,
    required QuranData data,
    required List<AyahRef> ayat,
    required int everyMinutes,
  }) {
    if (ayat.isEmpty) return const [];
    final today = DateTime(now.year, now.month, now.day);
    List<String> rowOf(DateTime at, AyahRef ref, String title) => [
          '${at.millisecondsSinceEpoch}',
          title,
          passagePlainText(data, ref),
          '${ref.sura}/${ref.from}',
        ];
    final rows = <(DateTime, List<String>)>[];
    for (var d = 0; d < days; d++) {
      final day = DateTime(today.year, today.month, today.day + d);
      final ref = ayat[dailyIndex(day, ayat.length)];
      final label = ayahRefLabel(ref, data.sura(ref.sura).name);
      rows.add((day, rowOf(day, ref, '${tr('آية اليوم')} • $label')));
    }
    if (everyMinutes > 0) {
      // من أول اليوم (مفيش تذكير الساعة 12 بالليل)، عشان الويدجت يعرض اللي فات من النهارده كمان.
      for (final t in AyahReminderPlan.times(today, days, everyMinutes)) {
        final ref = ayat[reminderIndex(AyahReminderPlan.slotOf(t), ayat.length)];
        rows.add((t, rowOf(t, ref, ayahRefLabel(ref, data.sura(ref.sura).name))));
      }
    }
    rows.sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final r in rows) r.$2];
  }

  /// الذكر بيتغير في مواعيد تذكير الذكر، ولو التذكير مقفول بيتغير كل ساعة.
  /// الصف: وقت | الذكر | رقمه.
  static List<List<String>> dhikrRows({
    required DateTime now,
    required int days,
    required int everyMinutes,
    required List<int> phrases,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final every = everyMinutes > 0 ? everyMinutes : 60;
    return [
      for (final t in DhikrReminderPlan.times(today, days, every))
        () {
          final i = DhikrReminderPlan.phraseFor(t, phrases);
          return ['${t.millisecondsSinceEpoch}', kShortDhikr[i], '$i'];
        }(),
    ];
  }

  /// الأذكار اللي زرار "ذكر تاني" بيلف عليها: رقم | نص.
  static List<List<String>> phraseRows(List<int> phrases) => [
        for (final i in phrases)
          if (i >= 0 && i < kShortDhikr.length) ['$i', kShortDhikr[i]],
      ];
}
