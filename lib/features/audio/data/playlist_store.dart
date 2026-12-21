import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/settings/settings_service.dart';
import '../../quran/data/quran_repository.dart';
import '../domain/playlist.dart';
import 'audio_repository.dart';
import '../../../core/i18n/tr.dart';

/// قوايم التشغيل اللي المستخدم عملها، محفوظة على الموبايل بس.
class PlaylistStore extends ChangeNotifier {
  PlaylistStore._();
  static final PlaylistStore instance = PlaylistStore._();

  SettingsService get _s => SettingsService.instance;

  List<Playlist>? _lists;

  /// بعد استرجاع نسخة احتياطية: نقرا القوايم من جديد.
  void reload() {
    _lists = null;
    notifyListeners();
  }

  List<Playlist> get lists => _lists ??= Playlist.decodeAll(_s.playlistsJson);

  Playlist? byId(String id) {
    for (final p in lists) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> _save() async {
    await _s.setPlaylistsJson(Playlist.encodeAll(lists));
    notifyListeners();
  }

  Future<Playlist> create(String name) async {
    final p = Playlist(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.trim().isEmpty ? tr('قايمتي') : name.trim(),
    );
    lists.add(p);
    await _save();
    return p;
  }

  Future<void> rename(String id, String name) async {
    final p = byId(id);
    if (p == null || name.trim().isEmpty) return;
    p.name = name.trim();
    await _save();
  }

  Future<void> delete(String id) async {
    lists.removeWhere((p) => p.id == id);
    await _save();
  }

  /// بيرجع false لو السورة دي بنفس الشيخ موجودة في القايمة قبل كده.
  Future<bool> add(String id, PlaylistItem item) async {
    final p = byId(id);
    if (p == null || p.items.contains(item)) return false;
    p.items.add(item);
    await _save();
    return true;
  }

  Future<void> removeAt(String id, int index) async {
    final p = byId(id);
    if (p == null || index < 0 || index >= p.items.length) return;
    p.items.removeAt(index);
    await _save();
  }

  Future<void> reorder(String id, int oldIndex, int newIndex) async {
    final p = byId(id);
    if (p == null) return;
    reorderItems(p.items, oldIndex, newIndex);
    await _save();
  }

  /// كل السور المتحمّلة كاملة، مقسمة بالشيخ ("تنزيلاتي").
  static Future<Map<String, List<PlaylistItem>>> downloaded() async {
    final data = await QuranRepository.load();
    final out = <String, List<PlaylistItem>>{};
    final root = await AudioRepository.root();
    for (final r in await AudioRepository.reciters()) {
      // من غير فولدر يبقى مفيش تحميلات، فمش محتاجين نقرا بصمات الشيخ ده.
      if (!await Directory('${root.path}/${r.id}').exists()) continue;
      final m = await AudioRepository.manifest(r.id);
      final ready = await AudioRepository.readyCountsBySura(
        m,
        data.suras.length,
        ayaCounts: [for (final s in data.suras) s.ayaCount],
      );
      final items = [
        for (final s in data.suras)
          if (ready[s.index - 1] == s.ayaCount) PlaylistItem(r.id, s.index),
      ];
      if (items.isNotEmpty) out[r.id] = items;
    }
    return out;
  }
}
