import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/i18n/tr.dart';
import '../../../core/settings/settings_service.dart';
import '../../quran/data/quran_repository.dart';
import '../domain/audio_models.dart';
import '../domain/playlist.dart';
import 'audio_repository.dart';
import 'sura_stream.dart';

/// سورة واحدة جوه قايمة التشغيل: صوت متصل مركّب من ملفات الآيات.
class _Seg {
  _Seg({
    required this.stream,
    required this.item,
    required this.itemIndex,
    required this.reciterName,
    required this.suraName,
    required this.ayaCount,
    this.whole = false,
  });
  final SuraStream stream;

  /// ملف سورة كامل (شيخ من mp3quran): مفيش مواعيد آيات جوه الصوت.
  final bool whole;
  final PlaylistItem item;
  final int itemIndex;
  final String reciterName;
  final String suraName;
  final int ayaCount;
}

/// مؤقّت النوم: بعد كام دقيقة، أو آخر السورة.
enum SleepMode { off, minutes, suraEnd }

/// مشغّل التلاوة: بيشغّل ملفات الآيات من الموبايل (بدون إنترنت).
///
/// السورة بتتشغّل كصوت واحد متصل (ملفات الآيات بتتلزق ورا بعض وقت التشغيل)،
/// فمفيش وقفة بين الآية والتانية، والآية الشغالة بتتحسب من مكان التشغيل.
/// وضع الحفظ بس اللي بيشغّل ملف لكل آية عشان التكرار.
class QuranPlayer extends ChangeNotifier {
  QuranPlayer._() {
    _player.currentIndexStream.listen(_onIndex);
    _player
        .createPositionStream(
          minPeriod: const Duration(milliseconds: 100),
          maxPeriod: const Duration(milliseconds: 250),
        )
        .listen(_onPosition);
    _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        isPlaying = false;
        if (sleepMode == SleepMode.suraEnd) _clearSleep();
        if (queueTitle != null) {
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

  /// عدد آيات السورة الشغالة (للعرض: آية 5 من 286).
  int? ayaCount;

  /// وضع الحفظ: ملف لكل آية وتكرار مقطع، فمفيش تنقّل بين السور.
  bool isHifz = false;

  /// اسم قايمة التشغيل الشغالة (null لو سورة لوحدها أو حفظ).
  String? queueTitle;

  SleepMode sleepMode = SleepMode.off;
  DateTime? sleepAt;
  Timer? _sleepTimer;

  // السور المتصلة (للسورة لوحدها أو القايمة).
  final List<_Seg> _segs = [];
  List<PlaylistItem>? _queueItems;
  int _buildToken = 0;
  Future<void>? _appending;

  // وضع الحفظ: ترتيب الآيات (بالتكرار).
  List<int> _hifzAyas = const [];

  int _segIndex = 0;
  int _ayaIndex = 0;
  int? _repeatTarget;

  bool get hasSession => sura != null;

  /// مكان التشغيل جوه السورة ومدتها (لشريط التقدّم في شاشة التلاوة).
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Duration get position => _player.position;
  Duration? get duration => _player.duration;
  Future<void> seek(Duration d) => _player.seek(d);

  _Seg? get _seg =>
      _segIndex >= 0 && _segIndex < _segs.length ? _segs[_segIndex] : null;

  // ---------------- تشغيل ----------------

  /// يشغّل سورة من آية معيّنة، وبعد ما تخلص بيكمّل السورة اللي بعدها بنفس
  /// الشيخ لو متحمّلة. بيرجع عدد الآيات المتحمّلة اللي هتتشغّل.
  Future<int> playSura({
    required Reciter reciter,
    required int sura,
    required String suraName,
    required int ayaCount,
    int fromAya = 1,
  }) async {
    final token = ++_buildToken;
    final seg = await _buildSeg(PlaylistItem(reciter.id, sura), 0);
    if (seg == null || token != _buildToken) return 0;
    _reset();
    isHifz = false;
    _queueItems = null;
    _segs.add(seg);
    await _start(seg, fromAya);
    _scheduleAppend(token);
    if (seg.whole) return ayaCount;
    return seg.stream.ayas.where((a) => a >= fromAya).length;
  }

  /// يشغّل قايمة سور (ممكن بأكتر من شيخ) ورا بعض، من السورة رقم [startIndex]
  /// والآية [startAya]. السور اللي مش متحمّلة بتتخطّى. بيرجع عدد آيات أول سورة.
  Future<int> playQueue({
    required String title,
    required List<PlaylistItem> items,
    int startIndex = 0,
    int startAya = 1,
  }) async {
    final token = ++_buildToken;
    _Seg? first;
    var at = startIndex;
    for (; at < items.length; at++) {
      first = await _buildSeg(items[at], at);
      if (token != _buildToken) return 0;
      if (first != null) break;
    }
    if (first == null) return 0;
    _reset();
    isHifz = false;
    queueTitle = title;
    _queueItems = List.unmodifiable(items);
    _segs.add(first);
    await _start(first, at == startIndex ? startAya : 1);
    _scheduleAppend(token);
    return first.stream.ayas.length;
  }

  Future<void> _start(_Seg seg, int fromAya) async {
    _segIndex = 0;
    final i = seg.stream.ayas.indexWhere((a) => a >= fromAya);
    _ayaIndex = i < 0 ? 0 : i;
    _applySeg(seg, _ayaIndex);
    await _player.setAudioSources(
      [seg.stream],
      initialIndex: 0,
      initialPosition: Duration(milliseconds: seg.stream.startsMs[_ayaIndex]),
    );
    await _applyLoop();
    notifyListeners();
    unawaited(_player.play());
  }

  /// بيضيف السورة اللي بعدها للقايمة في الخلفية (واحدة واحدة)، عشان
  /// الصوت يكمّل وزرار "التالي" في الإشعار يروح للسورة الجاية.
  void _scheduleAppend(int token) {
    _appending = () async {
      // كفاية سورة واحدة جاهزة بعد اللي شغالة.
      while (token == _buildToken && _segs.length <= _segIndex + 1) {
        final next = await _nextItem();
        if (next == null || token != _buildToken) return;
        final seg = await _buildSeg(next.$1, next.$2);
        if (token != _buildToken) return;
        if (seg == null) {
          // مش متحمّلة: نجرّب اللي بعدها (في القايمة) أو نقف (في السورة).
          if (_queueItems == null) return;
          _skippedIndex = next.$2;
          continue;
        }
        _segs.add(seg);
        await _player.addAudioSource(seg.stream);
      }
    }();
  }

  int? _skippedIndex;

  /// السورة اللي بعد آخر واحدة في القايمة الحالية: (العنصر، رقمه).
  Future<(PlaylistItem, int)?> _nextItem() async {
    final last = _segs.isEmpty ? null : _segs.last;
    if (last == null) return null;
    final items = _queueItems;
    if (items != null) {
      var n = (_skippedIndex != null && _skippedIndex! > last.itemIndex
              ? _skippedIndex!
              : last.itemIndex) +
          1;
      if (n >= items.length) return null;
      return (items[n], n);
    }
    final s = last.item.sura + 1;
    if (s > 114) return null;
    return (PlaylistItem(last.item.reciterId, s), last.itemIndex + 1);
  }

  Future<_Seg?> _buildSeg(PlaylistItem item, int itemIndex) async {
    try {
      final reciter = (await AudioRepository.reciters())
          .where((r) => r.id == item.reciterId)
          .firstOrNull;
      if (reciter == null) return null;
      final data = await QuranRepository.load();
      final s = data.sura(item.sura);
      final m = await AudioRepository.manifest(reciter.id);
      final art = await _artUri();
      final tag = MediaItem(
        id: '${reciter.id}:${item.sura}:$itemIndex',
        title: trf('سورة {0}', [s.name]),
        album: queueTitle ?? tr('الصلاح'),
        artist: reciter.name,
        artUri: art,
        duration: null,
      );
      if (m.perSurah) {
        // ملف واحد للسورة: بيتشغّل زي ما هو، من غير تقسيم آيات.
        if (!await AudioRepository.isReady(m, item.sura, 0)) return null;
        final f = await AudioRepository.fileFor(reciter.id, item.sura, 0);
        final len = await f.length();
        return _Seg(
          stream: SuraStream(
            paths: [f.path],
            spans: [Mp3Span(0, len, 0, 0, false)],
            ayas: const [0],
            tag: tag,
          ),
          item: item,
          itemIndex: itemIndex,
          reciterName: reciter.name,
          suraName: s.name,
          ayaCount: s.ayaCount,
          whole: true,
        );
      }
      final paths = <String>[];
      final ayas = <int>[];
      for (var a = 1; a <= s.ayaCount; a++) {
        if (!await AudioRepository.isReady(m, item.sura, a)) continue;
        paths.add((await AudioRepository.fileFor(reciter.id, item.sura, a)).path);
        ayas.add(a);
      }
      if (paths.isEmpty) return null;
      final cache = File('${File(paths.first).parent.path}/.spans_${item.sura}.json');
      final spans = await cachedSpans(paths, cache);
      final okPaths = <String>[];
      final okSpans = <Mp3Span>[];
      final okAyas = <int>[];
      for (var i = 0; i < paths.length; i++) {
        final sp = spans[i];
        if (sp == null) continue;
        // كل الملفات لازم تبقى بنفس التردد عشان الصوت يتلزق صح.
        if (okSpans.isNotEmpty &&
            (sp.sampleRate != okSpans.first.sampleRate || sp.mono != okSpans.first.mono)) {
          continue;
        }
        okPaths.add(paths[i]);
        okSpans.add(sp);
        okAyas.add(ayas[i]);
      }
      if (okPaths.isEmpty) return null;
      final stream = SuraStream(
        paths: okPaths,
        spans: okSpans,
        ayas: okAyas,
        tag: tag,
      );
      return _Seg(
        stream: stream,
        item: item,
        itemIndex: itemIndex,
        reciterName: reciter.name,
        suraName: s.name,
        ayaCount: s.ayaCount,
      );
    } catch (e) {
      debugPrint('Could not prepare sura ${item.sura}: $e');
      return null;
    }
  }

  static Uri? _art;

  /// صورة التلاوة على شاشة القفل والإشعار (أيقونة التطبيق).
  static Future<Uri?> _artUri() async {
    if (_art != null) return _art;
    try {
      final dir = await getApplicationSupportDirectory();
      final f = File('${dir.path}/recitation_art.png');
      if (!await f.exists()) {
        final data = await rootBundle.load('assets/images/recitation_art.png');
        await f.writeAsBytes(data.buffer.asUint8List(), flush: true);
      }
      return _art = Uri.file(f.path);
    } catch (_) {
      return null;
    }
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
    final art = await _artUri();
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
            artUri: art,
          ),
        ),
      );
    }
    ++_buildToken;
    _reset();
    isHifz = true;
    ayaCount = null;
    reciterId = reciter.id;
    reciterName = reciter.name;
    this.sura = sura;
    this.suraName = suraName;
    _hifzAyas = order;
    currentAya = order.first;
    repeatAya = false;
    await _player.setAudioSources(sources, initialIndex: 0);
    await _player.setLoopMode(rangeRepeat == 0 ? LoopMode.all : LoopMode.off);
    notifyListeners();
    unawaited(_player.play());
    return sources.length;
  }

  // ---------------- متابعة الآية ----------------

  void _onIndex(int? i) {
    if (i == null) return;
    if (isHifz) {
      if (i < _hifzAyas.length) {
        currentAya = _hifzAyas[i];
        notifyListeners();
      }
      return;
    }
    if (i >= _segs.length || i == _segIndex) return;
    final suraEnded = i != _segIndex;
    _segIndex = i;
    if (suraEnded && sleepMode == SleepMode.suraEnd) {
      // السورة اللي قبلها خلصت: نقف على أول السورة الجاية.
      unawaited(_player.pause());
      _clearSleep();
    }
    _ayaIndex = 0;
    _repeatTarget = repeatAya ? 0 : null;
    _applySeg(_segs[i], 0);
    _saveResume();
    notifyListeners();
    // نجهّز السورة اللي بعدها.
    _scheduleAppend(_buildToken);
  }

  void _onPosition(Duration pos) {
    if (isHifz) return;
    final seg = _seg;
    if (seg == null) return;
    final ms = pos.inMilliseconds;
    final idx = seg.stream.indexAt(ms);
    // تكرار الآية: لما الصوت يعدّي آخرها نرجع لأولها.
    final target = _repeatTarget;
    if (repeatAya && target != null && !seg.whole) {
      final endMs = target + 1 < seg.stream.startsMs.length
          ? seg.stream.startsMs[target + 1]
          : seg.stream.totalMs - 120;
      if (idx != target || ms >= endMs) {
        unawaited(_player.seek(Duration(milliseconds: seg.stream.startsMs[target])));
        return;
      }
    }
    if (idx != _ayaIndex) {
      _ayaIndex = idx;
      currentAya = seg.stream.ayas[idx];
      _saveResume();
      notifyListeners();
    }
  }

  void _applySeg(_Seg seg, int ayaIndex) {
    reciterId = seg.item.reciterId;
    reciterName = seg.reciterName;
    sura = seg.item.sura;
    suraName = seg.suraName;
    ayaCount = seg.ayaCount;
    currentAya = seg.whole ? null : seg.stream.ayas[ayaIndex];
    if (seg.whole && repeatAya) {
      repeatAya = false;
      _repeatTarget = null;
    }
  }

  /// السورة الشغالة متقسّمة آيات؟ (لأ لشيوخ ملفاتهم سور كاملة.)
  bool get perAyah => isHifz || !(_seg?.whole ?? false);

  // ---------------- التنقّل ----------------

  /// الآية اللي بعدها (ولو دي آخر آية: السورة اللي بعدها).
  Future<void> next() async {
    if (isHifz) return _player.seekToNext();
    final seg = _seg;
    if (seg == null) return;
    final i = seg.stream.indexAt(_player.position.inMilliseconds);
    if (i + 1 < seg.stream.ayas.length) {
      _setRepeatTarget(i + 1);
      await _player.seek(Duration(milliseconds: seg.stream.startsMs[i + 1]));
    } else if (_segIndex + 1 < _segs.length) {
      await _player.seekToNext();
    }
  }

  /// الآية اللي قبلها (لو الآية بقالها أكتر من ثانيتين: أولها).
  Future<void> previous() async {
    if (isHifz) return _player.seekToPrevious();
    final seg = _seg;
    if (seg == null) return;
    final ms = _player.position.inMilliseconds;
    final i = seg.stream.indexAt(ms);
    final into = ms - seg.stream.startsMs[i];
    if (into > 2000 || i == 0 && _segIndex == 0) {
      await _player.seek(Duration(milliseconds: seg.stream.startsMs[i]));
    } else if (i > 0) {
      _setRepeatTarget(i - 1);
      await _player.seek(Duration(milliseconds: seg.stream.startsMs[i - 1]));
    } else {
      final prev = _segs[_segIndex - 1];
      await _player.seek(
        Duration(milliseconds: prev.stream.startsMs.last),
        index: _segIndex - 1,
      );
    }
  }

  void _setRepeatTarget(int i) {
    if (repeatAya) _repeatTarget = i;
  }

  /// فيه سورة قبل/بعد الحالية يقدر يروح لها؟
  bool get canPreviousSura {
    if (isHifz || sura == null) return false;
    if (_queueItems != null) return _segIndex > 0;
    return sura! > 1;
  }

  bool get canNextSura {
    if (isHifz || sura == null) return false;
    final items = _queueItems;
    if (items != null) {
      return _segIndex + 1 < _segs.length ||
          (_seg?.itemIndex ?? items.length) + 1 < items.length;
    }
    return sura! < 114;
  }

  /// يروح للسورة اللي بعدها (+1) أو اللي قبلها (-1). بيرجع رقم السورة اللي
  /// مش متحمّلة لو ماقدرش، أو null لو نجح.
  Future<int?> skipSura(int step) async {
    if (isHifz || _seg == null) return null;
    if (step > 0) {
      if (_segIndex + 1 >= _segs.length) await _appending;
      if (_segIndex + 1 < _segs.length) {
        await _player.seek(Duration.zero, index: _segIndex + 1);
        if (!_player.playing) unawaited(_player.play());
        return null;
      }
      if (_queueItems != null) return null;
    } else if (_segIndex > 0) {
      await _player.seek(Duration.zero, index: _segIndex - 1);
      if (!_player.playing) unawaited(_player.play());
      return null;
    } else if (_queueItems != null) {
      return null;
    }
    // سورة لوحدها: نشغّل اللي جنبها بنفس الشيخ لو متحمّلة.
    final current = sura!;
    final target = current + step;
    if (target < 1 || target > 114) return null;
    final id = reciterId!;
    final reciter = (await AudioRepository.reciters())
        .where((r) => r.id == id)
        .firstOrNull;
    if (reciter == null) return target;
    final data = await QuranRepository.load();
    final s = data.sura(target);
    final n = await playSura(
      reciter: reciter,
      sura: target,
      suraName: s.name,
      ayaCount: s.ayaCount,
    );
    return n == 0 ? target : null;
  }

  // ---------------- كمّل الاستماع ----------------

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
    final seg = _seg;
    final items = _queueItems;
    final title = queueTitle;
    final aya = currentAya ?? (seg?.whole == true ? 1 : null);
    if (seg == null || items == null || title == null || aya == null) return;
    unawaited(
      SettingsService.instance.setListenResumeJson(
        ListenResume(
          title: title,
          items: items,
          index: seg.itemIndex,
          aya: aya,
        ).encode(),
      ),
    );
  }

  void _reset() {
    queueTitle = null;
    _queueItems = null;
    _segs.clear();
    _segIndex = 0;
    _ayaIndex = 0;
    _repeatTarget = null;
    _skippedIndex = null;
    _hifzAyas = const [];
  }

  // ---------------- التكرار والمؤقّت ----------------

  Future<void> _applyLoop() {
    if (isHifz) return Future.value();
    // تكرار الآية بيتعمل بالمكان (فوق)، وتكرار السورة = تكرار العنصر الحالي.
    return _player.setLoopMode(
      repeatAll
          ? (_queueItems != null ? LoopMode.all : LoopMode.one)
          : LoopMode.off,
    );
  }

  Future<void> setRepeatAll(bool v) async {
    repeatAll = v;
    if (v) {
      repeatAya = false;
      _repeatTarget = null;
    }
    await _applyLoop();
    notifyListeners();
  }

  Future<void> toggleRepeat() async {
    // ملف السورة الكاملة مفيهوش مواعيد آيات نكرر بيها.
    if (!perAyah && !repeatAya) return;
    repeatAya = !repeatAya;
    if (isHifz) {
      await _player.setLoopMode(repeatAya ? LoopMode.one : LoopMode.off);
    } else {
      _repeatTarget = repeatAya ? _ayaIndex : null;
      if (repeatAya) repeatAll = false;
      await _applyLoop();
    }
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

  /// للتجربة على المحاكي بس: بيشغّل صوت متصل جاهز.
  @visibleForTesting
  Future<void> debugPlayStream(SuraStream stream, {bool loop = false}) async {
    ++_buildToken;
    _reset();
    await _player.setAudioSources([stream]);
    await _player.setLoopMode(loop ? LoopMode.one : LoopMode.off);
    unawaited(_player.play());
  }

  /// حالة المشغّل (للتجربة على المحاكي).
  @visibleForTesting
  ProcessingState get debugProcessingState => _player.processingState;

  Future<void> stop() async {
    ++_buildToken;
    await _player.stop();
    _reset();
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
