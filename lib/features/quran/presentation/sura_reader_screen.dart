import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import 'page_reader_screen.dart';

import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../audio/data/quran_player.dart';
import '../../audio/presentation/listen_flow.dart';
import '../../audio/presentation/player_bar.dart';
import '../../../core/share/share_image.dart';
import '../../../core/share/share_video.dart';
import '../../audio/data/audio_repository.dart';
import '../../audio/data/download_manager.dart';
import '../../hifz/presentation/hifz_screen.dart';
import '../../tafsir/data/tafsir_repository.dart';
import '../../tafsir/presentation/tafsir_sheet.dart';
import '../data/quran_repository.dart';
import '../data/tajweed.dart';
import '../domain/quran_models.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/widgets/developer_credit.dart';
import '../../../core/i18n/tr.dart';

/// قراءة سورة. كل آية بلوك منفصل عشان نقدر نروح لآية معيّنة ونعلّم عليها.
class SuraReaderScreen extends StatefulWidget {
  const SuraReaderScreen({
    super.key,
    required this.data,
    required this.sura,
    this.initialAya = 1,
  });

  final QuranData data;
  final int sura;
  final int initialAya;

  @override
  State<SuraReaderScreen> createState() => _SuraReaderScreenState();
}

class _SuraReaderScreenState extends State<SuraReaderScreen> {
  SettingsService get _s => SettingsService.instance;

  late int _sura = widget.sura;
  late int _highlight = widget.initialAya;
  bool _userTapped = false;
  late double _fontSize = _s.quranFontSize;
  final Map<int, GlobalKey> _keys = {};
  final _scroll = ScrollController();

  final _player = QuranPlayer.instance;
  int? _lastPlayedAya;

  late bool _showTafsir = _s.quranShowTafsir;
  late bool _showTranslation = _s.quranShowTranslation;

  late bool _tajweed = _s.tajweedColors;

  Future<void> _toggleTajweed() async {
    _tajweed = !_tajweed;
    await _s.setTajweedColors(_tajweed);
    if (_tajweed) await Tajweed.load();
    if (mounted) setState(() {});
  }

  Future<void> _loadInline() async {
    if (_tajweed) await Tajweed.load();
    if (_showTafsir) await TafsirRepository.load(TafsirSource.muyassar);
    if (_showTranslation) await TafsirRepository.load(TafsirSource.sahih);
    if (mounted) setState(() {});
  }

  Future<void> _toggleInline({bool? tafsir, bool? translation}) async {
    if (tafsir != null) {
      _showTafsir = tafsir;
      await _s.setQuranShowTafsir(tafsir);
    }
    if (translation != null) {
      _showTranslation = translation;
      await _s.setQuranShowTranslation(translation);
    }
    await _loadInline();
  }

  @override
  void initState() {
    super.initState();
    _loadInline();
    _s.setQuranLastRead(_sura, widget.initialAya);
    _jumpTo(widget.initialAya);
    _player.addListener(_onPlayer);
  }

  @override
  void dispose() {
    _player.removeListener(_onPlayer);
    _scroll.dispose();
    super.dispose();
  }

  /// الآية اللي بتتقري دلوقتي تتلوّن والشاشة تنزل معاها.
  void _onPlayer() {
    if (!mounted) return;
    final aya = _player.sura == _sura ? _player.currentAya : null;
    if (aya != null && aya != _lastPlayedAya) {
      _lastPlayedAya = aya;
      _s.setQuranLastRead(_sura, aya);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _keys[aya]?.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            alignment: 0.3,
            duration: const Duration(milliseconds: 400),
          );
        }
      });
    }
    setState(() {});
  }

  int? get _playingAya => _player.sura == _sura ? _player.currentAya : null;

  void _listen({int fromAya = 1}) {
    listenToSura(context, sura: widget.data.sura(_sura), fromAya: fromAya);
  }

  void _jumpTo(int aya) {
    if (aya <= 1) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[aya]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx, alignment: 0.1);
      }
    });
  }

  void _changeSura(int delta) {
    final next = _sura + delta;
    if (next < 1 || next > 114) return;
    setState(() {
      _sura = next;
      _highlight = 1;
      _keys.clear();
    });
    _s.setQuranLastRead(_sura, 1);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _setFont(double delta) {
    setState(() => _fontSize = (_fontSize + delta).clamp(18, 44));
    _s.setQuranFontSize(_fontSize);
  }

  Future<void> _ayaActions(int aya) async {
    setState(() {
      _highlight = aya;
      _userTapped = true;
    });
    final suraName = widget.data.sura(_sura).name;
    final marked = _s.isBookmarked(_sura, aya);
    final text = widget.data.displayVerse(_sura, aya);

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              trf('سورة {0} — آية {1}', [suraName, toArabicDigits(aya)]),
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: Text(tr('التفسير والترجمة')),
              onTap: () {
                Navigator.pop(ctx);
                showTafsirSheet(
                  context,
                  suraName: suraName,
                  sura: _sura,
                  aya: aya,
                  ayaText: text,
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.record_voice_over_outlined),
              title: Text(tr('احفظ من هنا')),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => HifzScreen(sura: _sura, fromAya: aya),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.play_circle_outline),
              title: Text(tr('استمع من هنا')),
              onTap: () {
                Navigator.pop(ctx);
                _listen(fromAya: aya);
              },
            ),
            ListTile(
              leading: const Icon(Icons.bookmark_add_outlined),
              title: Text(tr('حفظ موضع القراءة هنا')),
              onTap: () {
                _s.setQuranLastRead(_sura, aya);
                Navigator.pop(ctx);
                _toast(tr('تم حفظ موضعك'));
              },
            ),
            ListTile(
              leading: Icon(
                marked ? Icons.bookmark_remove : Icons.bookmark_border,
              ),
              title: Text(marked ? tr('إزالة العلامة') : tr('إضافة علامة')),
              onTap: () {
                _s.toggleBookmark(_sura, aya);
                Navigator.pop(ctx);
                _toast(marked ? tr('اتشالت العلامة') : tr('اتضافت للعلامات'));
              },
            ),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: Text(tr('شارك الآية كصورة')),
              onTap: () {
                Navigator.pop(ctx);
                showShareImageDialog(
                  context,
                  fileName: 'ayah-$_sura-$aya',
                  text: trf('[سورة {0}: {1}]', [suraName, toArabicDigits(aya)]),
                  card: AyahShareCard(
                    text: text,
                    aya: aya,
                    reference: trf('سورة {0} — آية {1}', [suraName, toArabicDigits(aya)]),
                  ),
                );
              },
            ),
            if (AyahVideo.supported)
              ListTile(
                leading: const Icon(Icons.movie_outlined),
                title: Text(tr('شارك الآية فيديو بصوت الشيخ')),
                onTap: () {
                  Navigator.pop(ctx);
                  _shareVideo(aya, text, suraName);
                },
              ),
            ListTile(
              leading: const Icon(Icons.copy),
              title: Text(tr('نسخ الآية')),
              onTap: () {
                Clipboard.setData(
                  ClipboardData(
                    text: trf('{0} ﴿{1}﴾\n[سورة {2}]', [text, quranDigits(aya), suraName]),
                  ),
                );
                Navigator.pop(ctx);
                _toast(tr('اتنسخت الآية'));
              },
            ),
          ],
        ),
      ),
    );
  }

  /// فيديو الآية: لازم ملف الآية يكون متحمّل بصوت الشيخ المختار.
  Future<void> _shareVideo(int aya, String text, String suraName) async {
    final reciter = await AudioRepository.reciter(_s.reciterId);
    if (reciter.perSurah) {
      _toast(trf('تلاوة {0} ملف واحد لكل سورة. اختار شيخ تاني من الاستماع علشان فيديو الآية.', [reciter.name]));
      return;
    }
    final m = await AudioRepository.manifest(reciter.id);
    if (!await AudioRepository.isReady(m, _sura, aya)) {
      final sura = widget.data.sura(_sura);
      try {
        await DownloadManager.instance.downloadSura(reciter.id, _sura, sura.ayaCount, sura.name);
        _toast(trf('بنحمّل سورة {0} بصوت {1}. جرّب تاني لما تخلص.', [sura.name, reciter.name]));
      } on DownloadException catch (e) {
        _toast(e.message);
      }
      return;
    }
    final f = await AudioRepository.fileFor(reciter.id, _sura, aya);
    if (!mounted) return;
    await showShareVideoDialog(
      context,
      fileName: 'ayah-$_sura-$aya',
      audioPaths: [f.path],
      text: trf('[سورة {0}: {1}] بصوت {2}', [suraName, toArabicDigits(aya), reciter.name]),
      card: AyahShareCard(
        text: text,
        aya: aya,
        reference: trf('سورة {0} — آية {1} — {2}', [suraName, toArabicDigits(aya), reciter.name]),
      ),
    );
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(msg), duration: const Duration(seconds: 1)),
      );
  }

  /// نفس المكان بس صفحات المصحف، والاختيار بيتحفظ.
  void _switchToPages() {
    final aya = _s.quranLastSura == _sura ? (_s.quranLastAya ?? 1) : 1;
    _s.setQuranPageMode(true);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PageReaderScreen(
          data: widget.data,
          initialPosition: QuranPosition(_sura, aya),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sura = widget.data.sura(_sura);
    final juz = widget.data.juzOf(QuranPosition(_sura, 1));

    return Scaffold(
      appBar: AppBar(
        title: Text(trf('سورة {0}', [sura.name])),
        actions: [
          IconButton(
            tooltip: tr('صفحات المصحف'),
            icon: const Icon(Icons.auto_stories_outlined),
            onPressed: _switchToPages,
          ),
          IconButton(
            tooltip: tr('استمع للسورة'),
            icon: const Icon(Icons.headphones_outlined),
            onPressed: () => _listen(),
          ),
          IconButton(
            tooltip: tr('تصغير الخط'),
            icon: const Icon(Icons.text_decrease),
            onPressed: () => _setFont(-2),
          ),
          IconButton(
            tooltip: tr('تكبير الخط'),
            icon: const Icon(Icons.text_increase),
            onPressed: () => _setFont(2),
          ),
          PopupMenuButton<String>(
            tooltip: tr('التفسير والترجمة'),
            icon: const Icon(Icons.menu_book_outlined),
            onSelected: (v) => switch (v) {
              'tafsir' => _toggleInline(tafsir: !_showTafsir),
              'tajweed' => _toggleTajweed(),
              'legend' => showTajweedLegend(context),
              _ => _toggleInline(translation: !_showTranslation),
            },
            itemBuilder: (_) => [
              CheckedPopupMenuItem(
                value: 'tajweed',
                checked: _tajweed,
                child: Text(tr('ألوان التجويد')),
              ),
              PopupMenuItem(value: 'legend', child: Text(tr('شرح ألوان التجويد'))),
              const PopupMenuDivider(),
              CheckedPopupMenuItem(
                value: 'tafsir',
                checked: _showTafsir,
                child: Text(tr('التفسير الميسر تحت كل آية')),
              ),
              CheckedPopupMenuItem(
                value: 'translation',
                checked: _showTranslation,
                child: Text(tr('الترجمة الإنجليزية تحت كل آية')),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: const PlayerBar(),
      body: Directionality(textDirection: TextDirection.rtl, child: SingleChildScrollView(
        controller: _scroll,
        padding: readableInsets(
          context,
          const EdgeInsets.fromLTRB(16, 8, 16, 32),
          maxWidth: kQuranWidth,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SuraHeader(
              name: sura.name,
              info:
                  trf('{0} • {1} آية • الجزء {2}', [sura.isMeccan ? tr('مكية') : tr('مدنية'), toArabicDigits(sura.ayaCount), toArabicDigits(juz)]),
            ),
            if (widget.data.showsBasmalaHeader(_sura))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  widget.data.basmala,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppFonts.quran,
                    fontSize: _fontSize,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            for (var aya = 1; aya <= sura.ayaCount; aya++)
              _AyaBlock(
                key: _keys.putIfAbsent(aya, GlobalKey.new),
                text: widget.data.displayVerse(_sura, aya),
                sura: _sura,
                tajweedOffset: _tajweed && Tajweed.isLoaded
                    ? widget.data.rawVerse(_sura, aya).length -
                        widget.data.displayVerse(_sura, aya).length
                    : null,
                number: aya,
                fontSize: _fontSize,
                highlighted: _playingAya != null
                    ? aya == _playingAya
                    : aya == _highlight && (_highlight > 1 || _userTapped),
                bookmarked: _s.isBookmarked(_sura, aya),
                onTap: () => _ayaActions(aya),
                tafsir: _showTafsir
                    ? TafsirRepository.cached(TafsirSource.muyassar, _sura, aya)
                    : null,
                translation: _showTranslation
                    ? TafsirRepository.cached(TafsirSource.sahih, _sura, aya)
                    : null,
              ),
            const SizedBox(height: 24),
            Row(
              children: [
                if (_sura > 1)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _changeSura(-1),
                      child: Text(
                        trf('السابقة: {0}', [widget.data.sura(_sura - 1).name]),
                      ),
                    ),
                  ),
                if (_sura > 1 && _sura < 114) const SizedBox(width: 12),
                if (_sura < 114)
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _changeSura(1),
                      child: Text(
                        trf('التالية: {0}', [widget.data.sura(_sura + 1).name]),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      )),
    );
  }
}

class _SuraHeader extends StatelessWidget {
  const _SuraHeader({required this.name, required this.info});
  final String name;
  final String info;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.gold, width: 1.5),
      ),
      child: Column(
        children: [
          Text(
            trf('سورة {0}', [name]),
            style: const TextStyle(
              fontFamily: AppFonts.scripture,
              color: AppColors.gold,
              fontSize: 26,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            info,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
          ),
        ],
      ),
    );
  }
}

class _AyaBlock extends StatelessWidget {
  const _AyaBlock({
    super.key,
    required this.text,
    required this.sura,
    required this.number,
    required this.fontSize,
    required this.highlighted,
    required this.bookmarked,
    required this.onTap,
    this.tafsir,
    this.translation,
    this.tajweedOffset,
  });

  final int sura;

  /// مكان النص المعروض جوه نص Tanzil (البسملة بتتشال من أول آية)؛ null = من غير ألوان.
  final int? tajweedOffset;

  final String? tafsir;
  final String? translation;
  final String text;
  final int number;
  final double fontSize;
  final bool highlighted;
  final bool bookmarked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: highlighted ? AppColors.gold.withValues(alpha: 0.15) : null,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  if (tajweedOffset case final off?)
                    ...Tajweed.spans(sura, number, text, off,
                        dark: theme.brightness == Brightness.dark)
                  else
                    TextSpan(text: text),
                  const TextSpan(text: ' '),
                  TextSpan(
                    text: '﴿${quranDigits(number)}﴾',
                    style: TextStyle(
                      color: bookmarked
                          ? AppColors.gold
                          : theme.colorScheme.secondary,
                      fontWeight: bookmarked ? FontWeight.w700 : null,
                    ),
                  ),
                ],
              ),
              textAlign: TextAlign.justify,
              style: TextStyle(
                fontFamily: AppFonts.quran,
                fontSize: fontSize,
                height: 2.0,
              ),
            ),
            if (tafsir != null)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 6),
                child: Text(
                  tafsir!,
                  textAlign: TextAlign.justify,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.7,
                  ),
                ),
              ),
            if (translation != null)
              Directionality(
                textDirection: TextDirection.ltr,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    translation!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// كارت الآية اللي بيتحوّل صورة للمشاركة.
class AyahShareCard extends StatelessWidget {
  const AyahShareCard({
    super.key,
    required this.text,
    required this.aya,
    required this.reference,
  });

  final String text;
  final int aya;
  final String reference;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 360,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gold, width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$text ﴿${quranDigits(aya)}﴾',
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              fontFamily: AppFonts.quran,
              fontSize: 24,
              height: 2,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            reference,
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              color: AppColors.gold,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${tr('تطبيق الصلاح')} • ${developerCopyright()}',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
