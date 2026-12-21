import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/settings/settings_service.dart';
import '../domain/audio_models.dart';
import '../../quran/data/quran_repository.dart';
import 'audio_repository.dart';
import 'download_keep_alive.dart';
import '../../../core/i18n/tr.dart';

enum DownloadStatus { running, done, failed, cancelled }

/// عملية تحميل واحدة (سورة أو المصحف كامل لقارئ).
class DownloadJob {
  DownloadJob({
    required this.reciterId,
    required this.label,
    required this.items,
    required this.totalBytes,
    this.sura,
  });

  final String reciterId;
  final String label;

  /// null = المصحف كامل.
  final int? sura;
  final List<(int sura, int aya)> items;
  final int totalBytes;

  int doneFiles = 0;
  int _finishedBytes = 0;

  /// اللي اتحمّل من الملفات اللي لسه بتتحمّل (ملف السورة الكاملة ممكن
  /// يبقى عشرات الميجا، فالنسبة بتتحرك وهو بيتحمّل مش بعد ما يخلص بس).
  final Map<int, int> _partial = {};

  int get doneBytes =>
      _finishedBytes + _partial.values.fold<int>(0, (a, b) => a + b);

  void _progressOf(int s, int a, int bytes) => _partial[s * 1000 + a] = bytes;

  void _finished(int s, int a, int size) {
    _partial.remove(s * 1000 + a);
    _finishedBytes += size;
  }

  DownloadStatus status = DownloadStatus.running;
  String? error;
  final CancelToken cancelToken = CancelToken();

  double get progress => totalBytes == 0 ? 0 : doneBytes / totalBytes;
  bool get isActive => status == DownloadStatus.running;
}

/// مدير التحميل: "حمّل مرة واحدة واسمع على طول".
///
/// - كل آية ملف لوحدها، والملفات الموجودة والسليمة بتتخطّى (يعني التحميل
///   بيكمّل من مكان ما وقف لو النت قطع أو التطبيق اتقفل).
/// - كل ملف بيتحمّل كـ .part، ويتأكد من بصمته SHA-256، وبعدها بس يتحفظ.
/// - التحميل على الواي فاي بس لو الإعداد مفعّل.
class DownloadManager extends ChangeNotifier {
  DownloadManager._();
  static final DownloadManager instance = DownloadManager._();

  static const int _parallel = 3;

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 60),
      headers: {'User-Agent': 'AlSalah-App'},
    ),
  );

  final List<DownloadJob> _jobs = [];
  DateTime _lastPartial = DateTime.now();
  List<DownloadJob> get jobs => List.unmodifiable(_jobs);

  DownloadJob? activeFor(String reciterId, {int? sura}) {
    for (final j in _jobs) {
      if (j.isActive && j.reciterId == reciterId && (sura == null || j.sura == sura || j.sura == null)) {
        return j;
      }
    }
    return null;
  }

  Future<bool> _networkAllowed() async {
    final results = await Connectivity().checkConnectivity();
    if (results.contains(ConnectivityResult.none) || results.isEmpty) {
      throw DownloadException(tr('مفيش اتصال بالإنترنت'));
    }
    if (SettingsService.instance.wifiOnly &&
        !results.contains(ConnectivityResult.wifi) &&
        !results.contains(ConnectivityResult.ethernet)) {
      throw DownloadException(
        tr('التحميل على الواي فاي بس. اتصل بواي فاي أو غيّر الإعداد من شاشة التحميلات.'),
      );
    }
    return true;
  }

  /// تحميل سورة.
  Future<DownloadJob> downloadSura(
    String reciterId,
    int sura,
    int ayaCount,
    String suraName,
  ) async {
    final m = await AudioRepository.manifest(reciterId);
    final items = [for (final a in m.units(ayaCount)) (sura, a)];
    return _start(
      DownloadJob(
        reciterId: reciterId,
        label: trf('سورة {0}', [suraName]),
        items: items,
        sura: sura,
        totalBytes: m.suraBytes(sura, ayaCount),
      ),
      m,
    );
  }

  /// تحميل المصحف كامل.
  Future<DownloadJob> downloadAll(String reciterId, List<int> ayaCounts) async {
    final m = await AudioRepository.manifest(reciterId);
    final items = [
      for (var s = 1; s <= ayaCounts.length; s++)
        for (final a in m.units(ayaCounts[s - 1])) (s, a),
    ];
    return _start(
      DownloadJob(
        reciterId: reciterId,
        label: tr('المصحف كامل'),
        items: items,
        totalBytes: m.totalBytes,
      ),
      m,
    );
  }

  void cancel(DownloadJob job) {
    if (!job.isActive) return;
    job.status = DownloadStatus.cancelled;
    job.cancelToken.cancel();
    unawaited(_forget(job));
    _updateKeepAlive();
    notifyListeners();
  }

  // ---------- يكمّل بعد ما التطبيق يتقفل ----------

  /// التحميلات اللي ما خلصتش بتتحفظ، وتكمّل لوحدها أول ما التطبيق يتفتح.
  Future<void> _remember(DownloadJob job) async {
    final s = SettingsService.instance;
    final key = encodePendingJob(job.reciterId, job.sura);
    final list = s.pendingDownloads;
    if (!list.contains(key)) await s.setPendingDownloads([...list, key]);
  }

  Future<void> _forget(DownloadJob job) async {
    final s = SettingsService.instance;
    final key = encodePendingJob(job.reciterId, job.sura);
    await s.setPendingDownloads([
      for (final k in s.pendingDownloads)
        if (k != key) k,
    ]);
  }

  /// يكمّل التحميلات اللي اتقطعت. بيتنادي مع فتح التطبيق، وبيسكت لو مفيش نت.
  Future<void> resumePending() async {
    final pending = SettingsService.instance.pendingDownloads;
    if (pending.isEmpty) return;
    try {
      await _networkAllowed();
    } catch (_) {
      return; // نجرب تاني المرة الجاية.
    }
    final reciters = {for (final r in await AudioRepository.reciters()) r.id};
    final data = await QuranRepository.load();
    for (final key in pending) {
      final job = decodePendingJob(key);
      if (job == null || !reciters.contains(job.$1)) {
        await SettingsService.instance.setPendingDownloads([
          for (final k in SettingsService.instance.pendingDownloads)
            if (k != key) k,
        ]);
        continue;
      }
      try {
        final (reciterId, sura) = job;
        if (sura == null) {
          await downloadAll(reciterId, [for (final s in data.suras) s.ayaCount]);
        } else {
          final s = data.sura(sura);
          await downloadSura(reciterId, sura, s.ayaCount, s.name);
        }
      } catch (e) {
        debugPrint('Resuming download $key failed: $e');
      }
    }
  }

  void _updateKeepAlive({bool force = false}) {
    final active = [for (final j in _jobs) if (j.isActive) j];
    if (active.isEmpty) {
      unawaited(DownloadKeepAlive.hide());
      return;
    }
    final done = active.fold<int>(0, (a, j) => a + j.doneBytes);
    final total = active.fold<int>(0, (a, j) => a + j.totalBytes);
    final pct = total == 0 ? 0 : (done * 100 ~/ total);
    final what = active.length == 1 ? active.first.label : trf('{0} تحميلات', [active.length]);
    unawaited(DownloadKeepAlive.show('$what — $pct%', force: force));
  }

  Future<DownloadJob> _start(DownloadJob job, ReciterManifest m) async {
    final existing = activeFor(job.reciterId, sura: job.sura);
    if (existing != null) return existing;

    await _networkAllowed();
    _jobs.removeWhere((j) => !j.isActive && j.reciterId == job.reciterId && j.sura == job.sura);
    _jobs.add(job);
    await _remember(job);
    _updateKeepAlive(force: true);
    notifyListeners();
    unawaited(_run(job, m));
    return job;
  }

  Future<void> _run(DownloadJob job, ReciterManifest m) async {
    final queue = [...job.items];
    var lastNotify = DateTime.now();

    Future<void> worker() async {
      while (queue.isNotEmpty && job.isActive) {
        final (s, a) = queue.removeAt(0);
        final info = m.file(s, a);
        if (info == null) continue;
        if (!await AudioRepository.isReady(m, s, a)) {
          await _downloadOne(job, m, s, a, info);
        }
        job.doneFiles++;
        job._finished(s, a, info.size);
        if (DateTime.now().difference(lastNotify).inMilliseconds > 250) {
          lastNotify = DateTime.now();
          _updateKeepAlive();
          notifyListeners();
        }
      }
    }

    try {
      await Future.wait([for (var i = 0; i < _parallel; i++) worker()]);
      if (job.isActive) job.status = DownloadStatus.done;
    } catch (e) {
      if (job.status != DownloadStatus.cancelled) {
        job.status = DownloadStatus.failed;
        job.error = e is DownloadException
            ? e.message
            : tr('التحميل وقف. اضغط تحميل تاني وهيكمّل من مكان ما وقف.');
        job.cancelToken.cancel();
      }
    }
    // اللي خلص أو اتلغى ما يتكمّلش تاني؛ اللي وقع (زي النت قطع) يكمّل بعدين.
    if (job.status != DownloadStatus.failed) await _forget(job);
    _updateKeepAlive(force: true);
    notifyListeners();
  }

  Future<void> _downloadOne(
    DownloadJob job,
    ReciterManifest m,
    int s,
    int a,
    AyaFile info,
  ) async {
    final target = await AudioRepository.fileFor(m.id, s, a);
    await target.parent.create(recursive: true);
    final part = File('${target.path}.part');

    for (var attempt = 1; attempt <= 3; attempt++) {
      try {
        await _dio.download(
          m.url(s, a),
          part.path,
          cancelToken: job.cancelToken,
          onReceiveProgress: (got, _) {
            job._progressOf(s, a, got);
            final now = DateTime.now();
            if (now.difference(_lastPartial).inMilliseconds > 500) {
              _lastPartial = now;
              _updateKeepAlive();
              notifyListeners();
            }
          },
        );
        final hash = await AudioRepository.sha256Of(part);
        if (hash == info.sha256) {
          await part.rename(target.path);
          return;
        }
        // البصمة مش مطابقة: الملف اتلف في الطريق، نحاول تاني.
        await part.delete();
        job._progressOf(s, a, 0);
      } on DioException catch (e) {
        if (CancelToken.isCancel(e)) rethrow;
        if (attempt == 3) rethrow;
      }
      await Future<void>.delayed(Duration(seconds: attempt * 2));
    }
    throw DownloadException(
      m.perSurah
          ? trf('ملف السورة {0} مش مطابق للبصمة المسجّلة، فاتحذف للأمان.', [s])
          : trf('ملف الآية {0} من السورة {1} مش مطابق للبصمة المسجّلة، فاتحذف للأمان.', [a, s]),
    );
  }
}

/// "husary|2" لسورة، و"husary|0" للمصحف كامل.
String encodePendingJob(String reciterId, int? sura) => '$reciterId|${sura ?? 0}';

(String, int?)? decodePendingJob(String key) {
  final i = key.lastIndexOf('|');
  if (i <= 0) return null;
  final sura = int.tryParse(key.substring(i + 1));
  if (sura == null || sura < 0 || sura > 114) return null;
  return (key.substring(0, i), sura == 0 ? null : sura);
}

class DownloadException implements Exception {
  const DownloadException(this.message);
  final String message;
  @override
  String toString() => message;
}
