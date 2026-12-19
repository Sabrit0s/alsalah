import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../domain/audio_models.dart';
import 'audio_repository.dart';

/// مشغّل التلاوة: بيشغّل ملفات الآيات من الموبايل (بدون إنترنت).
class QuranPlayer extends ChangeNotifier {
  QuranPlayer._() {
    _player.currentIndexStream.listen((i) {
      if (i != null && i < _ayas.length) {
        currentAya = _ayas[i];
        notifyListeners();
      }
    });
    _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        isPlaying = false;
      } else {
        isPlaying = state.playing;
      }
      notifyListeners();
    });
  }

  static final QuranPlayer instance = QuranPlayer._();

  final AudioPlayer _player = AudioPlayer();

  String? reciterId;
  String? reciterName;
  int? sura;
  String? suraName;
  int? currentAya;
  bool isPlaying = false;
  bool repeatAya = false;
  List<int> _ayas = const [];

  bool get hasSession => sura != null;

  /// يشغّل سورة من آية معيّنة. لازم تكون الآيات متحمّلة.
  /// بيرجع عدد الآيات المتحمّلة اللي اتشغّلت.
  Future<int> playSura({
    required Reciter reciter,
    required int sura,
    required String suraName,
    required int ayaCount,
    int fromAya = 1,
  }) async {
    final m = await AudioRepository.manifest(reciter.id);
    final sources = <AudioSource>[];
    final ayas = <int>[];
    for (var a = fromAya; a <= ayaCount; a++) {
      if (!await AudioRepository.isReady(m, sura, a)) continue;
      final f = await AudioRepository.fileFor(reciter.id, sura, a);
      sources.add(AudioSource.file(
        f.path,
        tag: MediaItem(
          id: '${reciter.id}:$sura:$a',
          title: 'سورة $suraName — آية $a',
          album: 'الصلاح',
          artist: reciter.name,
        ),
      ));
      ayas.add(a);
    }
    if (sources.isEmpty) return 0;

    reciterId = reciter.id;
    reciterName = reciter.name;
    this.sura = sura;
    this.suraName = suraName;
    _ayas = ayas;
    currentAya = ayas.first;
    await _player.setAudioSources(sources, initialIndex: 0);
    await _player.setLoopMode(repeatAya ? LoopMode.one : LoopMode.off);
    notifyListeners();
    unawaited(_player.play());
    return sources.length;
  }

  /// وضع الحفظ: تكرار من آية لآية. كل آية [verseRepeat] مرة، والمقطع كله
  /// [rangeRepeat] مرة (0 = من غير ما يقف). بيرجع عدد الملفات اللي اتشغّلت.
  /// لازم كل آيات المقطع تكون متحمّلة.
  Future<int> playRange({
    required Reciter reciter,
    required int sura,
    required String suraName,
    required int fromAya,
    required int toAya,
    int verseRepeat = 1,
    int rangeRepeat = 1,
  }) async {
    final m = await AudioRepository.manifest(reciter.id);
    for (var a = fromAya; a <= toAya; a++) {
      if (!await AudioRepository.isReady(m, sura, a)) return 0;
    }
    final order = hifzOrder(
      fromAya: fromAya,
      toAya: toAya,
      verseRepeat: verseRepeat,
      rangeRepeat: rangeRepeat == 0 ? 1 : rangeRepeat,
    );
    final sources = <AudioSource>[];
    for (var i = 0; i < order.length; i++) {
      final a = order[i];
      final f = await AudioRepository.fileFor(reciter.id, sura, a);
      sources.add(AudioSource.file(
        f.path,
        tag: MediaItem(
          id: '${reciter.id}:$sura:$a:$i',
          title: 'حفظ: سورة $suraName — آية $a',
          album: 'الصلاح',
          artist: reciter.name,
        ),
      ));
    }
    reciterId = reciter.id;
    reciterName = reciter.name;
    this.sura = sura;
    this.suraName = suraName;
    _ayas = order;
    currentAya = order.first;
    repeatAya = false;
    await _player.setAudioSources(sources, initialIndex: 0);
    await _player.setLoopMode(rangeRepeat == 0 ? LoopMode.all : LoopMode.off);
    notifyListeners();
    unawaited(_player.play());
    return sources.length;
  }

  Future<void> toggle() async {
    if (_player.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  Future<void> toggleRepeat() async {
    repeatAya = !repeatAya;
    await _player.setLoopMode(repeatAya ? LoopMode.one : LoopMode.off);
    notifyListeners();
  }

  Future<void> next() => _player.seekToNext();
  Future<void> previous() => _player.seekToPrevious();

  Future<void> stop() async {
    await _player.stop();
    sura = null;
    suraName = null;
    currentAya = null;
    isPlaying = false;
    notifyListeners();
  }
}

/// ترتيب الآيات في وضع الحفظ: كل آية تتكرر [verseRepeat] مرة،
/// والمقطع كله يتكرر [rangeRepeat] مرة.
List<int> hifzOrder({
  required int fromAya,
  required int toAya,
  int verseRepeat = 1,
  int rangeRepeat = 1,
}) =>
    [
      for (var r = 0; r < rangeRepeat; r++)
        for (var a = fromAya; a <= toAya; a++)
          for (var k = 0; k < verseRepeat; k++) a,
    ];
