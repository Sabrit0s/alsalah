import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../data/adhkar_repository.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/i18n/tr.dart';

/// قراءة قسم من الأذكار: اضغط على الذكر عشان تعدّ، ولما يخلص بيتعلّم عليه.
class AdhkarReaderScreen extends StatefulWidget {
  const AdhkarReaderScreen({super.key, required this.section});

  final AdhkarSection section;

  @override
  State<AdhkarReaderScreen> createState() => _AdhkarReaderScreenState();
}

class _AdhkarReaderScreenState extends State<AdhkarReaderScreen> {
  late final Future<AdhkarCategory> _future =
      AdhkarRepository.load(widget.section);

  /// العدد المتبقي لكل ذكر.
  final Map<String, int> _remaining = {};
  double _fontSize = 22;

  int _left(Dhikr d) => _remaining[d.id] ?? d.count;

  void _tap(Dhikr d) {
    final left = _left(d);
    if (left <= 0) return;
    setState(() => _remaining[d.id] = left - 1);
    if (left - 1 == 0) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  void _reset() => setState(_remaining.clear);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.section.title),
        actions: [
          IconButton(
            tooltip: tr('تصغير الخط'),
            icon: const Icon(Icons.text_decrease),
            onPressed: () =>
                setState(() => _fontSize = (_fontSize - 2).clamp(16, 34)),
          ),
          IconButton(
            tooltip: tr('تكبير الخط'),
            icon: const Icon(Icons.text_increase),
            onPressed: () =>
                setState(() => _fontSize = (_fontSize + 2).clamp(16, 34)),
          ),
          IconButton(
            tooltip: tr('إعادة'),
            icon: const Icon(Icons.refresh),
            onPressed: _reset,
          ),
        ],
      ),
      body: Directionality(textDirection: TextDirection.rtl, child: FutureBuilder<AdhkarCategory>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text(tr('حصل خطأ في تحميل الأذكار')));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snap.data!.items;
          final done = items.where((d) => _left(d) == 0).length;
          final progress = items.isEmpty ? 0.0 : done / items.length;

          return Column(
            children: [
              LinearProgressIndicator(
                value: progress,
                minHeight: 5,
                color: AppColors.gold,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  done == items.length
                      ? tr('تقبّل الله منك 🤍')
                      : trf('خلصت {0} من {1}', [done, items.length]),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: readableInsets(
                    context,
                    const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  ),
                  itemCount: items.length,
                  itemBuilder: (context, i) => _DhikrCard(
                    dhikr: items[i],
                    left: _left(items[i]),
                    fontSize: _fontSize,
                    onTap: () => _tap(items[i]),
                  ),
                ),
              ),
            ],
          );
        },
      )),
    );
  }
}

class _DhikrCard extends StatelessWidget {
  const _DhikrCard({
    required this.dhikr,
    required this.left,
    required this.fontSize,
    required this.onTap,
  });

  final Dhikr dhikr;
  final int left;
  final double fontSize;
  final VoidCallback onTap;

  void _showSource(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: readableInsets(
            context,
            const EdgeInsets.fromLTRB(20, 0, 20, 24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (dhikr.virtue != null) ...[
                Text(tr('الفضل'), style: Theme.of(ctx).textTheme.titleMedium),
                const SizedBox(height: 6),
                Text(dhikr.virtue!, style: const TextStyle(height: 1.7)),
                const SizedBox(height: 16),
              ],
              Text(tr('المصدر'), style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(dhikr.source, style: const TextStyle(height: 1.7)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final finished = left == 0;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 250),
      opacity: finished ? 0.5 : 1,
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: finished
                ? theme.colorScheme.outlineVariant
                : AppColors.gold.withValues(alpha: 0.5),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  dhikr.text,
                  style: TextStyle(
                    fontFamily: AppFonts.scripture,
                    fontSize: fontSize,
                    height: 1.9,
                  ),
                ),
                if (dhikr.virtue != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    dhikr.virtue!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => _showSource(context),
                      icon: const Icon(Icons.menu_book_outlined, size: 18),
                      label: Text(tr('المصدر')),
                    ),
                    const Spacer(),
                    _Counter(left: left, total: dhikr.count),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({required this.left, required this.total});

  final int left;
  final int total;

  @override
  Widget build(BuildContext context) {
    final finished = left == 0;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: finished ? AppColors.green : AppColors.gold,
        borderRadius: BorderRadius.circular(20),
      ),
      child: finished
          ? const Icon(Icons.check, color: Colors.white, size: 20)
          : Text(
              total == 1 ? tr('مرة') : '$left / $total',
              style: const TextStyle(
                color: AppColors.green,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}
