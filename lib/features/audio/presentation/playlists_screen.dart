import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/theme/app_theme.dart';
import '../../quran/data/quran_repository.dart';
import '../../quran/domain/quran_models.dart';
import '../data/audio_repository.dart';
import '../data/playlist_store.dart';
import '../data/quran_player.dart';
import '../domain/audio_models.dart';
import '../domain/playlist.dart';
import 'player_bar.dart';

/// قوايم التشغيل: "تنزيلاتي" (لوحدها من السور المتحمّلة) وقوايم المستخدم.
class PlaylistsScreen extends StatefulWidget {
  const PlaylistsScreen({super.key});

  @override
  State<PlaylistsScreen> createState() => _PlaylistsScreenState();
}

class _PlaylistsScreenState extends State<PlaylistsScreen> {
  final _store = PlaylistStore.instance;
  late Future<_Downloads> _downloads = _loadDownloads();

  static Future<_Downloads> _loadDownloads() async {
    final reciters = {
      for (final r in await AudioRepository.reciters()) r.id: r,
    };
    return _Downloads(reciters, await PlaylistStore.downloaded());
  }

  Future<void> _create() async {
    final name = await askPlaylistName(context);
    if (name == null) return;
    await _store.create(name);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('قوايم التشغيل')),
      bottomNavigationBar: const PlayerBar(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.playlist_add),
        label: const Text('قايمة جديدة'),
      ),
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, _) => RefreshIndicator(
          onRefresh: () async {
            setState(() => _downloads = _loadDownloads());
            await _downloads;
          },
          child: ListView(
            padding: readableInsets(
              context,
              const EdgeInsets.fromLTRB(16, 12, 16, 96),
            ),
            children: [
              const ResumeCard(),
              Text('قوايمي', style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              if (_store.lists.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'اعمل قايمة، وبعدين اضغط مطوّل على أي سورة في صفحة الشيخ عشان تضيفها.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              for (final p in _store.lists)
                Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.queue_music,
                      color: AppColors.gold,
                    ),
                    title: Text(p.name),
                    subtitle: Text('${toArabicDigits(p.items.length)} سورة'),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PlaylistItemsScreen(playlistId: p.id),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Text('تنزيلاتي', style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              FutureBuilder<_Downloads>(
                future: _downloads,
                builder: (context, snap) {
                  final d = snap.data;
                  if (d == null) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (d.byReciter.isEmpty) {
                    return Text(
                      'أي سورة تنزّلها هتظهر هنا لوحدها.',
                      style: theme.textTheme.bodySmall,
                    );
                  }
                  return Column(
                    children: [
                      for (final e in d.byReciter.entries)
                        Card(
                          child: ListTile(
                            leading: const Icon(
                              Icons.download_done,
                              color: AppColors.gold,
                            ),
                            title: Text(d.reciters[e.key]?.name ?? e.key),
                            subtitle: Text(
                              '${toArabicDigits(e.value.length)} سورة متحمّلة',
                            ),
                            trailing: const Icon(Icons.chevron_left),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => PlaylistItemsScreen(
                                  title:
                                      'تنزيلات ${d.reciters[e.key]?.name ?? ''}',
                                  fixedItems: e.value,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Downloads {
  const _Downloads(this.reciters, this.byReciter);
  final Map<String, Reciter> reciters;
  final Map<String, List<PlaylistItem>> byReciter;
}

/// كارت "كمّل من حيث وقفت" (بيختفي لو مفيش حاجة).
class ResumeCard extends StatelessWidget {
  const ResumeCard({super.key});

  @override
  Widget build(BuildContext context) {
    final player = QuranPlayer.instance;
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        final r = player.resume;
        if (r == null || player.queueTitle != null) {
          return const SizedBox.shrink();
        }
        return FutureBuilder<QuranData>(
          future: QuranRepository.load(),
          builder: (context, snap) {
            final data = snap.data;
            if (data == null) return const SizedBox.shrink();
            final s = data.sura(r.items[r.index].sura);
            return Card(
              color: AppColors.green,
              margin: const EdgeInsets.only(bottom: 16),
              child: ListTile(
                leading: const Icon(
                  Icons.play_circle_fill,
                  color: AppColors.gold,
                  size: 36,
                ),
                title: const Text(
                  'كمّل الاستماع',
                  style: TextStyle(color: AppColors.gold),
                ),
                subtitle: Text(
                  '${r.title} — سورة ${s.name}، آية ${toArabicDigits(r.aya)}',
                  style: const TextStyle(color: Colors.white),
                ),
                onTap: () async {
                  final n = await player.resumeLast();
                  if (n == 0 && context.mounted) {
                    showToast(
                      context,
                      'السور دي مش متحمّلة على الموبايل دلوقتي.',
                    );
                  }
                },
              ),
            );
          },
        );
      },
    );
  }
}

/// سور قايمة تشغيل: قايمة المستخدم (بتترتّب وتتمسح منها سور)، أو قايمة ثابتة
/// زي تنزيلات شيخ.
class PlaylistItemsScreen extends StatefulWidget {
  const PlaylistItemsScreen({
    super.key,
    this.playlistId,
    this.title,
    this.fixedItems,
  }) : assert(playlistId != null || fixedItems != null);

  final String? playlistId;
  final String? title;
  final List<PlaylistItem>? fixedItems;

  @override
  State<PlaylistItemsScreen> createState() => _PlaylistItemsScreenState();
}

class _PlaylistItemsScreenState extends State<PlaylistItemsScreen> {
  final _store = PlaylistStore.instance;
  final _info = _loadInfo();

  static Future<(QuranData, Map<String, Reciter>)> _loadInfo() async => (
    await QuranRepository.load(),
    {for (final r in await AudioRepository.reciters()) r.id: r},
  );

  Playlist? get _playlist =>
      widget.playlistId == null ? null : _store.byId(widget.playlistId!);

  List<PlaylistItem> get _items =>
      widget.fixedItems ?? _playlist?.items ?? const [];

  String get _title => widget.title ?? _playlist?.name ?? '';

  Future<void> _play(int index) async {
    final n = await QuranPlayer.instance.playQueue(
      title: _title,
      items: List.of(_items),
      startIndex: index,
    );
    if (!mounted) return;
    if (n == 0) {
      showToast(
        context,
        'مفيش ولا سورة متحمّلة في القايمة دي. نزّلها من صفحة الشيخ الأول.',
      );
    }
  }

  Future<void> _rename() async {
    final p = _playlist;
    if (p == null) return;
    final name = await askPlaylistName(context, initial: p.name);
    if (name != null) await _store.rename(p.id, name);
  }

  Future<void> _delete() async {
    final p = _playlist;
    if (p == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('حذف "${p.name}"'),
        content: const Text(
          'القايمة بس هي اللي هتتمسح، والتلاوات المتحمّلة هتفضل.',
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
    await _store.delete(p.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final editable = widget.playlistId != null;
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final items = _items;
        return Scaffold(
          appBar: AppBar(
            title: Text(_title),
            actions: [
              if (editable)
                PopupMenuButton<String>(
                  onSelected: (v) => v == 'rename' ? _rename() : _delete(),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'rename', child: Text('تغيير الاسم')),
                    PopupMenuItem(value: 'delete', child: Text('حذف القايمة')),
                  ],
                ),
            ],
          ),
          bottomNavigationBar: const PlayerBar(),
          floatingActionButton: items.isEmpty
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _play(0),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('تشغيل الكل'),
                ),
          body: FutureBuilder<(QuranData, Map<String, Reciter>)>(
            future: _info,
            builder: (context, snap) {
              final info = snap.data;
              if (info == null) {
                return const Center(child: CircularProgressIndicator());
              }
              final (data, reciters) = info;
              if (items.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'القايمة فاضية. افتح صفحة أي شيخ واضغط مطوّل على السورة عشان تضيفها هنا.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }
              Widget row(int i) {
                final it = items[i];
                final s = data.sura(it.sura);
                return ListTile(
                  key: ValueKey('${it.reciterId}:${it.sura}'),
                  leading: CircleAvatar(child: Text(toArabicDigits(s.index))),
                  title: Text('سورة ${s.name}'),
                  subtitle: Text(reciters[it.reciterId]?.name ?? it.reciterId),
                  onTap: () => _play(i),
                  trailing: editable
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'شيلها من القايمة',
                              icon: const Icon(Icons.remove_circle_outline),
                              onPressed: () =>
                                  _store.removeAt(widget.playlistId!, i),
                            ),
                            ReorderableDragStartListener(
                              index: i,
                              child: const Padding(
                                padding: EdgeInsets.all(8),
                                child: Icon(Icons.drag_handle),
                              ),
                            ),
                          ],
                        )
                      : IconButton(
                          tooltip: 'ضيفها لقايمة',
                          icon: const Icon(Icons.playlist_add),
                          onPressed: () =>
                              showAddToPlaylist(context, it, suraName: s.name),
                        ),
                );
              }

              final pad = readableInsets(
                context,
                const EdgeInsets.only(bottom: 96),
              );
              if (!editable) {
                return ListView.builder(
                  padding: pad,
                  itemCount: items.length,
                  itemBuilder: (_, i) => row(i),
                );
              }
              return ReorderableListView.builder(
                padding: pad,
                buildDefaultDragHandles: false,
                itemCount: items.length,
                onReorderItem: (a, b) =>
                    _store.reorder(widget.playlistId!, a, b),
                itemBuilder: (_, i) => row(i),
              );
            },
          ),
        );
      },
    );
  }
}

void showToast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

/// بيسأل عن اسم القايمة. بيرجع null لو المستخدم لغى.
Future<String?> askPlaylistName(
  BuildContext context, {
  String initial = '',
}) async {
  final c = TextEditingController(text: initial);
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(initial.isEmpty ? 'قايمة جديدة' : 'اسم القايمة'),
      content: TextField(
        controller: c,
        autofocus: true,
        maxLength: 40,
        decoration: const InputDecoration(hintText: 'مثلًا: سور قبل النوم'),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, c.text),
          child: const Text('حفظ'),
        ),
      ],
    ),
  );
  c.dispose();
  if (name == null || name.trim().isEmpty) return null;
  return name.trim();
}

/// بيضيف سورة لقايمة (أو لقايمة جديدة).
Future<void> showAddToPlaylist(
  BuildContext context,
  PlaylistItem item, {
  required String suraName,
}) async {
  final store = PlaylistStore.instance;
  final picked = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'ضيف سورة $suraName لـ',
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
          ),
          for (final p in store.lists)
            ListTile(
              leading: const Icon(Icons.queue_music),
              title: Text(p.name),
              subtitle: Text('${toArabicDigits(p.items.length)} سورة'),
              onTap: () => Navigator.pop(ctx, p.id),
            ),
          ListTile(
            leading: const Icon(Icons.playlist_add),
            title: const Text('قايمة جديدة'),
            onTap: () => Navigator.pop(ctx, ''),
          ),
        ],
      ),
    ),
  );
  if (picked == null || !context.mounted) return;
  var id = picked;
  if (id.isEmpty) {
    final name = await askPlaylistName(context);
    if (name == null) return;
    id = (await store.create(name)).id;
  }
  final added = await store.add(id, item);
  if (!context.mounted) return;
  final listName = store.byId(id)?.name ?? '';
  showToast(
    context,
    added
        ? 'اتضافت سورة $suraName لـ "$listName"'
        : 'سورة $suraName موجودة في "$listName" قبل كده',
  );
}
