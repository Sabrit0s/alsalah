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
      expect(
        File('android/app/src/main/res/raw/${s.file}.mp3').existsSync(),
        isTrue,
        reason: 'ملف الصوت مش موجود في res/raw',
      );
    });
  }
}
