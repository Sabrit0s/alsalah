import '../../fasting/presentation/fasting_screen.dart';
import '../../hadith/presentation/explained_hadith_screen.dart';
import '../../hadith/presentation/hadith_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/notifications/notification_service.dart';
import '../../khatma/presentation/khatma_screen.dart';
import '../../ramadan/presentation/imsakiya_screen.dart';
import '../data/adhkar_repository.dart';
import '../domain/short_dhikr.dart';
import 'adhkar_reader_screen.dart';
import 'tasbih_screen.dart';

/// الشاشة اللي تتفتح لما المستخدم يضغط على إشعار (أو null لو مالوش شاشة).
Widget? pageForNotification(String? payload) {
  if (payload == null) return null;
  if (payload == kPayloadMorning) {
    return const AdhkarReaderScreen(section: AdhkarSection.morning);
  }
  if (payload == kPayloadEvening) {
    return const AdhkarReaderScreen(section: AdhkarSection.evening);
  }
  if (payload == kPayloadKhatma) return const KhatmaScreen();
  if (payload == kPayloadImsakiya) return const ImsakiyaScreen();
  if (payload == kPayloadFasting) return const FastingScreen();
  if (payload.startsWith(kPayloadHadithPrefix)) {
    final id = int.tryParse(payload.substring(kPayloadHadithPrefix.length));
    if (id != null) return ExplainedHadithById(id: id);
    return const HadithScreen();
  }
  if (payload.startsWith(kPayloadTasbihPrefix)) {
    final i = int.tryParse(payload.substring(kPayloadTasbihPrefix.length));
    if (i == null || i < 0 || i >= kShortDhikr.length) {
      return const TasbihScreen();
    }
    return TasbihScreen(initialPhrase: i);
  }
  return null;
}
