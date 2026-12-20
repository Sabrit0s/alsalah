import 'package:material_ui/material_ui.dart';

import 'now_playing_screen.dart';

/// طلبات فتح شاشة التلاوة من برا الشاشات (الإشعار أو الويدجت).
/// الرئيسية بتسمع ليها وبتفتح الشاشة فوق أي حاجة مفتوحة.
class PlayerLauncher {
  PlayerLauncher._();

  static final ValueNotifier<int> requests = ValueNotifier(0);

  static bool _pending = false;

  /// طلب فتح الشاشة (ممكن ييجي قبل ما الرئيسية تظهر، فبيفضل مستني).
  static void request() {
    _pending = true;
    requests.value++;
  }

  /// لو فيه طلب مستني بيفتح الشاشة ويمسحه.
  static void openIfPending(BuildContext context) {
    if (!_pending) return;
    _pending = false;
    open(context);
  }

  static bool _open = false;

  /// بيفتح شاشة التلاوة لو مش مفتوحة أصلًا.
  static Future<void> open(BuildContext context) async {
    if (_open) return;
    _open = true;
    try {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const NowPlayingScreen()));
    } finally {
      _open = false;
    }
  }
}
