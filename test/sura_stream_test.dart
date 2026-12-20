import 'dart:io';
import 'dart:typed_data';

import 'package:alsalah/features/audio/data/sura_stream.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:convert';

import 'fixtures/tone_files.dart';

/// ملف MP3 صغير: ID3، وفريم Info، و[frames] فريمات صوت (128k، 44100، مونو)،
/// وفي الآخر TAG بتاع ID3v1. كل فريم مليان بالرقم [fill].
Uint8List fakeMp3(int frames, int fill) {
  const len = 417; // 144 * 128000 / 44100
  Uint8List frame(bool info) {
    final f = Uint8List(len)..fillRange(4, len, fill);
    f.setAll(0, [0xFF, 0xFB, 0x90, 0xC0]);
    if (info) f.setAll(4 + 17, 'Info'.codeUnits);
    return f;
  }

  final b = BytesBuilder()
    ..add([0x49, 0x44, 0x33, 3, 0, 0, 0, 0, 0, 20])
    ..add(Uint8List(20))
    ..add(frame(true));
  for (var i = 0; i < frames; i++) {
    b.add(frame(false));
  }
  b.add('TAG'.codeUnits);
  b.add(Uint8List(125));
  return b.toBytes();
}

void main() {
  test('بنلاقي فريمات الصوت بس ونحسب المدة بالظبط', () {
    final s = mp3Span(fakeMp3(10, 7))!;
    expect(s.start, 30 + 417);
    expect(s.end - s.start, 10 * 417);
    expect(s.micros, 10 * 1152 * 1000000 ~/ 44100);
    expect(s.sampleRate, 44100);
    expect(s.mono, isTrue);
    expect(mp3Span(Uint8List.fromList(List.filled(1000, 3))), isNull);
  });

  test('السورة المتصلة: فريمات الآيات ورا بعض ومكان كل آية', () async {
    final dir = await Directory.systemTemp.createTemp('sura');
    final paths = <String>[];
    for (var a = 1; a <= 3; a++) {
      final f = File('${dir.path}/00100$a.mp3');
      await f.writeAsBytes(fakeMp3(a * 2, a));
      paths.add(f.path);
    }
    final spans = (await scanFiles(paths)).cast<Mp3Span>();
    final s = SuraStream(paths: paths, spans: spans, ayas: const [1, 2, 3]);
    expect(s.length, (2 + 4 + 6) * 417);
    expect(s.startsMs[0], 0);
    expect(s.startsMs[1], 2 * 1152 * 1000 ~/ 44100);
    expect(s.indexAt(0), 0);
    expect(s.indexAt(s.startsMs[2] + 1), 2);

    final all = <int>[];
    final r = await s.request();
    await for (final c in r.stream) {
      all.addAll(c);
    }
    expect(all.length, s.length);
    // أول بايتات الآية التانية بعد فريمات الأولى على طول (من غير ID3 ولا Info).
    expect(all.sublist(2 * 417, 2 * 417 + 5), [0xFF, 0xFB, 0x90, 0xC0, 2]);

    // طلب جزء من النص (زي ما المشغّل بيعمل لما بيقدّم).
    final part = await s.request(2 * 417 - 2, 2 * 417 + 6);
    final got = <int>[];
    await for (final c in part.stream) {
      got.addAll(c);
    }
    expect(got, all.sublist(2 * 417 - 2, 2 * 417 + 6));
    expect(part.sourceLength, s.length);

    // الحساب بيتحفظ ويتقري تاني.
    final cache = File('${dir.path}/.spans.json');
    final first = await cachedSpans(paths, cache);
    final again = await cachedSpans(paths, cache);
    expect(again.map((e) => e!.end), first.map((e) => e!.end));
    await dir.delete(recursive: true);
  });

  test('ملف MP3 حقيقي من LAME: بنشيل فريم Info والمدة حوالي ثانيتين', () {
    final b = base64Decode(kTone1);
    final s = mp3Span(b)!;
    expect(s.sampleRate, 22050);
    expect(s.micros, inInclusiveRange(1950000, 2150000));
    expect(s.start, greaterThan(0));
    expect(s.end, lessThanOrEqualTo(b.length));
  });
}
