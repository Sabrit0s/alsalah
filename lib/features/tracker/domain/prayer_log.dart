import 'dart:convert';
import '../../../core/i18n/tr.dart';

/// حالة صلاة في يوم.
enum PrayerMark {
  none('-', 'لسه'),
  prayed('p', 'صليتها'),
  mosque('m', 'في المسجد'),
  missed('x', 'فاتتني'),
  madeUp('q', 'قضيتها');

  const PrayerMark(this.code, this._label);
  final String code;
  final String _label;
  String get label => tr(_label);

  static PrayerMark fromCode(String c) =>
      values.firstWhere((m) => m.code == c, orElse: () => none);

  bool get done => this == prayed || this == mosque || this == madeUp;
}

/// أسماء الصلوات الخمس بالترتيب.
List<String> get kFivePrayers => [tr('الفجر'), tr('الظهر'), tr('العصر'), tr('المغرب'), tr('العشاء')];

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime? parseDayKey(String k) {
  final p = k.split('-');
  if (p.length != 3) return null;
  final y = int.tryParse(p[0]), m = int.tryParse(p[1]), d = int.tryParse(p[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

/// سجل الصلوات: لكل يوم 5 حروف (حرف لكل صلاة). محفوظ على الموبايل بس.
class PrayerLog {
  PrayerLog([Map<String, String>? days]) : _days = days ?? {};

  final Map<String, String> _days;

  /// بنحتفظ بسنة وشوية بس.
  static const int keepDays = 400;

  PrayerMark mark(DateTime day, int prayer) {
    final s = _days[dayKey(day)];
    if (s == null || prayer < 0 || prayer >= s.length) return PrayerMark.none;
    return PrayerMark.fromCode(s[prayer]);
  }

  List<PrayerMark> marks(DateTime day) => [for (var i = 0; i < 5; i++) mark(day, i)];

  void setMark(DateTime day, int prayer, PrayerMark m) {
    if (prayer < 0 || prayer >= 5) return;
    final k = dayKey(day);
    final chars = (_days[k] ?? '-----').split('');
    while (chars.length < 5) {
      chars.add('-');
    }
    chars[prayer] = m.code;
    final s = chars.join();
    if (s == '-----') {
      _days.remove(k);
    } else {
      _days[k] = s;
    }
  }

  /// الصلوات اللي متعلّم عليها "فاتتني" ولسه ما اتقضتش، من الأحدث للأقدم.
  List<(DateTime, int)> outstanding() {
    final out = <(DateTime, int)>[];
    for (final e in _days.entries) {
      final d = parseDayKey(e.key);
      if (d == null) continue;
      for (var i = 0; i < e.value.length && i < 5; i++) {
        if (e.value[i] == PrayerMark.missed.code) out.add((d, i));
      }
    }
    out.sort((a, b) {
      final c = b.$1.compareTo(a.$1);
      return c != 0 ? c : a.$2.compareTo(b.$2);
    });
    return out;
  }

  /// إحصائيات الأيام من [from] لـ [to] (الاتنين داخلين).
  LogStats stats(DateTime from, DateTime to) {
    var done = 0, mosque = 0, missed = 0, total = 0;
    for (var d = DateTime(from.year, from.month, from.day);
        !d.isAfter(to);
        d = DateTime(d.year, d.month, d.day + 1)) {
      for (final m in marks(d)) {
        total++;
        if (m.done) done++;
        if (m == PrayerMark.mosque) mosque++;
        if (m == PrayerMark.missed) missed++;
      }
    }
    return LogStats(done: done, mosque: mosque, missed: missed, total: total);
  }

  /// عدد الأيام ورا بعض اللي الخمس صلوات فيها متعلّم عليهم، لحد [today].
  /// النهارده بيتحسب بس لو خلص، عشان السلسلة ماتتقطعش في نص اليوم.
  int streak(DateTime today) {
    bool full(DateTime d) => marks(d).every((m) => m.done);
    var d = DateTime(today.year, today.month, today.day);
    var n = 0;
    if (full(d)) n++;
    d = DateTime(d.year, d.month, d.day - 1);
    while (full(d)) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  void prune(DateTime today) {
    final cutoff = DateTime(today.year, today.month, today.day - keepDays);
    _days.removeWhere((k, _) {
      final d = parseDayKey(k);
      return d == null || d.isBefore(cutoff);
    });
  }

  String encode() => jsonEncode(_days);

  static PrayerLog decode(String? raw) {
    if (raw == null || raw.isEmpty) return PrayerLog();
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return PrayerLog();
      return PrayerLog({
        for (final e in j.entries)
          if (e.key is String && e.value is String && parseDayKey(e.key as String) != null)
            e.key as String: e.value as String,
      });
    } on FormatException {
      return PrayerLog();
    }
  }
}

class LogStats {
  const LogStats({required this.done, required this.mosque, required this.missed, required this.total});
  final int done;
  final int mosque;
  final int missed;
  final int total;
}
