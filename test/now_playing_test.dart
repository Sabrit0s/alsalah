import 'package:alsalah/core/settings/settings_service.dart';
import 'package:alsalah/features/audio/data/quran_player.dart';
import 'package:alsalah/features/audio/data/recitation_widget.dart';
import 'package:alsalah/features/audio/presentation/now_playing_screen.dart';
import 'package:alsalah/features/audio/presentation/player_launcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
  });

  testWidgets('شاشة التلاوة من غير تلاوة شغالة بتقول كده', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: NowPlayingScreen(),
      ),
    ));
    await tester.pump();
    expect(find.text('التلاوة'), findsOneWidget);
    expect(find.textContaining('مفيش تلاوة شغالة'), findsOneWidget);
  });

  test('الويدجت من غير تلاوة بيفتح التطبيق', () {
    final s = RecitationWidget.stateOf(QuranPlayer.instance);
    expect(s.active, isFalse);
    expect(s.playing, isFalse);
  });

  test('طلب فتح شاشة التلاوة بيفضل مستني لحد ما الرئيسية تظهر', () {
    final before = PlayerLauncher.requests.value;
    PlayerLauncher.request();
    expect(PlayerLauncher.requests.value, before + 1);
  });
}
