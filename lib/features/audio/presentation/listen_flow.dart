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
              'سورة ${sura.name} بصوت ${reciter.name}',
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              ready == 0
                  ? 'السورة مش متحمّلة لسه. بتتحمّل مرة واحدة '
                      '(${formatMegabytes(m.suraBytes(sura.index, sura.ayaCount))}) '
                      'وبعدها تسمعها من غير إنترنت.'
                  : 'متحمّل $ready من ${sura.ayaCount} آية. كمّل التحميل عشان تسمع السورة كاملة.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => Navigator.pop(ctx, 'download'),
              icon: const Icon(Icons.download),
              label: Text(ready == 0 ? 'تحميل السورة' : 'كمّل التحميل'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => Navigator.pop(ctx, 'reciter'),
              icon: const Icon(Icons.person_outline),
              label: const Text('تغيير القارئ / التحميلات'),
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
      title: Text('تحميل ${job.label}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LinearProgressIndicator(value: job.progress, color: AppColors.gold, minHeight: 6),
          const SizedBox(height: 12),
          Text(
            failed
                ? (job.error ?? 'حصل خطأ')
                : '${(job.progress * 100).toStringAsFixed(0)}% — '
                    '${formatMegabytes(job.doneBytes)} من ${formatMegabytes(job.totalBytes)}',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            if (!failed) _dm.cancel(job);
            Navigator.pop(context, false);
          },
          child: Text(failed ? 'إغلاق' : 'إلغاء'),
        ),
      ],
    );
  }
}
