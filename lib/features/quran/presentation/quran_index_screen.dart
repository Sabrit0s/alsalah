import 'package:material_ui/material_ui.dart';

import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../audio/presentation/downloads_screen.dart';
import '../data/quran_repository.dart';
import '../domain/quran_models.dart';
import '../../khatma/presentation/khatma_screen.dart';
import 'page_reader_screen.dart';
import 'quran_search_screen.dart';
import 'sura_reader_screen.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/i18n/tr.dart';

/// فهرس المصحف: السور / الأجزاء / العلامات.
class QuranIndexScreen extends StatelessWidget {
  const QuranIndexScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<QuranData>(
      future: QuranRepository.load(),
      builder: (context, snap) {
        final data = snap.data;
        return DefaultTabController(
          length: 3,
          child: Scaffold(
            appBar: AppBar(
              title: Text(tr('المصحف')),
              actions: [
                IconButton(
                  tooltip: tr('الختمة'),
                  icon: const Icon(Icons.flag_outlined),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const KhatmaScreen(),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: tr('التلاوات والتحميل'),
                  icon: const Icon(Icons.headphones_outlined),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const DownloadsScreen(),
                    ),
                  ),
                ),
                if (data != null)
                  IconButton(
                    tooltip: tr('بحث'),
                    icon: const Icon(Icons.search),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => QuranSearchScreen(data: data),
                      ),
                    ),
                  ),
              ],
              bottom: TabBar(
                tabs: [
                  Tab(text: tr('السور')),
                  Tab(text: tr('الأجزاء')),
                  Tab(text: tr('العلامات')),
                ],
              ),
            ),
            body: snap.hasError
                ? Center(child: Text(tr('حصل خطأ في تحميل المصحف')))
                : data == null
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 10, 16, 2),
                        child: ReadingModeSwitch(),
                      ),
                      Expanded(
                        child: TabBarView(
                          children: [
                            _SurasTab(data: data),
                            _JuzTab(data: data),
                            _BookmarksTab(data: data),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

void openReader(BuildContext context, QuranData data, QuranPosition p) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => readerFor(data, p)),
  );
}

/// شاشة القراية على حسب الطريقة اللي المستخدم مختارها.
Widget readerFor(QuranData data, QuranPosition p) =>
    SettingsService.instance.quranPageMode
        ? PageReaderScreen(data: data, initialPosition: p)
        : SuraReaderScreen(data: data, sura: p.sura, initialAya: p.aya);

/// اختيار طريقة القراية (فوق قايمة السور).
class ReadingModeSwitch extends StatelessWidget {
  const ReadingModeSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final s = SettingsService.instance;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => SizedBox(
        width: double.infinity,
        child: SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: true, label: Text(tr('صفحات المصحف'))),
            ButtonSegment(value: false, label: Text(tr('آيات متصلة'))),
          ],
          selected: {s.quranPageMode},
          onSelectionChanged: (v) => s.setQuranPageMode(v.first),
        ),
      ),
    );
  }
}

class _SurasTab extends StatelessWidget {
  const _SurasTab({required this.data});
  final QuranData data;

  @override
  Widget build(BuildContext context) {
    final s = SettingsService.instance;
    final lastSura = s.quranLastSura;
    final lastAya = s.quranLastAya;
    final theme = Theme.of(context);

    return ListView(
      padding: readableInsets(context, EdgeInsets.zero),
      children: [
        if (lastSura != null && lastAya != null)
          Card(
            margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            color: AppColors.green,
            child: ListTile(
              leading: const Icon(Icons.bookmark, color: AppColors.gold),
              title: Text(
                tr('متابعة القراءة'),
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                trf('سورة {0} — آية {1}', [data.sura(lastSura).name, toArabicDigits(lastAya)]),
                style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
              ),
              trailing: const Icon(Icons.chevron_right, color: Colors.white),
              onTap: () =>
                  openReader(context, data, QuranPosition(lastSura, lastAya)),
            ),
          ),
        for (final sura in data.suras)
          ListTile(
            leading: _NumberBadge(sura.index),
            title: Text(
              trf('سورة {0}', [sura.name]),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              trf('{0} • {1} آية', [sura.isMeccan ? tr('مكية') : tr('مدنية'), toArabicDigits(sura.ayaCount)]),
            ),
            onTap: () =>
                openReader(context, data, QuranPosition(sura.index, 1)),
          ),
      ],
    );
  }
}

class _JuzTab extends StatelessWidget {
  const _JuzTab({required this.data});
  final QuranData data;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: readableInsets(context, EdgeInsets.zero),
      itemCount: data.juzStarts.length,
      itemBuilder: (context, i) {
        final p = data.juzStarts[i];
        return ListTile(
          leading: _NumberBadge(i + 1),
          title: Text(trf('الجزء {0}', [toArabicDigits(i + 1)])),
          subtitle: Text(
            trf('يبدأ من سورة {0} — آية {1}', [data.sura(p.sura).name, toArabicDigits(p.aya)]),
          ),
          onTap: () => openReader(context, data, p),
        );
      },
    );
  }
}

class _BookmarksTab extends StatefulWidget {
  const _BookmarksTab({required this.data});
  final QuranData data;

  @override
  State<_BookmarksTab> createState() => _BookmarksTabState();
}

class _BookmarksTabState extends State<_BookmarksTab> {
  @override
  Widget build(BuildContext context) {
    final marks = SettingsService.instance.quranBookmarks
        .map(QuranPosition.tryParse)
        .whereType<QuranPosition>()
        .toList();
    if (marks.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            tr('مفيش علامات لسه.\nاضغط على أي آية وأنت بتقرأ عشان تحفظها هنا.'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView(
      padding: readableInsets(context, EdgeInsets.zero),
      children: [
        for (final p in marks)
          ListTile(
            leading: const Icon(Icons.bookmark, color: AppColors.gold),
            title: Text(
              trf('سورة {0} — آية {1}', [widget.data.sura(p.sura).name, toArabicDigits(p.aya)]),
            ),
            subtitle: Text(
              widget.data.displayVerse(p.sura, p.aya),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontFamily: AppFonts.quran),
            ),
            onTap: () async {
              openReader(context, widget.data, p);
            },
            trailing: IconButton(
              tooltip: tr('حذف'),
              icon: const Icon(Icons.close),
              onPressed: () async {
                await SettingsService.instance.toggleBookmark(p.sura, p.aya);
                setState(() {});
              },
            ),
          ),
      ],
    );
  }
}

class _NumberBadge extends StatelessWidget {
  const _NumberBadge(this.n);
  final int n;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.gold, width: 1.5),
      ),
      child: Text(
        toArabicDigits(n),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}
