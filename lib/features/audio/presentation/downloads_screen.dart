import 'package:material_ui/material_ui.dart';

import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../quran/data/quran_repository.dart';
import '../data/audio_repository.dart';
import '../data/download_manager.dart';
import '../domain/audio_models.dart';
import '../../../core/layout/responsive.dart';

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
        title: Text('تحميل المصحف كامل — ${r.name}'),
        content: Text(
          'الحجم حوالي ${formatMegabytes(m.totalBytes)}.\n'
          'بيتحمّل مرة واحدة بس، وبعدها تسمع من غير إنترنت.\n'
          'خلّي التطبيق مفتوح لحد ما يخلص، ولو اتقطع بيكمّل من مكان ما وقف.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('تحميل')),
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
        title: const Text('حذف التلاوات'),
        content: Text('هتتمسح كل تلاوات ${r.name} من الموبايل، وتقدر تحمّلها تاني بعدين.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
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
    final progress = ValueNotifier<String>('جاري الفحص...');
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
      onProgress: (d, t) => progress.value = 'فحص $d من $t',
    );
    if (!mounted) return;
    Navigator.pop(context);
    _used.remove(r.id);
    setState(() {});
    _toast(bad == 0
        ? 'كل الملفات سليمة ✅'
        : 'اتمسح $bad ملف تالف. حمّلهم تاني من زرار التحميل.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('التلاوات والتحميل')),
      body: FutureBuilder<List<Reciter>>(
        future: _reciters,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() => _reciters = AudioRepository.reciters()),
                child: const Text('حصل خطأ — حاول تاني'),
              ),
            );
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          return ListView(
            padding: readableInsets(context, const EdgeInsets.only(bottom: 24)),
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.wifi),
                title: const Text('التحميل على الواي فاي بس'),
                subtitle: const Text('عشان باقة الموبايل متخلصش'),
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
                  'اختار القارئ',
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
                  'التلاوات من EveryAyah.com، ملف لكل آية. كل ملف بيتأكد من بصمته '
                  '(SHA-256) قبل ما يتحفظ، فلو حصل أي تلف في التحميل بيتمسح ويتحمّل تاني.',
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
                  '${r.style} • ${r.kbps} kbps'
                  '${s.hasData && s.data! > 0 ? ' • متحمّل: ${formatMegabytes(s.data!)}' : ''}',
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
                        '${job.label}: ${(job.progress * 100).toStringAsFixed(0)}% '
                        '(${formatMegabytes(job.doneBytes)} من ${formatMegabytes(job.totalBytes)})',
                      ),
                    ),
                    TextButton(onPressed: () => _dm.cancel(job), child: const Text('إيقاف')),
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
                    label: const Text('تحميل المصحف كامل'),
                  ),
                  IconButton(
                    tooltip: 'فحص الملفات',
                    onPressed: () => _verify(r),
                    icon: const Icon(Icons.verified_outlined),
                  ),
                  IconButton(
                    tooltip: 'حذف',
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
