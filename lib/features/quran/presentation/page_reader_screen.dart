import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../audio/data/quran_player.dart';
import '../../audio/presentation/listen_flow.dart';
import '../../audio/presentation/player_bar.dart';
import '../../tafsir/presentation/tafsir_sheet.dart';
import '../data/mushaf_layout.dart';
import '../data/quran_repository.dart';
import '../data/tajweed.dart';
import '../domain/quran_models.dart';
import 'sura_reader_screen.dart';
import '../../../core/i18n/tr.dart';

/// المصحف بالصفحات زي المطبوع: مصحف المدينة (طبعة 1441)، 604 صفحة،
/// 15 سطر، وكل سطر فيه نفس كلمات السطر في المطبوع ومتوزعة على عرضه.
/// نص الكلمات هو نص Tanzil نفسه ([verseWords]).
class PageReaderScreen extends StatefulWidget {
  const PageReaderScreen({
    super.key,
    required this.data,
    this.initialPage,
    this.initialPosition,
    this.onMarkRead,
    this.markLabel,
  });

  final QuranData data;
  final int? initialPage;

  /// لو موجودة، الصفحة بتتظبط على الآية دي بالظبط (حسب ترتيب صفحات المطبوع).
  final QuranPosition? initialPosition;

  /// لو موجودة (من الختمة)، بيظهر زرار "قريت لحد الصفحة دي".
  final Future<void> Function(int page)? onMarkRead;
  final String Function(int page)? markLabel;

  @override
  State<PageReaderScreen> createState() => _PageReaderScreenState();
}

class _PageReaderScreenState extends State<PageReaderScreen> {
  SettingsService get _s => SettingsService.instance;

  late int _page = (widget.initialPage ??
          (widget.initialPosition == null
              ? _s.quranLastPage
              : widget.data.pageOf(widget.initialPosition!)))
      .clamp(
    1,
    widget.data.pageCount,
  );
  late final PageController _controller = PageController(
    initialPage: _page - 1,
  );
  MushafLayout? _layout;
  final _player = QuranPlayer.instance;
  (int, int)? _lastPlayed;

  @override
  void initState() {
    super.initState();
    _player.addListener(_onPlayer);
    if (SettingsService.instance.tajweedColors) {
      Tajweed.load().then((_) {
        if (mounted) setState(() {});
      });
    }
    MushafLayout.load().then((l) {
      if (!mounted) return;
      setState(() => _layout = l);
      // نفس الآية في ترتيب صفحات المطبوع (ممكن تفرق صفحة عن الحساب التقريبي).
      final p = widget.initialPosition;
      final exact = p == null ? null : l.pageOfAya(p.sura, p.aya);
      if (exact != null && exact != _page && _controller.hasClients) {
        _controller.jumpToPage(exact - 1);
      }
    });
  }

  @override
  void dispose() {
    _player.removeListener(_onPlayer);
    _controller.dispose();
    super.dispose();
  }

  /// الآية اللي بتتقري دلوقتي (لو فيه تلاوة شغالة).
  (int, int)? get _playing {
    final s = _player.sura, a = _player.currentAya;
    return s == null || a == null ? null : (s, a);
  }

  /// المصحف بيقلب لوحده للصفحة اللي فيها الآية اللي بتتقري.
  void _onPlayer() {
    if (!mounted) return;
    final now = _playing;
    if (now != null && now != _lastPlayed) {
      _lastPlayed = now;
      final page = _layout?.pageOfAya(now.$1, now.$2);
      if (page != null && page != _page && _controller.hasClients) {
        _controller.animateToPage(
          page - 1,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeInOut,
        );
      }
    }
    setState(() {});
  }

  /// تشغيل التلاوة من آية معيّنة (بالقارئ اللي في الإعدادات).
  void _listenFrom(int sura, int aya) {
    listenToSura(context, sura: widget.data.sura(sura), fromAya: aya);
  }

  /// أول آية في الصفحة حسب سطور المصحف المطبوع.
  WordToken? _firstWord(int page) {
    final l = _layout;
    if (l == null) return null;
    for (final line in l.pages[page - 1]) {
      for (final t in line) {
        if (t is WordToken) return t;
      }
    }
    return null;
  }

  void _onPage(int index) {
    setState(() => _page = index + 1);
    _s.setQuranLastPage(_page);
    final first = _firstWord(_page);
    if (first != null) _s.setQuranLastRead(first.sura, first.aya);
  }

  /// نفس المكان بس آيات متصلة، والاختيار بيتحفظ.
  void _switchToVerses() {
    final w = _firstWord(_page);
    final first = w == null
        ? widget.data.versesOfPage(_page).first
        : QuranPosition(w.sura, w.aya);
    SettingsService.instance.setQuranPageMode(false);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => SuraReaderScreen(
          data: widget.data,
          sura: first.sura,
          initialAya: first.aya,
        ),
      ),
    );
  }

  Future<void> _goTo() async {
    final controller = TextEditingController();
    final page = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('روح لصفحة')),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            hintText: trf('من 1 لـ {0}', [widget.data.pageCount]),
          ),
          onSubmitted: (v) => Navigator.pop(ctx, int.tryParse(v)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('إلغاء')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(controller.text)),
            child: Text(tr('روح')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (page == null || page < 1 || page > widget.data.pageCount) return;
    _controller.jumpToPage(page - 1);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final layout = _layout;
    final firstSura =
        _firstWord(_page)?.sura ?? data.versesOfPage(_page).first.sura;
    final mark = widget.onMarkRead;
    return Scaffold(
      appBar: AppBar(
        title: Text(trf('سورة {0}', [data.sura(firstSura).name])),
        actions: [
          IconButton(
            tooltip: tr('استمع من أول الصفحة'),
            icon: const Icon(Icons.play_circle_outline),
            onPressed: () {
              final w = _firstWord(_page);
              if (w != null) _listenFrom(w.sura, w.aya);
            },
          ),
          IconButton(
            tooltip: tr('روح لصفحة'),
            icon: const Icon(Icons.find_in_page_outlined),
            onPressed: _goTo,
          ),
          PopupMenuButton<String>(
            tooltip: tr('ألوان التجويد'),
            icon: Icon(
              Icons.palette_outlined,
              color: SettingsService.instance.tajweedColors ? AppColors.gold : null,
            ),
            onSelected: (v) async {
              if (v == 'legend') {
                await showTajweedLegend(context);
                return;
              }
              final s = SettingsService.instance;
              await s.setTajweedColors(!s.tajweedColors);
              if (s.tajweedColors) await Tajweed.load();
              if (mounted) setState(() {});
            },
            itemBuilder: (_) => [
              CheckedPopupMenuItem(
                value: 'toggle',
                checked: SettingsService.instance.tajweedColors,
                child: Text(tr('ألوان التجويد')),
              ),
              PopupMenuItem(value: 'legend', child: Text(tr('شرح ألوان التجويد'))),
            ],
          ),
          if (mark == null)
            IconButton(
              tooltip: tr('آيات متصلة'),
              icon: const Icon(Icons.view_agenda_outlined),
              onPressed: _switchToVerses,
            ),
        ],
      ),
      bottomNavigationBar: mark == null
          ? const PlayerBar()
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: FilledButton.icon(
                  icon: const Icon(Icons.check),
                  label: Text(
                    widget.markLabel?.call(_page) ??
                        trf('قريت لحد صفحة {0}', [toArabicDigits(_page)]),
                  ),
                  onPressed: () async {
                    await mark(_page);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text(
                            trf('اتسجّل لحد صفحة {0}', [toArabicDigits(_page)]),
                          ),
                        ),
                      );
                  },
                ),
              ),
            ),
      body: Directionality(textDirection: TextDirection.rtl, child: layout == null
          ? const Center(child: CircularProgressIndicator())
          : PageView.builder(
              controller: _controller,
              itemCount: layout.pages.length,
              onPageChanged: _onPage,
              itemBuilder: (context, i) => _MushafPage(
                data: data,
                layout: layout,
                page: i + 1,
                playing: _playing,
                onListen: _listenFrom,
              ),
            )),
    );
  }
}

class _MushafPage extends StatelessWidget {
  const _MushafPage({
    required this.data,
    required this.layout,
    required this.page,
    required this.playing,
    required this.onListen,
  });
  final QuranData data;
  final MushafLayout layout;
  final int page;

  /// (سورة، آية) اللي بتتقري دلوقتي.
  final (int, int)? playing;
  final void Function(int sura, int aya) onListen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lines = layout.pages[page - 1];
    final firstWord = lines.expand((l) => l).whereType<WordToken>().first;
    final juz = data.juzOf(QuranPosition(firstWord.sura, firstWord.aya));
    // أول صفحتين (الفاتحة وأول البقرة) سطورهم في النص زي المطبوع.
    final centered = page <= 2;

    return LayoutBuilder(
      builder: (context, box) {
        final maxWidth = box.maxWidth.clamp(0.0, kQuranWidth) - 24;
        // 15 سطر في ارتفاع الشاشة، ولو الشاشة صغيرة الصفحة بتنزل لتحت.
        final bodyHeight = box.maxHeight - 64;
        final lineHeight = (bodyHeight / 15).clamp(34.0, 70.0);
        final fontSize = (lineHeight * 0.52).clamp(16.0, maxWidth / 13);

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Center(
            child: SizedBox(
              width: maxWidth,
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        trf('الجزء {0}', [toArabicDigits(juz)]),
                        style: theme.textTheme.bodySmall,
                      ),
                      Text(
                        trf('سورة {0}', [data.sura(firstWord.sura).name]),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const Divider(height: 8),
                  for (final line in lines)
                    SizedBox(
                      height: line.first is SuraHeaderToken
                          ? lineHeight * 1.05
                          : lineHeight,
                      child: _MushafLine(
                        data: data,
                        tokens: line,
                        width: maxWidth,
                        fontSize: fontSize,
                        centered: centered,
                        playing: playing,
                        onListen: onListen,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    toArabicDigits(page),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// سطر واحد من المصحف: كلماته متوزعة على عرض السطر كله زي المطبوع.
class _MushafLine extends StatelessWidget {
  const _MushafLine({
    required this.data,
    required this.tokens,
    required this.width,
    required this.fontSize,
    required this.centered,
    required this.playing,
    required this.onListen,
  });

  final QuranData data;
  final List<MushafToken> tokens;
  final double width;
  final double fontSize;
  final bool centered;
  final (int, int)? playing;
  final void Function(int sura, int aya) onListen;

  void _tafsir(BuildContext context, int sura, int aya) => showTafsirSheet(
    context,
    suraName: data.sura(sura).name,
    sura: sura,
    aya: aya,
    ayaText: data.displayVerse(sura, aya),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final first = tokens.first;
    if (first is SuraHeaderToken) {
      return _SuraBanner(name: data.sura(first.sura).arName);
    }

    final base = TextStyle(
      fontFamily: AppFonts.quran,
      fontSize: fontSize,
      height: 1.4,
      color: theme.colorScheme.onSurface,
    );
    if (first is BasmalaToken) {
      return Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            data.basmala,
            style: base.copyWith(color: theme.colorScheme.primary),
          ),
        ),
      );
    }

    // نص كل عنصر في السطر.
    final tajweed = SettingsService.instance.tajweedColors && Tajweed.isLoaded;
    final dark = theme.brightness == Brightness.dark;
    final offsets = <int, int>{};
    final pieces = <(String, TextStyle, int?, int?)>[];
    for (final t in tokens) {
      switch (t) {
        case WordToken(:final sura, :final aya, :final position):
          final words = verseWords(data, sura, aya);
          if (position <= words.length) {
            if (tajweed) {
              final o = verseWordOffsets(data, sura, aya)[position - 1];
              if (o >= 0) offsets[pieces.length] = o;
            }
            pieces.add((words[position - 1], base, sura, aya));
          }
        case AyahEndToken(:final sura, :final aya):
          pieces.add((
            '﴿${quranDigits(aya)}﴾',
            base.copyWith(color: theme.colorScheme.secondary),
            sura,
            aya,
          ));
        case QuarterToken():
          pieces.add((
            tr('۞'),
            base.copyWith(color: theme.colorScheme.secondary),
            null,
            null,
          ));
        case SuraHeaderToken() || BasmalaToken():
          break;
      }
    }

    // لو الكلام أعرض من السطر بنصغّر الخط شوية؛ وبعدين بنوزّع المسافات على العرض.
    final dir = Directionality.of(context);
    double natural(double size) {
      var w = 0.0;
      for (final p in pieces) {
        final tp = TextPainter(
          text: TextSpan(
            text: p.$1,
            style: p.$2.copyWith(fontSize: size),
          ),
          textDirection: dir,
        )..layout();
        w += tp.width;
      }
      return w + (pieces.length - 1) * size * 0.2;
    }

    var size = fontSize;
    final w = natural(size);
    if (w > width) size = size * width / w * 0.98;

    // الآية اللي بتتقري بتنوّر (خلفية دهبي خفيفة على كلماتها ورقمها).
    final glow = AppColors.gold.withValues(alpha: 0.28);
    final children = [
      for (final (i, p) in pieces.indexed)
        GestureDetector(
          onTap: p.$3 == null ? null : () => _tafsir(context, p.$3!, p.$4!),
          onLongPress: p.$3 == null ? null : () => onListen(p.$3!, p.$4!),
          child: Text.rich(
            offsets[i] == null
                ? TextSpan(text: p.$1)
                : TextSpan(children: Tajweed.spans(p.$3!, p.$4!, p.$1, offsets[i]!, dark: dark)),
            style: p.$2.copyWith(
              fontSize: size,
              backgroundColor: p.$3 != null && playing == (p.$3!, p.$4!) ? glow : null,
            ),
            maxLines: 1,
            softWrap: false,
          ),
        ),
    ];

    return Row(
      mainAxisAlignment: centered || children.length < 2
          ? MainAxisAlignment.center
          : MainAxisAlignment.spaceBetween,
      children: centered
          ? [
              for (final c in children)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: size * 0.12),
                  child: c,
                ),
            ]
          : children,
    );
  }
}

class _SuraBanner extends StatelessWidget {
  const _SuraBanner({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    // البانر بياخد ارتفاع السطر بالظبط زي المصحف المطبوع، والاسم بيتصغّر لو محتاج.
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3, horizontal: 24),
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 16),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gold, width: 1.2),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          trf('سورة {0}', [name]),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: AppFonts.scripture,
            color: AppColors.gold,
            fontSize: 22,
            height: 1.2,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
