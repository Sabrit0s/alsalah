import 'dart:convert';

/// سورة بصوت شيخ معيّن جوه قايمة تشغيل.
class PlaylistItem {
  const PlaylistItem(this.reciterId, this.sura);

  final String reciterId;
  final int sura;

  Map<String, dynamic> toJson() => {'r': reciterId, 's': sura};

  static PlaylistItem? fromJson(Object? j) {
    if (j is! Map) return null;
    final r = j['r'];
    final s = j['s'];
    if (r is! String || s is! int || s < 1 || s > 114) return null;
    return PlaylistItem(r, s);
  }

  @override
  bool operator ==(Object other) =>
      other is PlaylistItem &&
      other.reciterId == reciterId &&
      other.sura == sura;

  @override
  int get hashCode => Object.hash(reciterId, sura);
}

/// قايمة تشغيل عملها المستخدم.
class Playlist {
  Playlist({required this.id, required this.name, List<PlaylistItem>? items})
    : items = items ?? [];

  final String id;
  String name;
  final List<PlaylistItem> items;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'items': [for (final i in items) i.toJson()],
  };

  static Playlist? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'];
    final name = j['name'];
    if (id is! String || name is! String) return null;
    final raw = j['items'];
    return Playlist(
      id: id,
      name: name,
      items: [
        if (raw is List)
          for (final e in raw) ?PlaylistItem.fromJson(e),
      ],
    );
  }

  static List<Playlist> decodeAll(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final j = jsonDecode(raw);
      if (j is! List) return [];
      return [for (final e in j) ?Playlist.fromJson(e)];
    } on FormatException {
      return [];
    }
  }

  static String encodeAll(List<Playlist> lists) =>
      jsonEncode([for (final p in lists) p.toJson()]);
}

/// آخر مكان المستخدم وقف فيه في الاستماع.
class ListenResume {
  const ListenResume({
    required this.title,
    required this.items,
    required this.index,
    required this.aya,
  });

  /// اسم القايمة أو "سورة كذا".
  final String title;
  final List<PlaylistItem> items;

  /// رقم السورة جوه [items].
  final int index;
  final int aya;

  String encode() => jsonEncode({
    't': title,
    'i': [for (final x in items) x.toJson()],
    'n': index,
    'a': aya,
  });

  static ListenResume? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return null;
      final items = [
        if (j['i'] is List)
          for (final e in j['i'] as List) ?PlaylistItem.fromJson(e),
      ];
      final n = j['n'];
      final a = j['a'];
      final t = j['t'];
      if (items.isEmpty || n is! int || a is! int || t is! String) return null;
      if (n < 0 || n >= items.length || a < 1) return null;
      return ListenResume(title: t, items: items, index: n, aya: a);
    } on FormatException {
      return null;
    }
  }
}

/// بيحرّك عنصر في القايمة من [oldIndex] لـ [newIndex] (مكانه النهائي بعد
/// ما يتشال، زي onReorderItem في ReorderableListView).
void reorderItems<T>(List<T> list, int oldIndex, int newIndex) {
  if (oldIndex < 0 || oldIndex >= list.length) return;
  final item = list.removeAt(oldIndex);
  list.insert(newIndex.clamp(0, list.length), item);
}
