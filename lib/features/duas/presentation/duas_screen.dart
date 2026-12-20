import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/theme/app_theme.dart';
import '../../quran/domain/quran_models.dart';
import '../data/duas_repository.dart';
import 'names_screen.dart';
import '../../../core/i18n/tr.dart';

/// الأدعية: "حصن المسلم" كامل مقسّم أقسام، وأسماء الله الحسنى.
class DuasScreen extends StatefulWidget {
  const DuasScreen({super.key});

  @override
  State<DuasScreen> createState() => _DuasScreenState();
}

class _DuasScreenState extends State<DuasScreen> {
  final _future = DuasRepository.duas();
  String _query = '';

  void _open(DuaChapter ch) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => DuaChapterScreen(chapter: ch)),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('الأدعية'))),
      body: Directionality(textDirection: TextDirection.rtl, child: FutureBuilder<List<DuaCategory>>(
        future: _future,
        builder: (context, snap) {
          final cats = snap.data;
          if (cats == null) return const Center(child: CircularProgressIndicator());
          final q = normalizeArabic(_query.trim());
          return ListView(
            padding: readableInsets(context, const EdgeInsets.all(16)),
            children: [
              Card(
                color: AppColors.green,
                child: ListTile(
                  leading: const Icon(Icons.auto_awesome, color: AppColors.gold),
                  title: Text(
                    tr('أسماء الله الحسنى'),
                    style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700),
                  ),
                  trailing: const Icon(Icons.chevron_right, color: AppColors.gold),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const NamesScreen()),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                decoration: InputDecoration(
                  hintText: tr('دوّر على دعاء (زي: السفر، المطر، الكرب)'),
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 8),
              if (q.isNotEmpty)
                for (final c in cats)
                  for (final ch in c.chapters)
                    if (normalizeArabic(ch.title).contains(q) ||
                        ch.items.any((i) => normalizeArabic(i.text).contains(q)))
                      ListTile(
                        title: Text(ch.title),
                        subtitle: Text(c.title),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _open(ch),
                      )
                    else
                      const SizedBox.shrink()
              else
                for (final c in cats)
                  Card(
                    child: ExpansionTile(
                      title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(trf('{0} باب', [toArabicDigits(c.chapters.length)])),
                      children: [
                        for (final ch in c.chapters)
                          ListTile(
                            title: Text(ch.title),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _open(ch),
                          ),
                      ],
                    ),
                  ),
              const SizedBox(height: 8),
              Text(
                tr('من كتاب "حصن المسلم" للشيخ سعيد بن علي بن وهف القحطاني رحمه الله. أذكار الصباح والمساء والنوم وبعد الصلاة في قسم الأذكار.'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          );
        },
      )),
    );
  }
}

class DuaChapterScreen extends StatelessWidget {
  const DuaChapterScreen({super.key, required this.chapter});
  final DuaChapter chapter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(chapter.title)),
      body: Directionality(textDirection: TextDirection.rtl, child: ListView(
        padding: readableInsets(context, const EdgeInsets.all(16)),
        children: [
          for (final d in chapter.items)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SelectableText(
                      d.text,
                      textAlign: TextAlign.justify,
                      style: const TextStyle(fontFamily: AppFonts.scripture, fontSize: 20, height: 1.9),
                    ),
                    if (d.source.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(d.source, style: theme.textTheme.bodySmall),
                    ],
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: IconButton(
                        tooltip: tr('نسخ'),
                        icon: const Icon(Icons.copy, size: 20),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: d.text));
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(SnackBar(content: Text(tr('اتنسخ الدعاء'))));
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      )),
    );
  }
}
