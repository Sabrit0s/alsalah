import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../data/quran_repository.dart';
import '../domain/quran_models.dart';
import 'quran_index_screen.dart' show openReader;
import '../../../core/layout/responsive.dart';
import '../../../core/i18n/tr.dart';

/// البحث في القرآن (بدون تشكيل).
class QuranSearchScreen extends StatefulWidget {
  const QuranSearchScreen({super.key, required this.data});
  final QuranData data;

  @override
  State<QuranSearchScreen> createState() => _QuranSearchScreenState();
}

class _QuranSearchScreenState extends State<QuranSearchScreen> {
  List<QuranSearchHit> _hits = const [];
  String _query = '';

  void _search(String q) {
    setState(() {
      _query = q;
      _hits = widget.data.search(q);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: tr('اكتب كلمة من آية...'),
            border: InputBorder.none,
            filled: false,
          ),
          onSubmitted: _search,
          onChanged: (q) {
            if (q.trim().length >= 3) _search(q);
          },
        ),
      ),
      body: _query.trim().length < 2
          ? Center(child: Text(tr('اكتب كلمتين على الأقل من الآية')))
          : _hits.isEmpty
          ? Center(child: Text(tr('مفيش نتايج')))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    _hits.length >= 200
                        ? tr('أكتر من ٢٠٠ نتيجة — حدد البحث أكتر')
                        : trf('{0} نتيجة', [toArabicDigits(_hits.length)]),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: readableInsets(context, EdgeInsets.zero),
                    itemCount: _hits.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final h = _hits[i];
                      return ListTile(
                        title: Text(
                          h.text,
                          style: const TextStyle(
                            fontFamily: AppFonts.quran,
                            fontSize: 19,
                            height: 1.8,
                          ),
                        ),
                        subtitle: Text(
                          trf('سورة {0} — آية {1}', [widget.data.sura(h.position.sura).name, toArabicDigits(h.position.aya)]),
                        ),
                        onTap: () =>
                            openReader(context, widget.data, h.position),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
