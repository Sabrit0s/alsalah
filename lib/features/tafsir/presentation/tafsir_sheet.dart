import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../quran/domain/quran_models.dart';
import '../data/tafsir_repository.dart';
import '../../../core/i18n/tr.dart';

/// ورقة تفسير آية: نص الآية، والتفسير الميسر، والترجمة الإنجليزية.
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
      builder: (ctx, scroll) => FutureBuilder<List<String?>>(
        future: Future.wait([
          TafsirRepository.of(TafsirSource.muyassar, sura, aya),
          TafsirRepository.of(TafsirSource.sahih, sura, aya),
        ]),
        builder: (ctx, snap) {
          final theme = Theme.of(ctx);
          final v = snap.data;
          return ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              Text(
                trf('سورة {0} — آية {1}', [suraName, toArabicDigits(aya)]),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Text(
                '$ayaText ﴿${quranDigits(aya)}﴾',
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: AppFonts.quran, fontSize: 24, height: 2),
              ),
              const Divider(height: 32),
              if (v == null)
                const Center(child: CircularProgressIndicator())
              else ...[
                _Section(source: TafsirSource.muyassar, text: v[0]),
                const SizedBox(height: 20),
                _Section(source: TafsirSource.sahih, text: v[1], ltr: true),
              ],
            ],
          );
        },
      ),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.source, required this.text, this.ltr = false});
  final TafsirSource source;
  final String? text;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          source.title,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.secondary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Directionality(
          textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
          child: SelectableText(
            text ?? tr('مش موجود'),
            textAlign: ltr ? TextAlign.left : TextAlign.justify,
            style: TextStyle(fontSize: ltr ? 16 : 18, height: 1.8),
          ),
        ),
        const SizedBox(height: 4),
        Text(source.credit, style: theme.textTheme.bodySmall),
      ],
    );
  }
}
