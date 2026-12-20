import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../quran/domain/quran_models.dart';
import '../data/audio_repository.dart';
import '../data/download_manager.dart';
import '../data/quran_player.dart';
import '../domain/audio_models.dart';
import 'downloads_screen.dart';
import '../../../core/i18n/tr.dart';

/// "استمع": لو السورة متحمّلة تشتغل على طول، ولو لأ نعرض التحميل.
/// القارئ: [reciter] لو اتبعت، وإلا القارئ المختار في الإعدادات.
Future<void> listenToSura(
  BuildContext context, {
  required Sura sura,
  int fromAya = 1,
  Reciter? reciter,
}) async {
  final r = reciter ??
      await AudioRepository.reciter(SettingsService.instance.reciterId);
  if (!context.mounted) return;
  await _listen(context, sura: sura, fromAya: fromAya, reciter: r);
}

Future<void> _listen(
  BuildContext context, {
  required Sura sura,
  required int fromAya,
  required Reciter reciter,
}) async {
  final m = await AudioRepository.manifest(reciter.id);
  final ready = await AudioRepository.readyCount(m, sura.index, sura.ayaCount);
  if (!context.mounted) return;

  if (ready == sura.ayaCount) {
    await QuranPlayer.instance.playSura(
      reciter: reciter,
      sura: sura.index,
      suraName: sura.name,
      ayaCount: sura.ayaCount,
      fromAya: fromAya,
    );
    return;
  }

  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              trf('سورة {0} بصوت {1}', [sura.name, reciter.name]),
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              ready == 0
                  ? trf('السورة مش متحمّلة لسه. بتتحمّل مرة واحدة ({0}) وبعدها تسمعها من غير إنترنت.', [formatMegabytes(m.suraBytes(sura.index, sura.ayaCount))])
                  : trf('متحمّل {0} من {1} آية. كمّل التحميل عشان تسمع السورة كاملة.', [ready, sura.ayaCount]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => Navigator.pop(ctx, 'download'),
              icon: const Icon(Icons.download),
              label: Text(ready == 0 ? tr('تحميل السورة') : tr('كمّل التحميل')),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => Navigator.pop(ctx, 'reciter'),
              icon: const Icon(Icons.person_outline),
              label: Text(tr('تغيير القارئ / التحميلات')),
            ),
          ],
        ),
      ),
    ),
  );
  if (!context.mounted || choice == null) return;

  if (choice == 'reciter') {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const DownloadsScreen()),
    );
    return;
  }

  final DownloadJob job;
  try {
    job = await DownloadManager.instance.downloadSura(
      reciter.id,
      sura.index,
      sura.ayaCount,
      sura.name,
    );
  } on DownloadException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
    return;
  }
  if (!context.mounted) return;

  final done = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _DownloadDialog(job: job),
  );
  if (done == true && context.mounted) {
    await QuranPlayer.instance.playSura(
      reciter: reciter,
      sura: sura.index,
      suraName: sura.name,
      ayaCount: sura.ayaCount,
      fromAya: fromAya,
    );
  }
}

class _DownloadDialog extends StatefulWidget {
  const _DownloadDialog({required this.job});
  final DownloadJob job;

  @override
  State<_DownloadDialog> createState() => _DownloadDialogState();
}

class _DownloadDialogState extends State<_DownloadDialog> {
  final _dm = DownloadManager.instance;

  @override
  void initState() {
    super.initState();
    _dm.addListener(_onChange);
  }

  @override
  void dispose() {
    _dm.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    if (!mounted) return;
    final job = widget.job;
    if (job.status == DownloadStatus.done) {
      Navigator.pop(context, true);
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    final failed = job.status == DownloadStatus.failed;
    return AlertDialog(
      title: Text(trf('تحميل {0}', [job.label])),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LinearProgressIndicator(value: job.progress, color: AppColors.gold, minHeight: 6),
          const SizedBox(height: 12),
          Text(
            failed
                ? (job.error ?? tr('حصل خطأ'))
                : trf('{0}% — {1} من {2}', [(job.progress * 100).toStringAsFixed(0), formatMegabytes(job.doneBytes), formatMegabytes(job.totalBytes)]),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            if (!failed) _dm.cancel(job);
            Navigator.pop(context, false);
          },
          child: Text(failed ? tr('إغلاق') : tr('إلغاء')),
        ),
      ],
    );
  }
}
