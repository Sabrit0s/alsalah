import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/theme/app_theme.dart';
import '../../quran/domain/quran_models.dart';
import '../data/explained_hadith_repository.dart';
import '../../../core/i18n/tr.dart';

String get kHadeethEncCredit =>
    tr('الحديث وشرحه من موسوعة الأحاديث النبوية المترجمة (HadeethEnc.com)، زي ما هم من غير تعديل.');

/// قايمة الأحاديث المشروحة، مع بحث.
class ExplainedHadithTab extends StatefulWidget {
  const ExplainedHadithTab({super.key});

  @override
  State<ExplainedHadithTab> createState() => _ExplainedHadithTabState();
}

class _ExplainedHadithTabState extends State<ExplainedHadithTab>
    with AutomaticKeepAliveClientMixin {
  final _future = ExplainedHadithRepository.load();
  String _query = '';

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    return FutureBuilder<ExplainedHadithBook>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Text(tr('الأحاديث المشروحة مش موجودة في النسخة دي.')));
        }
        final book = snap.data;
        if (book == null) return const Center(child: CircularProgressIndicator());
        final q = normalizeArabic(_query.trim());
        final list = q.isEmpty
            ? book.hadiths
            : [
                for (final h in book.hadiths)
                  if (normalizeArabic('${h.title} ${h.text}').contains(q)) h,
              ];
        return ListView.builder(
          padding: readableInsets(context, const EdgeInsets.all(16)),
          itemCount: list.length + 2,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  children: [
                    Text(
                      trf('{0} حديث، كل واحد معاه شرحه ودرجته.', [toArabicDigits(book.hadiths.length)]),
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      decoration: InputDecoration(
                        hintText: tr('دوّر في الأحاديث'),
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ],
                ),
              );
            }
            if (i == list.length + 1) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  list.isEmpty ? tr('مفيش حديث فيه الكلمة دي') : kHadeethEncCredit,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              );
            }
            final h = list[i - 1];
            return Card(
              child: ListTile(
                title: Text(
                  h.title.isEmpty ? h.text : h.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: AppFonts.scripture, fontSize: 17),
                ),
                subtitle: h.grade.isEmpty ? null : Text(h.grade),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => ExplainedHadithScreen(hadith: h),
                )),
              ),
            );
          },
        );
      },
    );
  }
}

/// بيفتح حديث برقمه (من الإشعار).
class ExplainedHadithById extends StatelessWidget {
  const ExplainedHadithById({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ExplainedHadithBook>(
      future: ExplainedHadithRepository.load(),
      builder: (context, snap) {
        final h = snap.data?.byId(id);
        if (h != null) return ExplainedHadithScreen(hadith: h);
        return Scaffold(
          appBar: AppBar(title: Text(tr('حديث'))),
          body: Directionality(textDirection: TextDirection.rtl, child: Center(
            child: snap.connectionState == ConnectionState.done
                ? Text(tr('الحديث ده مش موجود في النسخة دي.'))
                : const CircularProgressIndicator(),
          )),
        );
      },
    );
  }
}

/// الحديث وشرحه ودرجته وفوايده.
class ExplainedHadithScreen extends StatelessWidget {
  const ExplainedHadithScreen({super.key, required this.hadith});
  final ExplainedHadith hadith;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final h = hadith;
    Widget heading(String t) => Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 8),
          child: Text(t, style: theme.textTheme.titleMedium?.copyWith(color: AppColors.gold)),
        );
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('حديث وشرحه')),
        actions: [
          IconButton(
            tooltip: tr('نسخ الحديث'),
            icon: const Icon(Icons.copy),
            onPressed: () {
              Clipboard.setData(ClipboardData(
                text: [
                  h.text,
                  if (h.attribution.isNotEmpty) '[${h.attribution}]',
                  if (h.grade.isNotEmpty) trf('الدرجة: {0}', [h.grade]),
                ].join('\n'),
              ));
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(tr('اتنسخ الحديث'))));
            },
          ),
        ],
      ),
      body: Directionality(textDirection: TextDirection.rtl, child: SelectionArea(
        child: ListView(
          padding: readableInsets(context, const EdgeInsets.all(20)),
          children: [
            Text(
              h.text,
              textAlign: TextAlign.justify,
              style: const TextStyle(fontFamily: AppFonts.scripture, fontSize: 21, height: 2),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (h.grade.isNotEmpty) Chip(label: Text(trf('الدرجة: {0}', [h.grade]))),
                if (h.attribution.isNotEmpty) Chip(label: Text(h.attribution)),
              ],
            ),
            if (h.explanation.isNotEmpty) ...[
              heading(tr('الشرح')),
              Text(h.explanation, textAlign: TextAlign.justify, style: const TextStyle(height: 1.8)),
            ],
            if (h.hints.isNotEmpty) ...[
              heading(tr('من فوائد الحديث')),
              for (final t in h.hints)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Icon(Icons.circle, size: 7, color: AppColors.gold),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(t, style: const TextStyle(height: 1.7))),
                    ],
                  ),
                ),
            ],
            if (h.reference.isNotEmpty) ...[
              heading(tr('المراجع')),
              Text(h.reference, style: theme.textTheme.bodySmall?.copyWith(height: 1.7)),
            ],
            const SizedBox(height: 24),
            Text(kHadeethEncCredit, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
          ],
        ),
      )),
    );
  }
}
