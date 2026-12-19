import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../tafsir/presentation/tafsir_sheet.dart';
import '../data/quran_repository.dart';
import '../domain/quran_models.dart';

/// المصحف بالصفحات: نفس تقسيم صفحات مصحف المدينة (604 صفحة).
/// النص هو نص Tanzil نفسه؛ ترتيب السطور جوه الصفحة مش زي المطبوع بالظبط.
class PageReaderScreen extends StatefulWidget {
  const PageReaderScreen({
    super.key,
    required this.data,
    this.initialPage,
    this.onMarkRead,
    this.markLabel,
  });

  final QuranData data;
  final int? initialPage;

  /// لو موجودة (من الختمة)، بيظهر زرار "قريت لحد الصفحة دي".
  final Future<void> Function(int page)? onMarkRead;
  final String Function(int page)? markLabel;

  @override
  State<PageReaderScreen> createState() => _PageReaderScreenState();
}

class _PageReaderScreenState extends State<PageReaderScreen> {
  SettingsService get _s => SettingsService.instance;

  late int _page = (widget.initialPage ?? _s.quranLastPage)
      .clamp(1, widget.data.pageCount);
  late final PageController _controller = PageController(initialPage: _page - 1);
  late double _fontSize = _s.quranFontSize;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onPage(int index) {
    setState(() => _page = index + 1);
    _s.setQuranLastPage(_page);
    final first = widget.data.versesOfPage(_page).first;
    _s.setQuranLastRead(first.sura, first.aya);
  }

  Future<void> _goTo() async {
    final controller = TextEditingController();
    final page = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('روح لصفحة'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(hintText: 'من 1 لـ ${widget.data.pageCount}'),
          onSubmitted: (v) => Navigator.pop(ctx, int.tryParse(v)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(controller.text)),
            child: const Text('روح'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (page == null || page < 1 || page > widget.data.pageCount) return;
    _controller.jumpToPage(page - 1);
  }

  void _setFont(double delta) {
    setState(() => _fontSize = (_fontSize + delta).clamp(18, 44));
    _s.setQuranFontSize(_fontSize);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final first = data.versesOfPage(_page).first;
    final mark = widget.onMarkRead;
    return Scaffold(
      appBar: AppBar(
        title: Text('سورة ${data.sura(first.sura).name}'),
        actions: [
          IconButton(
            tooltip: 'روح لصفحة',
            icon: const Icon(Icons.find_in_page_outlined),
            onPressed: _goTo,
          ),
          IconButton(
            tooltip: 'تصغير الخط',
            icon: const Icon(Icons.text_decrease),
            onPressed: () => _setFont(-2),
          ),
          IconButton(
            tooltip: 'تكبير الخط',
            icon: const Icon(Icons.text_increase),
            onPressed: () => _setFont(2),
          ),
        ],
      ),
      bottomNavigationBar: mark == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: FilledButton.icon(
                  icon: const Icon(Icons.check),
                  label: Text(widget.markLabel?.call(_page) ??
                      'قريت لحد صفحة ${toArabicDigits(_page)}'),
                  onPressed: () async {
                    await mark(_page);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(
                        content: Text('اتسجّل لحد صفحة ${toArabicDigits(_page)}'),
                      ));
                  },
                ),
              ),
            ),
      body: PageView.builder(
        controller: _controller,
        itemCount: data.pageCount,
        onPageChanged: _onPage,
        itemBuilder: (context, i) => _MushafPage(
          data: data,
          page: i + 1,
          fontSize: _fontSize,
        ),
      ),
    );
  }
}

class _MushafPage extends StatefulWidget {
  const _MushafPage({required this.data, required this.page, required this.fontSize});
  final QuranData data;
  final int page;
  final double fontSize;

  @override
  State<_MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends State<_MushafPage> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  TapGestureRecognizer _tapFor(QuranPosition p) {
    final r = TapGestureRecognizer()
      ..onTap = () => showTafsirSheet(
            context,
            suraName: widget.data.sura(p.sura).name,
            sura: p.sura,
            aya: p.aya,
            ayaText: widget.data.displayVerse(p.sura, p.aya),
          );
    _recognizers.add(r);
    return r;
  }

  @override
  Widget build(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();

    final theme = Theme.of(context);
    final data = widget.data;
    final verses = data.versesOfPage(widget.page);
    final quranStyle = TextStyle(
      fontFamily: AppFonts.quran,
      fontSize: widget.fontSize,
      height: 2.0,
      color: theme.colorScheme.onSurface,
    );

    // كل مجموعة آيات من نفس السورة بتتعرض مع بعض، وقبلها عنوان لو السورة بتبدأ هنا.
    final blocks = <Widget>[];
    var spans = <InlineSpan>[];
    void flush() {
      if (spans.isEmpty) return;
      blocks.add(Text.rich(
        TextSpan(children: spans),
        textAlign: TextAlign.justify,
        style: quranStyle,
      ));
      spans = [];
    }

    for (final p in verses) {
      if (p.aya == 1) {
        flush();
        blocks.add(_SuraBanner(name: data.sura(p.sura).name));
        if (data.showsBasmalaHeader(p.sura)) {
          blocks.add(Text(
            data.basmala,
            textAlign: TextAlign.center,
            style: quranStyle.copyWith(color: theme.colorScheme.primary),
          ));
        }
      }
      spans.add(TextSpan(
        text: '${data.displayVerse(p.sura, p.aya)} ',
        recognizer: _tapFor(p),
      ));
      spans.add(TextSpan(
        text: '﴿${toArabicDigits(p.aya)}﴾ ',
        style: TextStyle(color: theme.colorScheme.secondary),
      ));
    }
    flush();

    final juz = data.juzOf(verses.first);
    return SingleChildScrollView(
      padding: readableInsets(
        context,
        const EdgeInsets.fromLTRB(16, 8, 16, 24),
        maxWidth: kQuranWidth,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('الجزء ${toArabicDigits(juz)}', style: theme.textTheme.bodySmall),
              Text(
                'سورة ${data.sura(verses.first.sura).name}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          const Divider(),
          ...blocks,
          const SizedBox(height: 12),
          Center(
            child: Text(
              toArabicDigits(widget.page),
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.secondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SuraBanner extends StatelessWidget {
  const _SuraBanner({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gold, width: 1.2),
      ),
      child: Text(
        'سورة $name',
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontFamily: AppFonts.scripture,
          color: AppColors.gold,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
