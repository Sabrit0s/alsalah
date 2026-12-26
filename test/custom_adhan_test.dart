import 'dart:io';

import 'package:alsalah/core/settings/settings_service.dart';
import 'package:alsalah/features/prayer_times/data/adhan_sounds.dart';
import 'package:alsalah/features/prayer_times/data/custom_adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ملف أذان من موبايل المستخدم.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await SettingsService.init();
  });

  test('بنقبل ملفات الصوت بس', () {
    expect(CustomAdhan.isAudioName('azan.MP3'), isTrue);
    expect(CustomAdhan.isAudioName('fajr.m4a'), isTrue);
    expect(CustomAdhan.isAudioName('photo.jpg'), isFalse);
    expect(CustomAdhan.isAudioName('noext'), isFalse);
  });

  test('"ملف من موبايلك" في القايمة على أندرويد', () async {
    final all = await AdhanSoundsRepository.load();
    expect(all.any((s) => s.id == CustomAdhan.id), isTrue);
  });

  test('لو الملف اتمسح، بنرجع لأذان الحرم', () async {
    await SettingsService.instance.setCustomAdhan(fajr: false, path: '/nowhere/x.mp3', name: 'x.mp3');
    final s = await AdhanSoundsRepository.byId(CustomAdhan.id);
    expect(s.id, 'haram_1');
  });

  test('الملف الموجود بيتشغّل من مساره، والفجر من ملفه لو اختاره', () async {
    final dir = await Directory.systemTemp.createTemp('adhan');
    final a = File('${dir.path}/a.mp3')..writeAsBytesSync([1, 2, 3]);
    final f = File('${dir.path}/f.mp3')..writeAsBytesSync([1, 2, 3]);
    await SettingsService.instance.setCustomAdhan(fajr: false, path: a.path, name: 'a.mp3');
    var s = await AdhanSoundsRepository.byId(CustomAdhan.id);
    expect(s.kind, AdhanSoundKind.custom);
    expect(s.file, a.path);
    expect(s.fajrFile, isNull);
    await SettingsService.instance.setCustomAdhan(fajr: true, path: f.path, name: 'f.mp3');
    s = await AdhanSoundsRepository.byId(CustomAdhan.id);
    expect(s.fajrFile, f.path);
    await dir.delete(recursive: true);
  });
}
