import 'package:material_ui/material_ui.dart';

import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../quran/data/quran_repository.dart';
import '../data/audio_repository.dart';
import '../data/download_manager.dart';
import '../domain/audio_models.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/i18n/tr.dart';

/// اختيار القارئ وإدارة التلاوات المتحمّلة.
class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  SettingsService get _s => SettingsService.instance;
  final _dm = DownloadManager.instance;
  late Future<List<Reciter>> _reciters = AudioRepository.reciters();
  final Map<String, Future<int>> _used = {};

  @override
  void initState() {
    super.initState();
    _dm.addListener(_refresh);
  }

  @override
  void dispose() {
    _dm.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    // لما تحميل يخلص نحدّث المساحة المستخدمة.
    for (final j in _dm.jobs) {
      if (!j.isActive) _used.remove(j.reciterId);
    }
    setState(() {});
  }

  Future<int> _usedFor(String id) =>
      _used[id] ??= AudioRepository.usedBytes(id);

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _downloadAll(Reciter r) async {
    final m = await AudioRepository.manifest(r.id);
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(trf('تحميل المصحف كامل — {0}', [r.name])),
        content: Text(
          trf('الحجم حوالي {0}.\nبيتحمّل مرة واحدة بس، وبعدها تسمع من غير إنترنت.\nخلّي التطبيق مفتوح لحد ما يخلص، ولو اتقطع بيكمّل من مكان ما وقف.', [formatMegabytes(m.totalBytes)]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('تحميل'))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final q = await QuranRepository.load();
      await _dm.downloadAll(r.id, [for (final s in q.suras) s.ayaCount]);
    } on DownloadException catch (e) {
      _toast(e.message);
    }
  }

  Future<void> _delete(Reciter r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('حذف التلاوات')),
        content: Text(trf('هتتمسح كل تلاوات {0} من الموبايل، وتقدر تحمّلها تاني بعدين.', [r.name])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('حذف'))),
        ],
      ),
    );
    if (ok != true) return;
    await AudioRepository.deleteReciter(r.id);
    _used.remove(r.id);
    if (mounted) setState(() {});
  }

  Future<void> _verify(Reciter r) async {
    final m = await AudioRepository.manifest(r.id);
    if (!mounted) return;
    final progress = ValueNotifier<String>(tr('جاري الفحص...'));
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        content: ValueListenableBuilder<String>(
          valueListenable: progress,
          builder: (_, v, _) => Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 16),
              Expanded(child: Text(v)),
            ],
          ),
        ),
      ),
    );
    final bad = await AudioRepository.verifyAll(
      m,
      onProgress: (d, t) => progress.value = trf('فحص {0} من {1}', [d, t]),
    );
    if (!mounted) return;
    Navigator.pop(context);
    _used.remove(r.id);
    setState(() {});
    _toast(bad == 0
        ? tr('كل الملفات سليمة ✅')
        : trf('اتمسح {0} ملف تالف. حمّلهم تاني من زرار التحميل.', [bad]));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('التلاوات والتحميل'))),
      body: FutureBuilder<List<Reciter>>(
        future: _reciters,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() => _reciters = AudioRepository.reciters()),
                child: Text(tr('حصل خطأ — حاول تاني')),
              ),
            );
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          return ListView(
            padding: readableInsets(context, const EdgeInsets.only(bottom: 24)),
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.wifi),
                title: Text(tr('التحميل على الواي فاي بس')),
                subtitle: Text(tr('عشان باقة الموبايل متخلصش')),
                value: _s.wifiOnly,
                onChanged: (v) async {
                  await _s.setWifiOnly(v);
                  setState(() {});
                },
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Text(
                  tr('اختار القارئ'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.secondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              RadioGroup<String>(
                groupValue: _s.reciterId,
                onChanged: (v) async {
                  if (v == null) return;
                  await _s.setReciterId(v);
                  setState(() {});
                },
                child: Column(
                  children: [for (final r in snap.data!) _reciterCard(r)],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  tr('التلاوات من EveryAyah.com (ملف لكل آية) ومن mp3quran.net (ملف لكل سورة). كل ملف بيتأكد من بصمته (SHA-256) قبل ما يتحفظ، فلو حصل أي تلف في التحميل بيتمسح ويتحمّل تاني.'),
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _reciterCard(Reciter r) {
    final theme = Theme.of(context);
    final job = _dm.activeFor(r.id);
    final selected = _s.reciterId == r.id;

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? AppColors.gold : theme.colorScheme.outlineVariant,
          width: selected ? 2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RadioListTile<String>(
              value: r.id,
              title: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: FutureBuilder<int>(
                future: _usedFor(r.id),
                builder: (_, s) => Text(
                  '${r.style} • ${r.perSurah ? tr('ملف لكل سورة') : '${r.kbps} kbps'}'
                  '${s.hasData && s.data! > 0 ? trf(' • متحمّل: {0}', [formatMegabytes(s.data!)]) : ''}',
                ),
              ),
            ),
            if (job != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: LinearProgressIndicator(
                  value: job.progress,
                  color: AppColors.gold,
                  minHeight: 6,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 0, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        trf('{0}: {1}% ({2} من {3})', [job.label, (job.progress * 100).toStringAsFixed(0), formatMegabytes(job.doneBytes), formatMegabytes(job.totalBytes)]),
                      ),
                    ),
                    TextButton(onPressed: () => _dm.cancel(job), child: Text(tr('إيقاف'))),
                  ],
                ),
              ),
            ] else ...[
              for (final j in _dm.jobs.where((j) => j.reciterId == r.id && j.status == DownloadStatus.failed))
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(j.error ?? '', style: TextStyle(color: theme.colorScheme.error)),
                ),
              Wrap(
                spacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () => _downloadAll(r),
                    icon: const Icon(Icons.download),
                    label: Text(tr('تحميل المصحف كامل')),
                  ),
                  IconButton(
                    tooltip: tr('فحص الملفات'),
                    onPressed: () => _verify(r),
                    icon: const Icon(Icons.verified_outlined),
                  ),
                  IconButton(
                    tooltip: tr('حذف'),
                    onPressed: () => _delete(r),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
