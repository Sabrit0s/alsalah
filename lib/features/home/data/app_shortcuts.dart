import 'package:flutter/foundation.dart';
import 'package:quick_actions/quick_actions.dart';

import '../../../core/i18n/tr.dart';
import '../../../core/notifications/notification_service.dart';
import '../../audio/presentation/player_launcher.dart';
import 'app_links.dart';

/// اختصارات الضغط الطويل على أيقونة التطبيق (أندرويد و iOS).
/// بتتكتب بلغة التطبيق، وبتتحدث لما اللغة تتغير.
class AppShortcuts {
  AppShortcuts._();

  static const QuickActions _actions = QuickActions();
  static const String player = 'player';
  static bool _ready = false;
  static String? _lastKey;

  static bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// الاختصارات بالترتيب اللي بتظهر بيه: (النوع، الاسم، الأيقونة على أندرويد).
  static List<(String, String, String)> items() => [
        ('${kPayloadOpenPrefix}quran', tr('المصحف'), 'ic_sc_quran'),
        (player, tr('التلاوة'), 'ic_sc_listen'),
        ('${kPayloadOpenPrefix}adhkar', tr('الأذكار'), 'ic_sc_adhkar'),
        ('${kPayloadOpenPrefix}qibla', tr('القبلة'), 'ic_sc_qibla'),
      ];

  /// الضغط على اختصار بيفتح شاشته (التلاوة ليها طريقها).
  static void handle(String type) {
    if (type == player) {
      PlayerLauncher.request();
    } else if (type.startsWith(kPayloadOpenPrefix)) {
      NotificationService.instance.openPayload(type);
    }
  }

  static Future<void> init() async {
    if (!_supported) return;
    try {
      await _actions.initialize(handle);
      _ready = true;
      await update();
    } catch (e) {
      debugPrint('App shortcuts init failed: $e');
    }
  }

  static Future<void> update() async {
    if (!_ready) return;
    final list = items();
    final key = list.map((e) => e.$2).join('|');
    if (key == _lastKey) return;
    _lastKey = key;
    final android = defaultTargetPlatform == TargetPlatform.android;
    try {
      await _actions.setShortcutItems([
        for (final (type, title, icon) in list)
          ShortcutItem(
            type: type,
            localizedTitle: title,
            icon: android ? icon : null,
          ),
      ]);
    } catch (e) {
      debugPrint('App shortcuts update failed: $e');
    }
  }
}
