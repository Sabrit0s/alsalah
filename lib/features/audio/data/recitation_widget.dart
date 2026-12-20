import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../../../core/i18n/tr.dart';
import '../../quran/domain/quran_models.dart';
import 'quran_player.dart';

/// بيبعت حالة التلاوة لويدجت التلاوة على الشاشة الرئيسية (أندرويد بس).
/// الويدجت نفسه بيتحكم في التشغيل من غير التطبيق؛ هنا بنحدّث اللي بيعرضه.
class RecitationWidget {
  RecitationWidget._();

  static const String androidProvider =
      'com.ahmedsabry.alsalah.RecitationWidgetProvider';

  static String? _last;

  /// النص اللي الويدجت بيعرضه للحالة دي (عام عشان الاختبارات).
  static ({bool active, bool playing, String title, String sub}) stateOf(
    QuranPlayer p,
  ) {
    if (!p.hasSession) {
      return (active: false, playing: false, title: '', sub: '');
    }
    final aya = p.currentAya;
    final title = [
      trf('سورة {0}', [p.suraName ?? '']),
      if (aya != null) trf('آية {0}', [toArabicDigits(aya)]),
    ].join(' — ');
    return (
      active: true,
      playing: p.isPlaying,
      title: title,
      sub: p.reciterName ?? '',
    );
  }

  static void init() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final p = QuranPlayer.instance;
    p.addListener(() => _push(p));
    _push(p);
  }

  static Future<void> _push(QuranPlayer p) async {
    final s = stateOf(p);
    final key = '${s.active}|${s.playing}|${s.title}|${s.sub}';
    if (key == _last) return;
    _last = key;
    try {
      await HomeWidget.saveWidgetData<bool>('rec_active', s.active);
      await HomeWidget.saveWidgetData<bool>('rec_playing', s.playing);
      await HomeWidget.saveWidgetData<String>('rec_title', s.title);
      await HomeWidget.saveWidgetData<String>('rec_sub', s.sub);
      await HomeWidget.saveWidgetData<String>('rec_idle_title', tr('التلاوة'));
      await HomeWidget.saveWidgetData<String>(
        'rec_idle',
        tr('اضغط هنا واختار تلاوة'),
      );
      await HomeWidget.updateWidget(qualifiedAndroidName: androidProvider);
    } catch (e) {
      debugPrint('Recitation widget update failed: $e');
    }
  }
}
