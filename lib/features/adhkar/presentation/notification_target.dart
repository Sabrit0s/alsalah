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
import '../../../core/i18n/tr.dart';
import '../../audio/presentation/listen_screen.dart';
import '../../home/data/app_links.dart';
import '../../prayer_times/presentation/prayer_times_screen.dart';
import '../../qibla/presentation/qibla_screen.dart';
import '../../quran/data/quran_repository.dart';
import '../../quran/presentation/quran_index_screen.dart';
import '../../quran/presentation/sura_reader_screen.dart';
import 'adhkar_home_screen.dart';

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
  // روابط الويدجت واختصارات أيقونة التطبيق.
  if (payload.startsWith(kPayloadOpenPrefix)) {
    return switch (payload.substring(kPayloadOpenPrefix.length)) {
      'quran' => const QuranIndexScreen(),
      'adhkar' => const AdhkarHomeScreen(),
      'qibla' => const QiblaScreen(),
      'prayers' => const PrayerTimesScreen(),
      'listen' => const ListenScreen(),
      _ => null,
    };
  }
  if (payload.startsWith(kPayloadAyaPrefix)) {
    final parts = payload.substring(kPayloadAyaPrefix.length).split(':');
    final sura = parts.isNotEmpty ? int.tryParse(parts[0]) : null;
    final aya = parts.length > 1 ? int.tryParse(parts[1]) : null;
    if (sura == null || aya == null || sura < 1 || sura > 114) return null;
    return AyahLinkScreen(sura: sura, aya: aya);
  }
  return null;
}

/// بيفتح المصحف على آية معينة (من ويدجت آية وذكر).
class AyahLinkScreen extends StatelessWidget {
  const AyahLinkScreen({super.key, required this.sura, required this.aya});
  final int sura;
  final int aya;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<QuranData>(
      future: QuranRepository.load(),
      builder: (context, snap) {
        final data = snap.data;
        if (data != null) {
          final count = data.sura(sura).ayaCount;
          return SuraReaderScreen(
            data: data,
            sura: sura,
            initialAya: aya.clamp(1, count),
          );
        }
        return Scaffold(
          appBar: AppBar(title: Text(tr('المصحف'))),
          body: const Center(child: CircularProgressIndicator()),
        );
      },
    );
  }
}
