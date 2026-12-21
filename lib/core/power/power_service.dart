import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// توفير البطارية والتشغيل التلقائي (أندرويد): من غيرهم الأذان ممكن يتأخر
/// أو ما يوصلش على موبايلات زي شاومي وأوبو وسامسونج.
class PowerService {
  PowerService._();

  static const _ch = MethodChannel('alsalah/power');

  static bool get supported => defaultTargetPlatform == TargetPlatform.android;

  /// التطبيق مستثنى من توفير البطارية؟ (true على أي نظام غير أندرويد.)
  static Future<bool> isExempt() async {
    if (!supported) return true;
    try {
      return await _ch.invokeMethod<bool>('isIgnoringBatteryOptimizations') ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<bool> requestExemption() async {
    if (!supported) return false;
    try {
      return await _ch.invokeMethod<bool>('requestIgnoreBatteryOptimizations') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openAutostart() async {
    if (!supported) return false;
    try {
      return await _ch.invokeMethod<bool>('openAutostartSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// الشركة المصنّعة (عشان نعرض "التشغيل التلقائي" بس للي محتاجينه).
  static Future<String> manufacturer() async {
    if (!supported) return '';
    try {
      return (await _ch.invokeMethod<String>('manufacturer') ?? '').toLowerCase();
    } catch (_) {
      return '';
    }
  }

  /// الشركات اللي معروفة إنها بتقفل التطبيقات في الخلفية.
  static bool needsAutostart(String maker) => const [
        'xiaomi', 'redmi', 'poco', 'oppo', 'realme', 'oneplus', 'vivo', 'iqoo',
        'huawei', 'honor', 'infinix', 'tecno', 'itel', 'letv', 'asus',
      ].any(maker.contains);
}
