import 'dart:io';

import 'package:alsalah/features/prayer_times/data/adhan_sounds.dart';
import 'package:flutter_test/flutter_test.dart';

/// كل صوت أذان: id مش مكرر، وأي تسجيل لازم يكون له ملف ومصدر وإذن.
void main() {
  final sounds = parseAdhanSounds(
    File('content/adhan/sounds.json').readAsStringSync(),
  );

  test('الصوت الافتراضي موجود ومفيش تكرار', () {
    expect(sounds.first.id, 'default');
    expect(sounds.map((s) => s.id).toSet().length, sounds.length);
  });

  for (final s in sounds.where((s) => s.kind == AdhanSoundKind.recording)) {
    test('تسجيل الأذان: ${s.id}', () {
      expect(s.file, isNotNull);
      expect(RegExp(r'^[a-z0-9_]+$').hasMatch(s.file!), isTrue,
          reason: 'أسماء ملفات أندرويد: حروف صغيرة وأرقام و _ بس');
      expect(s.source?.trim(), isNotEmpty, reason: 'مفيش مصدر');
      expect(s.license?.trim(), isNotEmpty, reason: 'مفيش إذن/ترخيص');
      expect(s.muezzin?.trim(), isNotEmpty, reason: 'اسم المؤذن');
      final pbxproj =
          File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
      for (final f in [s.file!, ?s.fajrFile]) {
        expect(RegExp(r'^adhan_[a-z0-9_]+$').hasMatch(f), isTrue,
            reason: 'لازم يبدأ بـ adhan_ عشان keep.xml');
        expect(
          File('android/app/src/main/res/raw/$f.mp3').existsSync(),
          isTrue,
          reason: 'ملف الصوت مش موجود في res/raw',
        );
        expect(File('ios/Runner/Sounds/$f.caf').existsSync(), isTrue,
            reason: 'نسخة iOS مش موجودة');
        expect(pbxproj.contains('path = Sounds/$f.caf;'), isTrue,
            reason: 'نسخة iOS مش مضافة لـ Runner في Xcode');
      }
    });
  }
}
