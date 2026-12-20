import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../../../core/settings/settings_service.dart';
import '../../quran/data/quran_repository.dart';
import '../domain/audio_models.dart';
import '../domain/playlist.dart';
import 'audio_repository.dart';
import '../../../core/i18n/tr.dart';

/// ملف آية واحدة جوه قايمة التشغيل.
class _Track {
  const _Track(
    this.item,
    this.itemIndex,
    this.aya,
    this.suraName,
    this.reciterName,
    this.ayaCount,
  );
  final PlaylistItem item;
  final int itemIndex;
  final int aya;
  final String suraName;
  final String reciterName;
  final int ayaCount;
}

/// مؤقّت النوم: بعد كام دقيقة، أو آخر السورة.
enum SleepMode { off, minutes, suraEnd }

/// مشغّل التلاوة: بيشغّل ملفات الآيات من الموبايل (بدون إنترنت).
class QuranPlayer extends ChangeNotifier {
  QuranPlayer._() {
    _player.currentIndexStream.listen((i) {
      if (i == null) return;
      final tracks = _tracks;
      if (tracks != null) {
        if (i >= tracks.length) return;
        final t = tracks[i];
        final suraChanged =
            _lastTrack != null && _lastTrack!.itemIndex != t.itemIndex;
        if (suraChanged && sleepMode == SleepMode.suraEnd) {
          // السورة اللي قبلها خلصت: نقف على أول السورة الجاية.
          unawaited(_player.pause());
          _clearSleep();
        }
        _lastTrack = t;
        reciterId = t.item.reciterId;
        reciterName = t.reciterName;
        sura = t.item.sura;
        suraName = t.suraName;
        ayaCount = t.ayaCount;
        currentAya = t.aya;
        _saveResume();
        notifyListeners();
      } else if (i < _ayas.length) {
        currentAya = _ayas[i];
        notifyListeners();
      }
    });
    _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        isPlaying = false;
        if (sleepMode == SleepMode.suraEnd) _clearSleep();
        // القايمة خلصت: المرة الجاية "كمّل" يبدأ من الأول.
        if (_tracks != null) {
          unawaited(SettingsService.instance.setListenResumeJson(null));
        }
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

  /// تكرار السورة أو القايمة كلها.
  bool repeatAll = false;
  List<int> _ayas = const [];

  /// اسم قايمة التشغيل الشغالة (null لو سورة لوحدها أو حفظ).
  String? queueTitle;
  List<_Track>? _tracks;
  List<PlaylistItem>? _queueItems;
  _Track? _lastTrack;

  SleepMode sleepMode = SleepMode.off;
  DateTime? sleepAt;
  Timer? _sleepTimer;

  bool get hasSession => sura != null;

  /// عدد آيات السورة الشغالة (للعرض: آية 5 من 286).
  int? ayaCount;

  /// وضع الحفظ: تكرار مقطع، فمفيش تنقّل بين السور.
  bool isHifz = false;

  /// مكان التشغيل جوه الآية الحالية ومدتها (لشريط التقدّم).
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Duration get position => _player.position;
  Duration? get duration => _player.duration;
  Future<void> seek(Duration d) => _player.seek(d);

  /// فيه سورة قبل/بعد الحالية يقدر يروح لها؟
  bool get canPreviousSura {
    if (isHifz || sura == null) return false;
    final tracks = _tracks;
    if (tracks != null) return (_lastTrack?.itemIndex ?? 0) > 0;
    return sura! > 1;
  }

  bool get canNextSura {
    if (isHifz || sura == null) return false;
    final tracks = _tracks;
    if (tracks != null) {
      final cur = _lastTrack?.itemIndex ?? 0;
      return tracks.any((t) => t.itemIndex > cur);
    }
    return sura! < 114;
  }

  /// يروح للسورة اللي بعدها (+1) أو اللي قبلها (-1). في القايمة بينقل جوه
  /// القايمة، وفي السورة لوحدها بيشغّل السورة اللي جنبها بنفس الشيخ لو
  /// متحمّلة. بيرجع رقم السورة اللي مش متحمّلة لو ماقدرش، أو null لو نجح.
  Future<int?> skipSura(int step) async {
    final tracks = _tracks;
    if (tracks != null) {
      final cur = _lastTrack?.itemIndex ?? 0;
      final target = step > 0
          ? tracks.indexWhere((t) => t.itemIndex > cur)
          : tracks.indexWhere(
              (t) => t.itemIndex == _previousItemIndex(tracks, cur),
            );
      if (target < 0) return null;
      await _player.seek(Duration.zero, index: target);
      if (!_player.playing) unawaited(_player.play());
      return null;
    }
    final current = sura;
    final id = reciterId;
    if (current == null || id == null || isHifz) return null;
    final next = current + step;
    if (next < 1 || next > 114) return null;
    final reciter = (await AudioRepository.reciters())
        .where((r) => r.id == id)
        .firstOrNull;
    if (reciter == null) return next;
    final data = await QuranRepository.load();
    final s = data.sura(next);
    final n = await playSura(
      reciter: reciter,
      sura: next,
      suraName: s.name,
      ayaCount: s.ayaCount,
    );
    return n == 0 ? next : null;
  }

  int _previousItemIndex(List<_Track> tracks, int cur) {
    var best = -1;
    for (final t in tracks) {
      if (t.itemIndex < cur && t.itemIndex > best) best = t.itemIndex;
    }
    return best;
  }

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
      sources.add(
        AudioSource.file(
          f.path,
          tag: MediaItem(
            id: '${reciter.id}:$sura:$a',
            title: trf('سورة {0} — آية {1}', [suraName, a]),
            album: tr('الصلاح'),
            artist: reciter.name,
          ),
        ),
      );
      ayas.add(a);
    }
    if (sources.isEmpty) return 0;

    _resetQueue();
    isHifz = false;
    this.ayaCount = ayaCount;
    reciterId = reciter.id;
    reciterName = reciter.name;
    this.sura = sura;
    this.suraName = suraName;
    _ayas = ayas;
    currentAya = ayas.first;
    await _player.setAudioSources(sources, initialIndex: 0);
    await _applyLoop();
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
      sources.add(
        AudioSource.file(
          f.path,
          tag: MediaItem(
            id: '${reciter.id}:$sura:$a:$i',
            title: trf('حفظ: سورة {0} — آية {1}', [suraName, a]),
            album: tr('الصلاح'),
            artist: reciter.name,
          ),
        ),
      );
    }
    _resetQueue();
    isHifz = true;
    ayaCount = null;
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

  /// يشغّل قايمة سور (ممكن بأكتر من شيخ) ورا بعض، من السورة رقم [startIndex]
  /// والآية [startAya]. السور اللي مش متحمّلة بتتخطّى. بيرجع عدد الآيات.
  Future<int> playQueue({
    required String title,
    required List<PlaylistItem> items,
    int startIndex = 0,
    int startAya = 1,
  }) async {
    final data = await QuranRepository.load();
    final reciters = {
      for (final r in await AudioRepository.reciters()) r.id: r,
    };
    final tracks = <_Track>[];
    final sources = <AudioSource>[];
    var initial = 0;
    for (var n = 0; n < items.length; n++) {
      final item = items[n];
      final reciter = reciters[item.reciterId];
      if (reciter == null) continue; // شيخ اتشال من التطبيق
      final m = await AudioRepository.manifest(reciter.id);
      final s = data.sura(item.sura);
      for (var a = 1; a <= s.ayaCount; a++) {
        if (!await AudioRepository.isReady(m, item.sura, a)) continue;
        if (n == startIndex && a == startAya) initial = tracks.length;
        final f = await AudioRepository.fileFor(reciter.id, item.sura, a);
        sources.add(
          AudioSource.file(
            f.path,
            tag: MediaItem(
              id: '${reciter.id}:${item.sura}:$a:$n',
              title: trf('سورة {0} — آية {1}', [s.name, a]),
              album: title,
              artist: reciter.name,
            ),
          ),
        );
        tracks.add(_Track(item, n, a, s.name, reciter.name, s.ayaCount));
      }
    }
    if (sources.isEmpty) return 0;

    isHifz = false;
    queueTitle = title;
    _queueItems = List.unmodifiable(items);
    _tracks = tracks;
    _lastTrack = null;
    _ayas = const [];
    final t = tracks[initial];
    reciterId = t.item.reciterId;
    reciterName = t.reciterName;
    sura = t.item.sura;
    suraName = t.suraName;
    ayaCount = t.ayaCount;
    currentAya = t.aya;
    await _player.setAudioSources(sources, initialIndex: initial);
    await _applyLoop();
    notifyListeners();
    unawaited(_player.play());
    return sources.length;
  }

  /// آخر مكان وقف فيه المستخدم في قايمة تشغيل (أو null).
  ListenResume? get resume =>
      ListenResume.decode(SettingsService.instance.listenResumeJson);

  Future<int> resumeLast() async {
    final r = resume;
    if (r == null) return 0;
    return playQueue(
      title: r.title,
      items: r.items,
      startIndex: r.index,
      startAya: r.aya,
    );
  }

  void _saveResume() {
    final t = _lastTrack;
    final items = _queueItems;
    final title = queueTitle;
    if (t == null || items == null || title == null) return;
    unawaited(
      SettingsService.instance.setListenResumeJson(
        ListenResume(
          title: title,
          items: items,
          index: t.itemIndex,
          aya: t.aya,
        ).encode(),
      ),
    );
  }

  void _resetQueue() {
    queueTitle = null;
    _tracks = null;
    _queueItems = null;
    _lastTrack = null;
  }

  Future<void> _applyLoop() => _player.setLoopMode(
    repeatAya
        ? LoopMode.one
        : repeatAll
        ? LoopMode.all
        : LoopMode.off,
  );

  Future<void> setRepeatAll(bool v) async {
    repeatAll = v;
    if (v) repeatAya = false;
    await _applyLoop();
    notifyListeners();
  }

  /// مؤقّت النوم: [minutes] > 0 يوقف بعد المدة دي، و0 يوقف آخر السورة،
  /// وnull يلغيه.
  void setSleep(int? minutes) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    if (minutes == null) {
      _clearSleep();
    } else if (minutes == 0) {
      sleepMode = SleepMode.suraEnd;
      sleepAt = null;
    } else {
      sleepMode = SleepMode.minutes;
      sleepAt = DateTime.now().add(Duration(minutes: minutes));
      _sleepTimer = Timer(Duration(minutes: minutes), () {
        unawaited(_player.pause());
        _clearSleep();
      });
    }
    notifyListeners();
  }

  void _clearSleep() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    sleepMode = SleepMode.off;
    sleepAt = null;
    notifyListeners();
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
    if (repeatAya) repeatAll = false;
    await _applyLoop();
    notifyListeners();
  }

  Future<void> next() => _player.seekToNext();
  Future<void> previous() => _player.seekToPrevious();

  Future<void> stop() async {
    await _player.stop();
    _resetQueue();
    _clearSleep();
    sura = null;
    suraName = null;
    currentAya = null;
    ayaCount = null;
    isHifz = false;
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
}) => [
  for (var r = 0; r < rangeRepeat; r++)
    for (var a = fromAya; a <= toAya; a++)
      for (var k = 0; k < verseRepeat; k++) a,
];
