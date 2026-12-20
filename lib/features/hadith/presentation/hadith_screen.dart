import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/theme/app_theme.dart';
import '../../quran/domain/quran_models.dart';
import '../data/hadith_repository.dart';
import 'explained_hadith_screen.dart';
import '../../../core/i18n/tr.dart';

/// الأحاديث: الأربعين النووية والأربعين القدسية، وأحاديث بشرحها.
class HadithScreen extends StatelessWidget {
  const HadithScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: HadithBook.values.length + 1,
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr('الأحاديث')),
          bottom: TabBar(
            tabs: [
              for (final b in HadithBook.values) Tab(text: b.title),
              Tab(text: tr('بشرحها')),
            ],
          ),
        ),
        body: Directionality(textDirection: TextDirection.rtl, child: TabBarView(
          children: [
            for (final b in HadithBook.values) _BookTab(book: b),
            const ExplainedHadithTab(),
          ],
        )),
      ),
    );
  }
}

class _BookTab extends StatefulWidget {
  const _BookTab({required this.book});
  final HadithBook book;

  @override
  State<_BookTab> createState() => _BookTabState();
}

class _BookTabState extends State<_BookTab> with AutomaticKeepAliveClientMixin {
  late final Future<List<Hadith>> _future = HadithRepository.load(widget.book);
  String _query = '';

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    return FutureBuilder<List<Hadith>>(
      future: _future,
      builder: (context, snap) {
        final all = snap.data;
        if (all == null) return const Center(child: CircularProgressIndicator());
        final q = normalizeArabic(_query.trim());
        final list = q.isEmpty
            ? all
            : [for (final h in all) if (normalizeArabic(h.text).contains(q)) h];
        return ListView(
          padding: readableInsets(context, const EdgeInsets.all(16)),
          children: [
            Text(widget.book.subtitle, style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            TextField(
              decoration: InputDecoration(
                hintText: tr('دوّر في الأحاديث'),
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            for (final h in list)
              Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.green,
                    child: Text(
                      toArabicDigits(h.number),
                      style: const TextStyle(color: AppColors.gold),
                    ),
                  ),
                  title: Text(
                    h.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: AppFonts.scripture, fontSize: 17),
                  ),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => HadithDetailScreen(book: widget.book, hadith: h),
                  )),
                ),
              ),
            if (list.isEmpty)
              Padding(
                padding: EdgeInsets.all(24),
                child: Text(tr('مفيش حديث فيه الكلمة دي'), textAlign: TextAlign.center),
              ),
            const SizedBox(height: 8),
            Text(
              tr('النص والتخريج زي ما هم في الكتاب، عن مشروع hadith-api المفتوح. درجة كل حديث وتخريجه مكتوبين في آخره.'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        );
      },
    );
  }
}

class HadithDetailScreen extends StatelessWidget {
  const HadithDetailScreen({super.key, required this.book, required this.hadith});
  final HadithBook book;
  final Hadith hadith;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${book.title} — ${toArabicDigits(hadith.number)}'),
        actions: [
          IconButton(
            tooltip: tr('نسخ الحديث'),
            icon: const Icon(Icons.copy),
            onPressed: () {
              Clipboard.setData(ClipboardData(
                text: trf('{0}\n[{1}، {2}]', [hadith.text, book.title, hadith.number]),
              ));
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(tr('اتنسخ الحديث'))));
            },
          ),
        ],
      ),
      body: Directionality(textDirection: TextDirection.rtl, child: SingleChildScrollView(
        padding: readableInsets(context, const EdgeInsets.all(20)),
        child: SelectableText(
          hadith.text,
          textAlign: TextAlign.justify,
          style: const TextStyle(fontFamily: AppFonts.scripture, fontSize: 21, height: 2),
        ),
      )),
    );
  }
}
