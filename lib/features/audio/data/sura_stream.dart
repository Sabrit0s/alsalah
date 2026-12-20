// StreamAudioSource لسه تجريبي في just_audio، بس هو الطريقة اللي بتشغّل
// صوت متصل من كذا ملف من غير ما نكتب ملف جديد.
// ignore_for_file: experimental_member_use

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:just_audio/just_audio.dart';

/// جزء الصوت في ملف MP3: من أول فريم صوت لحد آخر فريم، ومدته.
class Mp3Span {
  const Mp3Span(this.start, this.end, this.micros, this.sampleRate, this.mono);
  final int start;
  final int end;
  final int micros;
  final int sampleRate;
  final bool mono;

  Map<String, Object> toJson() =>
      {'s': start, 'e': end, 'u': micros, 'r': sampleRate, 'm': mono};
  static Mp3Span fromJson(Map<String, dynamic> j) => Mp3Span(
        j['s'] as int,
        j['e'] as int,
        j['u'] as int,
        j['r'] as int,
        j['m'] as bool,
      );
}

const _br1 = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320];
const _br2 = [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160];
const _sr = {
  3: [44100, 48000, 32000], // MPEG1
  2: [22050, 24000, 16000], // MPEG2
  0: [11025, 12000, 8000], // MPEG2.5
};

class _Frame {
  const _Frame(this.length, this.samples, this.sampleRate, this.version, this.mono);
  final int length;
  final int samples;
  final int sampleRate;
  final int version;
  final bool mono;
}

_Frame? _frameAt(Uint8List b, int i) {
  if (i + 4 > b.length) return null;
  if (b[i] != 0xFF || (b[i + 1] & 0xE0) != 0xE0) return null;
  final version = (b[i + 1] >> 3) & 3;
  final layer = (b[i + 1] >> 1) & 3;
  if (version == 1 || layer != 1) return null; // Layer III بس
  final brIdx = (b[i + 2] >> 4) & 0xF;
  final srIdx = (b[i + 2] >> 2) & 3;
  if (brIdx == 0 || brIdx == 15 || srIdx == 3) return null;
  final pad = (b[i + 2] >> 1) & 1;
  final mono = ((b[i + 3] >> 6) & 3) == 3;
  final sr = _sr[version]![srIdx];
  final mpeg1 = version == 3;
  final br = (mpeg1 ? _br1 : _br2)[brIdx] * 1000;
  final len = (mpeg1 ? 144 : 72) * br ~/ sr + pad;
  if (len < 24) return null;
  return _Frame(len, mpeg1 ? 1152 : 576, sr, version, mono);
}

bool _isInfoFrame(Uint8List b, int i, _Frame f) {
  final side = f.version == 3 ? (f.mono ? 17 : 32) : (f.mono ? 9 : 17);
  bool tagAt(int p, String t) {
    if (p + 4 > b.length) return false;
    for (var k = 0; k < 4; k++) {
      if (b[p + k] != t.codeUnitAt(k)) return false;
    }
    return true;
  }

  final p = i + 4 + side;
  return tagAt(p, 'Xing') || tagAt(p, 'Info') || tagAt(i + 4 + 32, 'VBRI');
}

/// بيلاقي فريمات الصوت في ملف MP3 (من غير ID3 وفريم Xing/Info)، وبيحسب مدتها
/// من عدد الفريمات بالظبط. null لو الملف مش MP3 مفهوم.
Mp3Span? mp3Span(Uint8List b) {
  var i = 0;
  // ID3v2 (ممكن يتكرر)
  while (i + 10 <= b.length && b[i] == 0x49 && b[i + 1] == 0x44 && b[i + 2] == 0x33) {
    final size = (b[i + 6] & 0x7F) << 21 |
        (b[i + 7] & 0x7F) << 14 |
        (b[i + 8] & 0x7F) << 7 |
        (b[i + 9] & 0x7F);
    final footer = (b[i + 5] & 0x10) != 0 ? 10 : 0;
    i += 10 + size + footer;
  }
  // أول فريم حقيقي: فريمين ورا بعض صح.
  _Frame? first;
  final limit = b.length < i + 65536 ? b.length : i + 65536;
  for (; i < limit; i++) {
    final f = _frameAt(b, i);
    if (f != null && _frameAt(b, i + f.length) != null) {
      first = f;
      break;
    }
  }
  if (first == null) return null;
  if (_isInfoFrame(b, i, first)) i += first.length;
  final start = i;
  var frames = 0;
  var end = i;
  while (true) {
    final f = _frameAt(b, i);
    if (f == null || f.sampleRate != first.sampleRate) break;
    if (i + f.length > b.length) break;
    frames++;
    i += f.length;
    end = i;
  }
  if (frames == 0) return null;
  final micros = frames * first.samples * 1000000 ~/ first.sampleRate;
  return Mp3Span(start, end, micros, first.sampleRate, first.mono);
}

/// يحسب مكان الصوت في كل ملف (في isolate عشان ما يقفلش الشاشة).
Future<List<Mp3Span?>> scanFiles(List<String> paths) => Isolate.run(() {
      return [
        for (final p in paths)
          () {
            try {
              return mp3Span(File(p).readAsBytesSync());
            } catch (_) {
              return null;
            }
          }(),
      ];
    });

/// سورة كاملة كملف صوت واحد متصل: بنلزق فريمات ملفات الآيات ورا بعض وقت
/// التشغيل (من غير ما نكتب ملف جديد)، فمفيش وقفة بين الآية والتانية.
class SuraStream extends StreamAudioSource {
  SuraStream({
    required this.paths,
    required this.spans,
    required this.ayas,
    super.tag,
  }) {
    var offset = 0;
    var micros = 0;
    for (final s in spans) {
      _offsets.add(offset);
      startsMs.add(micros ~/ 1000);
      offset += s.end - s.start;
      micros += s.micros;
    }
    length = offset;
    totalMs = micros ~/ 1000;
  }

  final List<String> paths;
  final List<Mp3Span> spans;

  /// رقم كل آية بالترتيب، وبداية كل واحدة بالملّي ثانية جوه الصوت المتصل.
  final List<int> ayas;
  final List<int> startsMs = [];
  final List<int> _offsets = [];
  late final int length;
  late final int totalMs;

  /// ترتيب الآية الشغالة عند المكان ده.
  int indexAt(int ms) {
    var lo = 0;
    var hi = startsMs.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (startsMs[mid] <= ms) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final from = (start ?? 0).clamp(0, length);
    final to = (end ?? length).clamp(from, length);
    return StreamAudioResponse(
      sourceLength: length,
      contentLength: to - from,
      offset: from,
      contentType: 'audio/mpeg',
      stream: _read(from, to),
    );
  }

  Stream<List<int>> _read(int from, int to) async* {
    var pos = from;
    var k = _fileAt(pos);
    while (pos < to && k < spans.length) {
      final s = spans[k];
      final inFile = pos - _offsets[k];
      final fileFrom = s.start + inFile;
      final take = (s.end - fileFrom).clamp(0, to - pos);
      if (take > 0) {
        yield* File(paths[k]).openRead(fileFrom, fileFrom + take);
        pos += take;
      }
      k++;
    }
  }

  int _fileAt(int pos) {
    var lo = 0;
    var hi = _offsets.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (_offsets[mid] <= pos) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }
}

/// مفتاح الكاش: لو أي ملف اتغير حجمه بنعيد الحساب.
String spansKey(List<String> paths) {
  final b = StringBuffer();
  for (final p in paths) {
    b.write(p.split('/').last);
    b.write(':');
    b.write(File(p).lengthSync());
    b.write(';');
  }
  return b.toString();
}

/// بيقرا/بيحفظ حساب الملفات في ملف json جنب الآيات عشان المرة الجاية تبقى فورية.
Future<List<Mp3Span?>> cachedSpans(List<String> paths, File cache) async {
  final key = spansKey(paths);
  try {
    if (await cache.exists()) {
      final j = jsonDecode(await cache.readAsString()) as Map<String, dynamic>;
      if (j['key'] == key) {
        return [
          for (final s in j['spans'] as List)
            s == null ? null : Mp3Span.fromJson(s as Map<String, dynamic>),
        ];
      }
    }
  } catch (_) {}
  final spans = await scanFiles(paths);
  try {
    await cache.writeAsString(jsonEncode({
      'key': key,
      'spans': [for (final s in spans) s?.toJson()],
    }));
  } catch (_) {}
  return spans;
}
