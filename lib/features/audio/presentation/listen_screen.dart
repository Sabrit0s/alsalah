import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/theme/app_theme.dart';
import '../../quran/data/quran_repository.dart';
import '../../quran/domain/quran_models.dart';
import '../data/audio_repository.dart';
import '../data/download_manager.dart';
import '../domain/audio_models.dart';
import 'downloads_screen.dart';
import 'listen_flow.dart';
import '../domain/playlist.dart';
import 'player_bar.dart';
import 'playlists_screen.dart';

/// الاستماع: تختار الشيخ، وبعدين السورة، وتسمعها أو تنزّلها لوحدها.
class ListenScreen extends StatefulWidget {
  const ListenScreen({super.key});

  @override
  State<ListenScreen> createState() => _ListenScreenState();
}

class _ListenScreenState extends State<ListenScreen> {
  final _reciters = AudioRepository.reciters();
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الاستماع'),
        actions: [
          IconButton(
            tooltip: 'التحميلات والإعدادات',
            icon: const Icon(Icons.download_for_offline_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DownloadsScreen()),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const PlayerBar(),
      body: FutureBuilder<List<Reciter>>(
        future: _reciters,
        builder: (context, snap) {
          final all = snap.data;
          if (all == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final q = normalizeArabic(_query.trim());
          final reciters = q.isEmpty
              ? all
              : [
                  for (final r in all)
                    if (normalizeArabic('${r.name} ${r.style}').contains(q)) r,
                ];
          return ListView(
            padding: readableInsets(context, const EdgeInsets.all(16)),
            children: [
              const ResumeCard(),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.queue_music, color: AppColors.gold),
                  title: const Text(
                    'قوايم التشغيل',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text('تنزيلاتي، وقوايم بتعملها بنفسك'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PlaylistsScreen(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                decoration: InputDecoration(
                  hintText: 'دوّر على شيخ (${all.length} شيخ)',
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 12),
              if (reciters.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'مفيش شيخ بالاسم ده',
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final r in reciters)
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.green,
                      child: Icon(Icons.mic_none, color: AppColors.gold),
                    ),
                    title: Text(
                      r.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(r.style),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ReciterSurasScreen(reciter: r),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                'كل سورة بتتحمّل لوحدها مرة واحدة، وبعدها تسمعها من غير إنترنت. '
                'مش لازم تنزّل المصحف كله.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// سور القرآن كلها بصوت شيخ واحد.
class ReciterSurasScreen extends StatefulWidget {
  const ReciterSurasScreen({super.key, required this.reciter});

  final Reciter reciter;

  @override
  State<ReciterSurasScreen> createState() => _ReciterSurasScreenState();
}

class _ReciterSurasScreenState extends State<ReciterSurasScreen> {
  final _dm = DownloadManager.instance;
  Reciter get _r => widget.reciter;

  QuranData? _data;
  ReciterManifest? _m;
  List<int>? _ready;
  String _query = '';

  /// التحميلات اللي كانت شغالة آخر مرة، عشان نعرف إمتى واحد خلص.
  Set<DownloadJob> _wasActive = {};

  @override
  void initState() {
    super.initState();
    _dm.addListener(_onDownloads);
    _load();
  }

  @override
  void dispose() {
    _dm.removeListener(_onDownloads);
    super.dispose();
  }

  Future<void> _load() async {
    final data = _data ?? await QuranRepository.load();
    final m = _m ?? await AudioRepository.manifest(_r.id);
    final ready = await AudioRepository.readyCountsBySura(m, data.suras.length);
    if (!mounted) return;
    setState(() {
      _data = data;
      _m = m;
      _ready = ready;
    });
  }

  void _onDownloads() {
    if (!mounted) return;
    final active = {
      for (final j in _dm.jobs)
        if (j.isActive && j.reciterId == _r.id) j,
    };
    final finished = _wasActive.difference(active);
    _wasActive = active;
    if (finished.isNotEmpty) {
      _load();
      for (final j in finished) {
        if (j.status == DownloadStatus.failed && j.error != null) {
          _toast(j.error!);
        }
      }
    }
    setState(() {});
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  DownloadJob? _jobFor(int sura) {
    for (final j in _dm.jobs) {
      if (j.isActive && j.reciterId == _r.id && j.sura == sura) return j;
    }
    return null;
  }

  Future<void> _download(Sura s) async {
    try {
      await _dm.downloadSura(_r.id, s.index, s.ayaCount, s.name);
      _onDownloads();
    } on DownloadException catch (e) {
      _toast(e.message);
    }
  }

  Future<void> _delete(Sura s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('حذف سورة ${s.name}'),
        content: Text(
          'هتتمسح تلاوة سورة ${s.name} بصوت ${_r.name} من الموبايل، '
          'وتقدر تنزّلها تاني بعدين.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await AudioRepository.deleteSura(_r.id, s.index);
    await _load();
  }

  Future<void> _play(Sura s) async {
    await listenToSura(context, sura: s, reciter: _r);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final m = _m;
    final ready = _ready;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(_r.name)),
      bottomNavigationBar: const PlayerBar(),
      body: data == null || m == null || ready == null
          ? const Center(child: CircularProgressIndicator())
          : Builder(
              builder: (context) {
                final q = normalizeArabic(_query.trim());
                final suras = [
                  for (final s in data.suras)
                    if (q.isEmpty ||
                        normalizeArabic(s.name).contains(q) ||
                        s.index.toString() == _query.trim())
                      s,
                ];
                final readyCount = [
                  for (var i = 0; i < data.suras.length; i++)
                    if (ready[i] == data.suras[i].ayaCount) i,
                ].length;
                return ListView.builder(
                  padding: readableInsets(
                    context,
                    const EdgeInsets.only(bottom: 24),
                  ),
                  itemCount: suras.length + 1,
                  itemBuilder: (context, i) {
                    if (i == 0) {
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              decoration: const InputDecoration(
                                prefixIcon: Icon(Icons.search),
                                hintText: 'دوّر على سورة',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              onChanged: (v) => setState(() => _query = v),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              readyCount == 0
                                  ? 'اضغط على أي سورة تسمعها، أو على زرار التحميل تنزّلها.'
                                  : 'متحمّل عندك ${toArabicDigits(readyCount)} سورة. '
                                        'اضغط مطوّل على سورة تضيفها لقايمة تشغيل.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.secondary,
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    final s = suras[i - 1];
                    return _SuraRow(
                      sura: s,
                      ready: ready[s.index - 1],
                      bytes: m.suraBytes(s.index, s.ayaCount),
                      job: _jobFor(s.index),
                      onPlay: () => _play(s),
                      onDownload: () => _download(s),
                      onCancel: (j) => _dm.cancel(j),
                      onDelete: () => _delete(s),
                      onAddToPlaylist: () => showAddToPlaylist(
                        context,
                        PlaylistItem(_r.id, s.index),
                        suraName: s.name,
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}

class _SuraRow extends StatelessWidget {
  const _SuraRow({
    required this.sura,
    required this.ready,
    required this.bytes,
    required this.job,
    required this.onPlay,
    required this.onDownload,
    required this.onCancel,
    required this.onDelete,
    required this.onAddToPlaylist,
  });

  final Sura sura;
  final int ready;
  final int bytes;
  final DownloadJob? job;
  final VoidCallback onPlay;
  final VoidCallback onDownload;
  final void Function(DownloadJob) onCancel;
  final VoidCallback onDelete;
  final VoidCallback onAddToPlaylist;

  bool get _complete => ready == sura.ayaCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final job = this.job;
    final status = job != null
        ? 'بيتحمّل ${(job.progress * 100).toStringAsFixed(0)}%'
        : _complete
        ? 'متحمّلة'
        : ready > 0
        ? 'متحمّل ${toArabicDigits(ready)} من ${toArabicDigits(sura.ayaCount)} آية'
        : formatMegabytes(bytes);

    final Widget trailing;
    if (job != null) {
      trailing = IconButton(
        tooltip: 'إيقاف التحميل',
        onPressed: () => onCancel(job),
        icon: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                value: job.progress,
                strokeWidth: 3,
                color: AppColors.gold,
              ),
            ),
            const Icon(Icons.close, size: 14),
          ],
        ),
      );
    } else if (_complete) {
      trailing = IconButton(
        tooltip: 'حذف السورة',
        onPressed: onDelete,
        icon: const Icon(Icons.delete_outline),
      );
    } else {
      trailing = IconButton(
        tooltip: ready > 0 ? 'كمّل التحميل' : 'تحميل السورة',
        onPressed: onDownload,
        icon: const Icon(Icons.download_outlined),
      );
    }

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: _complete
            ? AppColors.gold.withValues(alpha: 0.25)
            : theme.colorScheme.surfaceContainerHighest,
        child: Text(
          toArabicDigits(sura.index),
          style: theme.textTheme.labelLarge,
        ),
      ),
      title: Text('سورة ${sura.name}'),
      subtitle: Text('${toArabicDigits(sura.ayaCount)} آية · $status'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_complete)
            const Icon(Icons.check_circle, color: AppColors.gold, size: 18),
          trailing,
        ],
      ),
      onTap: onPlay,
      onLongPress: onAddToPlaylist,
    );
  }
}
