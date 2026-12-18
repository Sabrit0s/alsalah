import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/settings/settings_service.dart';
import '../domain/audio_models.dart';
import 'audio_repository.dart';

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
  int doneBytes = 0;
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
      throw const DownloadException('مفيش اتصال بالإنترنت');
    }
    if (SettingsService.instance.wifiOnly &&
        !results.contains(ConnectivityResult.wifi) &&
        !results.contains(ConnectivityResult.ethernet)) {
      throw const DownloadException(
        'التحميل على الواي فاي بس. اتصل بواي فاي أو غيّر الإعداد من شاشة التحميلات.',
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
    final items = [for (var a = 1; a <= ayaCount; a++) (sura, a)];
    return _start(
      DownloadJob(
        reciterId: reciterId,
        label: 'سورة $suraName',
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
        for (var a = 1; a <= ayaCounts[s - 1]; a++) (s, a),
    ];
    return _start(
      DownloadJob(
        reciterId: reciterId,
        label: 'المصحف كامل',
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
    notifyListeners();
  }

  Future<DownloadJob> _start(DownloadJob job, ReciterManifest m) async {
    final existing = activeFor(job.reciterId, sura: job.sura);
    if (existing != null) return existing;

    await _networkAllowed();
    _jobs.removeWhere((j) => !j.isActive && j.reciterId == job.reciterId && j.sura == job.sura);
    _jobs.add(job);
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
        job.doneBytes += info.size;
        if (DateTime.now().difference(lastNotify).inMilliseconds > 250) {
          lastNotify = DateTime.now();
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
            : 'التحميل وقف. اضغط تحميل تاني وهيكمّل من مكان ما وقف.';
        job.cancelToken.cancel();
      }
    }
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
        await _dio.download(m.url(s, a), part.path, cancelToken: job.cancelToken);
        final hash = await AudioRepository.sha256Of(part);
        if (hash == info.sha256) {
          await part.rename(target.path);
          return;
        }
        // البصمة مش مطابقة: الملف اتلف في الطريق، نحاول تاني.
        await part.delete();
      } on DioException catch (e) {
        if (CancelToken.isCancel(e)) rethrow;
        if (attempt == 3) rethrow;
      }
      await Future<void>.delayed(Duration(seconds: attempt * 2));
    }
    throw DownloadException(
      'ملف الآية $a من السورة $s مش مطابق للبصمة المسجّلة، فاتحذف للأمان.',
    );
  }
}

class DownloadException implements Exception {
  const DownloadException(this.message);
  final String message;
  @override
  String toString() => message;
}
