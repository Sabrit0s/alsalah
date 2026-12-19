import 'package:alsalah/features/audio/domain/playlist.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('القوايم بتتحفظ وترجع زي ما هي', () {
    final lists = [
      Playlist(
        id: '1',
        name: 'سور النوم',
        items: const [PlaylistItem('husary', 67), PlaylistItem('minshawy', 32)],
      ),
      Playlist(id: '2', name: 'فاضية'),
    ];
    final back = Playlist.decodeAll(Playlist.encodeAll(lists));
    expect(back.length, 2);
    expect(back.first.name, 'سور النوم');
    expect(back.first.items, const [
      PlaylistItem('husary', 67),
      PlaylistItem('minshawy', 32),
    ]);
    expect(back.last.items, isEmpty);
  });

  test('بيانات بايظة ما بتوقّعش التطبيق', () {
    expect(Playlist.decodeAll(null), isEmpty);
    expect(Playlist.decodeAll('{مش json'), isEmpty);
    expect(Playlist.decodeAll('{"a":1}'), isEmpty);
    final back = Playlist.decodeAll(
      '[{"id":"1","name":"x","items":[{"r":"husary","s":200},{"r":"husary","s":1}]}]',
    );
    expect(back.single.items, const [PlaylistItem('husary', 1)]);
  });

  test('ترتيب السور بالسحب', () {
    final l = ['أ', 'ب', 'ج', 'د'];
    reorderItems(l, 0, 2);
    expect(l, ['ب', 'ج', 'أ', 'د']);
    reorderItems(l, 3, 0);
    expect(l, ['د', 'ب', 'ج', 'أ']);
    reorderItems(l, 9, 0); // مكان مش موجود: مفيش تغيير
    expect(l, ['د', 'ب', 'ج', 'أ']);
  });

  test('"كمّل" بيرجع لنفس السورة والآية', () {
    const r = ListenResume(
      title: 'تنزيلاتي',
      items: [PlaylistItem('husary', 18), PlaylistItem('husary', 36)],
      index: 1,
      aya: 12,
    );
    final back = ListenResume.decode(r.encode())!;
    expect(back.title, 'تنزيلاتي');
    expect(back.items.length, 2);
    expect(back.index, 1);
    expect(back.aya, 12);
    expect(ListenResume.decode('{"t":"x","i":[],"n":0,"a":1}'), isNull);
    expect(
      ListenResume.decode('{"t":"x","i":[{"r":"h","s":1}],"n":5,"a":1}'),
      isNull,
    );
  });
}
