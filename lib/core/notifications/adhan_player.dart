import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// الأذان الكامل على أندرويد: بيتشغّل كامل لحد آخره زي المنبّه، ويقف بدوسة
/// على زرار الصوت (حتى والشاشة مقفولة) أو بزرار "إيقاف الأذان" في الإشعار.
/// المواعيد بتتسجّل في أندرويد نفسه (AlarmManager) وبترجع بعد إعادة التشغيل.
class AdhanPlayer {
  AdhanPlayer._();

  static const _ch = MethodChannel('alsalah/adhan');

  static bool get supported => defaultTargetPlatform == TargetPlatform.android;

  static Future<void> scheduleAll(List<AdhanAlarm> alarms) async {
    if (!supported) return;
    try {
      await _ch.invokeMethod<int>('scheduleAll', {
        'items': [for (final a in alarms) a.toMap()],
      });
    } catch (e) {
      debugPrint('Failed to schedule full adhan: $e');
    }
  }

  /// الأذان شغال دلوقتي؟ (للتجربة على المحاكي.)
  static Future<bool> isPlaying() async {
    if (!supported) return false;
    try {
      return await _ch.invokeMethod<bool>('isPlaying') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// يشغّل الأذان دلوقتي بنفس طريقة الأذان في ميعاده (لتجربة الصوت).
  /// [file] اسم في res/raw أو مسار ملف كامل.
  static Future<bool> playNow({
    required String file,
    required String title,
    required String stopLabel,
    required String hint,
  }) async {
    if (!supported) return false;
    try {
      return await _ch.invokeMethod<bool>('playNow', {
            'file': file,
            'title': title,
            'body': '',
            'stop': stopLabel,
            'hint': hint,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stop() async {
    if (!supported) return;
    try {
      await _ch.invokeMethod<void>('stop');
    } catch (_) {}
  }
}

class AdhanAlarm {
  const AdhanAlarm({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
    required this.file,
    required this.stopLabel,
    required this.hint,
  });

  final int id;
  final DateTime at;
  final String title;
  final String body;

  /// ملف الأذان في res/raw من غير امتداد، أو مسار كامل لملف اختاره المستخدم.
  final String file;
  final String stopLabel;
  final String hint;

  Map<String, Object> toMap() => {
        'id': id,
        'at': at.millisecondsSinceEpoch,
        'title': title,
        'body': body,
        'file': file,
        'stop': stopLabel,
        'hint': hint,
      };
}
