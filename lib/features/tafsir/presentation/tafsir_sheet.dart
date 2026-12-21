import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/tr.dart';
import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../audio/domain/audio_models.dart' show formatMegabytes;
import '../../quran/domain/quran_models.dart';
import '../data/extra_tafsir.dart';
import '../data/tafsir_repository.dart';

/// ورقة تفسير آية: نص الآية، والتفسير اللي المستخدم اختاره، والترجمة الإنجليزية.
Future<void> showTafsirSheet(
  BuildContext context, {
  required String suraName,
  required int sura,
  required int aya,
  required String ayaText,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.95,
      builder: (ctx, scroll) => _TafsirBody(
        scroll: scroll,
        suraName: suraName,
        sura: sura,
        aya: aya,
        ayaText: ayaText,
      ),
    ),
  );
}

class _TafsirBody extends StatefulWidget {
  const _TafsirBody({
    required this.scroll,
    required this.suraName,
    required this.sura,
    required this.aya,
    required this.ayaText,
  });

  final ScrollController scroll;
  final String suraName;
  final int sura;
  final int aya;
  final String ayaText;

  @override
  State<_TafsirBody> createState() => _TafsirBodyState();
}

class _TafsirBodyState extends State<_TafsirBody> {
  final _s = SettingsService.instance;
  List<ExtraTafsir> _extras = const [];
  late String _id = _s.tafsirId;
  String? _muyassar;
  String? _sahih;
  TafsirText? _extraText;
  bool? _downloaded;
  double? _progress;
  String? _error;
  CancelToken? _cancel;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _cancel?.cancel();
    super.dispose();
  }

  Future<void> _init() async {
    final extras = await ExtraTafsirRepository.list();
    final m = await TafsirRepository.of(TafsirSource.muyassar, widget.sura, widget.aya);
    final e = await TafsirRepository.of(TafsirSource.sahih, widget.sura, widget.aya);
    if (!mounted) return;
    setState(() {
      _extras = extras;
      _muyassar = m ?? tr('مش موجود');
      _sahih = e ?? tr('مش موجود');
      if (_id != 'muyassar' && !extras.any((x) => x.id == _id)) _id = 'muyassar';
    });
    await _select(_id);
  }

  ExtraTafsir? get _extra => _extras.where((x) => x.id == _id).firstOrNull;

  Future<void> _select(String id) async {
    setState(() {
      _id = id;
      _extraText = null;
      _downloaded = null;
      _error = null;
    });
    await _s.setTafsirId(id);
    if (id == 'muyassar') return;
    final ok = await ExtraTafsirRepository.isDownloaded(id);
    if (!mounted || _id != id) return;
    setState(() => _downloaded = ok);
    if (ok) await _loadText(id);
  }

  Future<void> _loadText(String id) async {
    try {
      final t = await ExtraTafsirRepository.of(id, widget.sura, widget.aya);
      if (!mounted || _id != id) return;
      setState(() => _extraText = t ?? TafsirText(tr('مش موجود')));
    } catch (_) {
      // الملف اتلف: نمسحه ونطلب تحميله تاني.
      await ExtraTafsirRepository.delete(id);
      if (mounted && _id == id) setState(() => _downloaded = false);
    }
  }

  Future<void> _download(ExtraTafsir t) async {
    final cancel = _cancel = CancelToken();
    setState(() {
      _progress = 0;
      _error = null;
    });
    try {
      await ExtraTafsirRepository.download(
        t,
        cancel: cancel,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p.clamp(0, 1));
        },
      );
      if (!mounted) return;
      setState(() {
        _progress = null;
        _downloaded = true;
      });
      await _loadText(t.id);
    } catch (e) {
      if (!mounted || cancel.isCancelled) return;
      setState(() {
        _progress = null;
        _error = tr('التحميل وقف. اتأكد من الإنترنت وجرّب تاني.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final extra = _extra;
    return ListView(
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Text(
          trf('سورة {0} — آية {1}', [widget.suraName, toArabicDigits(widget.aya)]),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        Text(
          '${widget.ayaText} ﴿${quranDigits(widget.aya)}﴾',
          textAlign: TextAlign.center,
          style: const TextStyle(fontFamily: AppFonts.quran, fontSize: 24, height: 2),
        ),
        const Divider(height: 28),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (id, title) in [
                ('muyassar', TafsirSource.muyassar.title),
                for (final x in _extras) (x.id, tr(x.title)),
              ])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    label: Text(title),
                    selected: _id == id,
                    onSelected: (_) => _select(id),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_id == 'muyassar')
          _Section(
            title: TafsirSource.muyassar.title,
            text: _muyassar,
            credit: TafsirSource.muyassar.credit,
          )
        else if (extra != null)
          if (_downloaded == false)
            _DownloadCard(
              tafsir: extra,
              progress: _progress,
              error: _error,
              onDownload: () => _download(extra),
            )
          else
            _Section(
              title: tr(extra.title),
              text: _extraText?.text,
              note: _extraText?.withAya == null
                  ? null
                  : trf('التفسير ده بيشرح الآية دي مع الآيات اللي من آية {0}.', [toArabicDigits(_extraText!.withAya!)]),
              credit: extra.credit,
            ),
        const SizedBox(height: 20),
        _Section(
          title: TafsirSource.sahih.title,
          text: _sahih,
          credit: TafsirSource.sahih.credit,
          ltr: true,
        ),
      ],
    );
  }
}

class _DownloadCard extends StatelessWidget {
  const _DownloadCard({
    required this.tafsir,
    required this.progress,
    required this.error,
    required this.onDownload,
  });

  final ExtraTafsir tafsir;
  final double? progress;
  final String? error;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              trf('{0} بيتحمّل مرة واحدة ({1})، وبعدها يشتغل من غير إنترنت.', [tr(tafsir.title), formatMegabytes(tafsir.bytes)]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            if (p != null)
              LinearProgressIndicator(value: p, color: AppColors.gold, minHeight: 6)
            else
              FilledButton.icon(
                onPressed: onDownload,
                icon: const Icon(Icons.download),
                label: Text(tr('تحميل التفسير')),
              ),
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(error!, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.text,
    required this.credit,
    this.note,
    this.ltr = false,
  });
  final String title;
  final String? text;
  final String credit;
  final String? note;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.secondary,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (note != null) ...[
          const SizedBox(height: 4),
          Text(note!, style: theme.textTheme.bodySmall),
        ],
        const SizedBox(height: 6),
        if (text == null)
          const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
        else
          Directionality(
            textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
            child: SelectableText(
              text!,
              textAlign: ltr ? TextAlign.left : TextAlign.justify,
              style: TextStyle(fontSize: ltr ? 16 : 18, height: 1.8),
            ),
          ),
        const SizedBox(height: 4),
        Text(credit, style: theme.textTheme.bodySmall),
      ],
    );
  }
}
