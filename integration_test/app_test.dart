// تجربة التطبيق على موبايل حقيقي أو محاكي (مش اختبار وحدات).
// التشغيل: flutter test integration_test
// بتفتح كل شاشة من الرئيسية وترجع، وبتتأكد إن الإشعارات بتتجدول على الجهاز.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:alsalah/core/location/location_auto_update.dart';
import 'package:alsalah/core/notifications/adhan_player.dart';
import 'package:alsalah/core/settings/settings_service.dart';
import 'package:alsalah/features/onboarding/presentation/location_picker.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, Scaffold;
import 'package:alsalah/core/notifications/notification_service.dart';
import 'package:alsalah/core/share/share_video.dart';
import 'package:alsalah/features/audio/data/quran_player.dart';
import 'package:alsalah/features/audio/data/sura_stream.dart';
import 'package:just_audio/just_audio.dart' show ProcessingState;
import 'package:just_audio_background/just_audio_background.dart' show MediaItem;
import 'package:alsalah/features/quran/presentation/page_reader_screen.dart';
import 'package:alsalah/main.dart' as app;
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/fixtures/tone_files.dart';

Future<void> wait(WidgetTester tester, [int seconds = 2]) async {
  // الرئيسية فيها ساعة بتتحدث كل ثانية، فمش بنستنى pumpAndSettle.
  for (var i = 0; i < seconds * 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// اللي على الشاشة، عشان لو التجربة وقعت نعرف كانت فين.
String onScreen(WidgetTester tester) {
  final screens = tester.allWidgets
      .map((w) => w.runtimeType.toString())
      .where((n) => n.endsWith('Screen'))
      .toSet();
  final texts = tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
      .take(20)
      .join(' | ');
  return 'الشاشات: $screens. النصوص: $texts';
}

// المربعات تحت الكروت، والـ ListView مش بيبني اللي برا الشاشة، فبننزل لحد ما يبان.
Future<void> show(WidgetTester tester, String label) async {
  // بنستنى الرئيسية تظهر (لحد 20 ثانية)، ولو ما ظهرتش بنكتب اللي على الشاشة.
  for (var i = 0; i < 20 && find.byType(Scrollable).evaluate().isEmpty; i++) {
    await wait(tester, 1);
  }
  if (find.byType(Scrollable).evaluate().isEmpty) {
    fail('الرئيسية ما ظهرتش. ${onScreen(tester)}');
  }
  // بننزل لحد ما النص يتبني (find.text(...).first بيوقع لو مفيش نتايج،
  // فمش بنستخدم scrollUntilVisible).
  final list = find.byType(Scrollable).first;
  for (var i = 0; i < 30 && find.text(label).evaluate().isEmpty; i++) {
    await tester.drag(list, const Offset(0, -200));
    await wait(tester, 1);
  }
  if (find.text(label).evaluate().isEmpty) {
    fail('"$label" مش على الرئيسية. ${onScreen(tester)}');
  }
  // بنسحب القايمة اللي فيها النص (زي ما المستخدم بيعمل) لحد ما ييجي في نص الشاشة.
  final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
  final target = find.text(label).first;
  final scroller = find
      .ancestor(of: target, matching: find.byType(Scrollable))
      .first;
  var c = tester.getCenter(target);
  for (var i = 0; i < 10; i++) {
    c = tester.getCenter(target);
    if (c.dy > 100 && c.dy < screen.height - 100) return;
    final dy = (c.dy - screen.height / 2).clamp(-300.0, 300.0);
    await tester.drag(scroller, Offset(0, -dy));
    await wait(tester, 1);
  }
  fail('"$label" مش جوه الشاشة (مكانه $c والشاشة $screen). ${onScreen(tester)}');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('كل شاشات الرئيسية بتفتح والإشعارات بتتجدول', (tester) async {
    // مستخدم خلّص الترحيب وموقعه القاهرة.
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'user_name': 'أحمد',
      'location_lat': 30.0444,
      'location_lng': 31.2357,
      'location_city': 'القاهرة',
      'notif_dhikr_every_minutes': 60,
    });

    await app.main();
    await wait(tester, 6);
    await show(tester, 'المصحف');
    expect(find.text('المصحف'), findsWidgets);

    // القبلة بتطلب إذن الكاميرا من النظام، فبنجربها في اختبارات الوحدات بس.
    for (final label in ['المصحف', 'الاستماع', 'الأذكار', 'المواقيت', 'الإعدادات']) {
      await show(tester, label);
      await tester.tap(find.text(label).first);
      await wait(tester, 3);
      expect(tester.takeException(), isNull, reason: label);
      // لو الضغطة ما فتحتش شاشة، الرجوع هيقفل التطبيق والاختبار هيعلّق، فبنوقف هنا.
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      expect(nav.canPop(), isTrue, reason: 'الضغط على $label ما فتحش شاشة');
      // زرار الرجوع بتاع الموبايل (pageBack بيدوّر على زرار flutter/material بس).
      await tester.binding.handlePopRoute();
      await wait(tester);
      expect(find.byType(Scrollable), findsWidgets, reason: 'رجوع من $label');
    }

    // الضغط على ويدجت "آية وذكر" بيفتح المصحف على الآية (بالصفحات، الطريقة الافتراضية).
    NotificationService.instance.openPayload('aya:2:255');
    await wait(tester, 4);
    expect(find.byType(PageReaderScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await wait(tester);

    await NotificationService.instance.rescheduleAll();
    final pending = await FlutterLocalNotificationsPlugin()
        .pendingNotificationRequests();
    expect(pending, isNotEmpty);
    // الأذان + أذكار الصباح والمساء + تذكير الذكر.
    expect(pending.any((n) => n.payload == kPayloadMorning), isTrue);
    expect(pending.any((n) => (n.payload ?? '').startsWith(kPayloadTasbihPrefix)),
        isTrue);
  });

  testWidgets('التلاوة المتصلة: الصوت بيعدّي من ملف الآية الأولى للتانية من غير ما يقف', (tester) async {
    final dir = await Directory.systemTemp.createTemp('tones');
    final paths = <String>[];
    for (final (i, b64) in [kTone1, kTone2].indexed) {
      final f = File('${dir.path}/00100${i + 1}.mp3');
      await f.writeAsBytes(base64Decode(b64));
      paths.add(f.path);
    }
    final spans = (await scanFiles(paths)).cast<Mp3Span>();
    final stream = SuraStream(
      paths: paths,
      spans: spans,
      ayas: const [1, 2],
      tag: MediaItem(id: 'test:1', title: 'tone'),
    );
    final p = QuranPlayer.instance;
    await p.debugPlayStream(stream);
    // بنستنى لحد ما الصوت يعدّي نص الملف التاني (لحد 15 ثانية).
    final target = Duration(milliseconds: stream.startsMs[1] + 800);
    var reached = false;
    for (var i = 0; i < 150; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (p.position >= target) {
        reached = true;
        break;
      }
    }
    expect(reached, isTrue,
        reason: 'المكان وقف عند ${p.position}، والحالة ${p.debugProcessingState}');
    expect(p.debugProcessingState, isNot(ProcessingState.idle));
    await p.stop();
    await dir.delete(recursive: true);
  });

  testWidgets('ملف سورة كامل (شيوخ mp3quran) بيشتغل زي ما هو من غير تقسيم آيات', (tester) async {
    final dir = await Directory.systemTemp.createTemp('whole');
    final f = File('${dir.path}/000.mp3');
    // ملفين ورا بعض في ملف واحد، زي ملف سورة فيه أكتر من آية.
    await f.writeAsBytes([...base64Decode(kTone1), ...base64Decode(kTone2)]);
    final stream = SuraStream(
      paths: [f.path],
      spans: [Mp3Span(0, await f.length(), 0, 0, false)],
      ayas: const [0],
      tag: MediaItem(id: 'test:whole', title: 'whole'),
    );
    final p = QuranPlayer.instance;
    await p.debugPlayStream(stream);
    var reached = false;
    for (var i = 0; i < 150; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (p.position >= const Duration(milliseconds: 600)) {
        reached = true;
        break;
      }
    }
    expect(reached, isTrue,
        reason: 'المكان وقف عند ${p.position}، والحالة ${p.debugProcessingState}');
    await p.stop();
    await dir.delete(recursive: true);
  });

  testWidgets('فيديو الآية: صورة ثابتة وصوت الشيخ في ملف MP4', (tester) async {
    final dir = await Directory.systemTemp.createTemp('video');
    final audios = <String>[];
    for (final (i, b64) in [kTone1, kTone2].indexed) {
      final f = File('${dir.path}/00100${i + 1}.mp3');
      await f.writeAsBytes(base64Decode(b64));
      audios.add(f.path);
    }
    // صورة 360×360 لونها أخضر.
    final rec = ui.PictureRecorder();
    ui.Canvas(rec).drawRect(
      const ui.Rect.fromLTWH(0, 0, 360, 360),
      ui.Paint()..color = const ui.Color(0xFF0F3D2E),
    );
    final img = await rec.endRecording().toImage(360, 360);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    final imagePath = '${dir.path}/card.png';
    await File(imagePath).writeAsBytes(png!.buffer.asUint8List());
    final out = await AyahVideo.make(
      imagePath: imagePath,
      audioPaths: audios,
      outPath: '${dir.path}/ayah.mp4',
    );
    final f = File(out);
    expect(await f.exists(), isTrue);
    final bytes = await f.readAsBytes();
    expect(bytes.length, greaterThan(2000));
    // ملف MP4: فيه "ftyp" في أوله.
    expect(String.fromCharCodes(bytes.sublist(4, 8)), 'ftyp');
    await dir.delete(recursive: true);
  });

  testWidgets('الأذان الكامل: بيشتغل في ميعاده ويكمّل، وزرار الإيقاف بيوقفه', (tester) async {
    await NotificationService.instance.init();
    await AdhanPlayer.scheduleAll([
      AdhanAlarm(
        id: 999,
        at: DateTime.now().add(const Duration(seconds: 3)),
        title: 'اختبار الأذان',
        body: 'test',
        file: 'adhan_haram_1',
        stopLabel: 'إيقاف الأذان',
        hint: 'hint',
      ),
    ]);
    var playing = false;
    for (var i = 0; i < 40 && !playing; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      playing = await AdhanPlayer.isPlaying();
    }
    expect(playing, isTrue, reason: 'الأذان ما اشتغلش في ميعاده');
    // بعد 5 ثواني لسه شغال (مش بيقف في النص).
    await tester.pump(const Duration(seconds: 5));
    expect(await AdhanPlayer.isPlaying(), isTrue, reason: 'الأذان وقف لوحده');
    await AdhanPlayer.stop();
    var stopped = false;
    for (var i = 0; i < 20 && !stopped; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      stopped = !await AdhanPlayer.isPlaying();
    }
    expect(stopped, isTrue, reason: 'زرار الإيقاف ما وقفش الأذان');
    await AdhanPlayer.scheduleAll(const []);
  });

  testWidgets('ملف أذان من الموبايل: بيشتغل من مساره بنفس خدمة الأذان', (tester) async {
    await NotificationService.instance.init();
    final dir = await getApplicationSupportDirectory();
    final f = File('${dir.path}/adhan_test_custom.mp3');
    // نغمة الاختبار متكررة، علشان الملف يطول شوية.
    await f.writeAsBytes([for (var i = 0; i < 20; i++) ...base64Decode(kTone1)]);
    final ok = await AdhanPlayer.playNow(
      file: f.path,
      title: 'تجربة',
      stopLabel: 'إيقاف الأذان',
      hint: 'hint',
    );
    expect(ok, isTrue, reason: 'الخدمة ما اشتغلتش');
    var playing = false;
    for (var i = 0; i < 20 && !playing; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      playing = await AdhanPlayer.isPlaying();
    }
    expect(playing, isTrue, reason: 'ملف الموبايل ما اشتغلش');
    await AdhanPlayer.stop();
    var stopped = false;
    for (var i = 0; i < 20 && !stopped; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      stopped = !await AdhanPlayer.isPlaying();
    }
    expect(stopped, isTrue);
    await f.delete();
  });

  testWidgets('اختيار المدينة: المحافظة وبعدين المركز، والتحديث التلقائي ما بيوقعش', (tester) async {
    // التطبيق اشتغل في أول اختبار، فبنعرض شاشة اختيار الموقع لوحدها.
    final s = SettingsService.instance;
    await s.setLocation(latitude: 30.0444, longitude: 31.2357, cityName: 'القاهرة');
    // من غير إذن موقع، التحديث التلقائي مبيعملش حاجة ومبيطلبش إذن.
    expect(await LocationAutoUpdate.check(), isNull);

    var saved = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: LocationPicker(onSaved: () => saved++),
        ),
      ),
    ));
    await wait(tester, 3);
    expect(find.text('اختار المدينة أو المركز'), findsNothing, reason: onScreen(tester));

    await tester.tap(find.byKey(const ValueKey('gov-القاهرة')));
    await wait(tester, 2);
    await tester.tap(find.text('الشرقية').last);
    await wait(tester, 2);
    expect(s.cityName, 'الزقازيق');
    // اختيار المحافظة بس مبيقفلش الاختيار، علشان يختار مدينته.
    expect(saved, 0);

    await tester.tap(find.byKey(const ValueKey('city-الشرقية-الزقازيق')));
    await wait(tester, 2);
    await tester.tap(find.text('بلبيس').last);
    await wait(tester, 3);
    expect(s.cityName, 'بلبيس');
    expect(saved, 1);
    expect(s.latitude, closeTo(30.42, 0.1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('إشعار التلاوة بيظهر في لوحة الإشعارات وعليه اسم السورة', (tester) async {
    final dir = await Directory.systemTemp.createTemp('tones2');
    final paths = <String>[];
    for (final (i, b64) in [kTone1, kTone2].indexed) {
      final f = File('${dir.path}/00100${i + 1}.mp3');
      await f.writeAsBytes(base64Decode(b64));
      paths.add(f.path);
    }
    final spans = (await scanFiles(paths)).cast<Mp3Span>();
    final stream = SuraStream(
      paths: paths,
      spans: spans,
      ayas: const [1, 2],
      tag: MediaItem(id: 'test:notif', title: 'سورة الفاتحة', artist: 'test'),
    );
    final p = QuranPlayer.instance;
    await p.debugPlayStream(stream, loop: true);
    final plugin = FlutterLocalNotificationsPlugin();
    var found = <ActiveNotification>[];
    var all = <ActiveNotification>[];
    for (var i = 0; i < 40 && found.isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      all = await plugin
              .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin>()
              ?.getActiveNotifications() ??
          const [];
      found = [
        for (final n in all)
          if (n.channelId == 'com.ahmedsabry.alsalah.audio') n,
      ];
    }
    expect(found, isNotEmpty,
        reason: 'مفيش إشعار تلاوة. الحالة ${p.debugProcessingState}، '
            'الإشعارات: ${[for (final n in all) '${n.channelId}:${n.title}']}');
    expect(found.first.title, contains('الفاتحة'));
    await p.stop();
    await dir.delete(recursive: true);
  });
}
