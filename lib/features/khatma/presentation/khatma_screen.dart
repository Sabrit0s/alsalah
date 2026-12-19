import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../quran/data/quran_repository.dart';
import '../../quran/domain/quran_models.dart';
import '../../quran/presentation/page_reader_screen.dart';
import '../domain/khatma_plan.dart';

/// الختمة والورد اليومي.
class KhatmaScreen extends StatefulWidget {
  const KhatmaScreen({super.key, this.today});

  /// للاختبارات.
  final DateTime? today;

  @override
  State<KhatmaScreen> createState() => _KhatmaScreenState();
}

class _KhatmaScreenState extends State<KhatmaScreen> {
  SettingsService get _s => SettingsService.instance;
  DateTime get _now => widget.today ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _s.addListener(_onSettings);
  }

  @override
  void dispose() {
    _s.removeListener(_onSettings);
    super.dispose();
  }

  void _onSettings() {
    if (mounted) setState(() {});
  }

  Future<void> _changed() => NotificationService.instance.rescheduleAll();

  Future<void> _start() async {
    final days = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('تختم في قد إيه؟', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
              for (final d in KhatmaPlan.options)
                ListTile(
                  title: Text(KhatmaPlan.label(d)),
                  subtitle: Text('حوالي ${(KhatmaPlan.totalPages / d).ceil()} صفحة في اليوم'),
                  trailing: d == 30 ? const Icon(Icons.star_outline) : null,
                  onTap: () => Navigator.pop(ctx, d),
                ),
            ],
          ),
        ),
      ),
    );
    if (days == null) return;
    await _s.startKhatma(days, today: _now);
    await _changed();
  }

  Future<void> _stop() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('توقف الختمة؟'),
        content: const Text('هيتمسح التقدم في الختمة دي، وتقدر تبدأ واحدة جديدة.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لأ')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('وقّفها')),
        ],
      ),
    );
    if (ok != true) return;
    await _s.stopKhatma();
    await _changed();
  }

  Future<void> _read(int fromPage) async {
    final data = await QuranRepository.load();
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PageReaderScreen(
        data: data,
        initialPage: fromPage,
        onMarkRead: (p) async {
          await _s.setKhatmaProgress(p);
          await _changed();
        },
      ),
    ));
  }

  Future<void> _markToday((int, int) wird) async {
    await _s.setKhatmaProgress(wird.$2);
    await _changed();
  }

  @override
  Widget build(BuildContext context) {
    final plan = _s.khatma;
    return Scaffold(
      appBar: AppBar(title: const Text('الختمة')),
      body: ListView(
        padding: readableInsets(context, const EdgeInsets.all(16)),
        children: plan == null ? _empty(context) : _active(context, plan),
      ),
    );
  }

  List<Widget> _empty(BuildContext context) {
    final theme = Theme.of(context);
    return [
      const SizedBox(height: 24),
      const Icon(Icons.flag_outlined, size: 64, color: AppColors.gold),
      const SizedBox(height: 12),
      Text(
        'اختار تختم القرآن في قد إيه، وكل يوم هيطلعلك وردك بالصفحات، '
        'ولو اتأخرت يوم بيتحسب في ورد اليوم اللي بعده.',
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyLarge,
      ),
      if (_s.khatmaCompleted > 0) ...[
        const SizedBox(height: 8),
        Text(
          'ختمت ${toArabicDigits(_s.khatmaCompleted)} مرة الحمد لله',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
      ],
      const SizedBox(height: 24),
      FilledButton.icon(
        icon: const Icon(Icons.play_arrow),
        label: const Text('ابدأ ختمة'),
        onPressed: _start,
      ),
    ];
  }

  List<Widget> _active(BuildContext context, KhatmaPlan plan) {
    final theme = Theme.of(context);
    final wird = plan.todayWird(_now);
    final behind = plan.behindBy(_now);
    final progress = plan.lastPage / KhatmaPlan.totalPages;

    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('ورد النهارده', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              if (plan.finished)
                Text('مبروك، ختمت القرآن الكريم 🎉', style: theme.textTheme.headlineSmall)
              else if (wird == null)
                Text('خلصت ورد النهارده، بارك الله فيك ✅', style: theme.textTheme.titleLarge)
              else ...[
                Text(
                  'من صفحة ${toArabicDigits(wird.$1)} لـ ${toArabicDigits(wird.$2)}',
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text('${toArabicDigits(wird.$2 - wird.$1 + 1)} صفحة'),
              ],
              const SizedBox(height: 12),
              if (!plan.finished)
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        icon: const Icon(Icons.menu_book_outlined),
                        label: const Text('اقرأ'),
                        onPressed: () => _read(wird?.$1 ?? (plan.lastPage + 1).clamp(1, 604)),
                      ),
                    ),
                    if (wird != null) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.check),
                          label: const Text('خلصته'),
                          onPressed: () => _markToday(wird),
                        ),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'قريت ${toArabicDigits(plan.lastPage)} من ${toArabicDigits(KhatmaPlan.totalPages)} صفحة',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: progress, minHeight: 8),
              const SizedBox(height: 8),
              Text(
                plan.finished
                    ? 'الختمة خلصت'
                    : behind > 0
                        ? 'متأخر ${toArabicDigits(behind)} صفحة عن الخطة'
                        : behind < 0
                            ? 'متقدم ${toArabicDigits(-behind)} صفحة عن الخطة'
                            : 'ماشي على الخطة بالظبط',
              ),
              Text(
                '${KhatmaPlan.label(plan.days)} • حوالي ${toArabicDigits(plan.pagesPerDay)} صفحة في اليوم',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      ListTile(
        leading: const Icon(Icons.notifications_outlined),
        title: const Text('تذكير بالورد'),
        trailing: DropdownButton<int>(
          value: _s.khatmaReminderHour,
          items: [
            const DropdownMenuItem(value: -1, child: Text('مقفول')),
            for (final h in [6, 8, 10, 13, 16, 18, 20, 21, 22])
              DropdownMenuItem(value: h, child: Text(_hourLabel(h))),
          ],
          onChanged: (v) async {
            if (v == null) return;
            await _s.setKhatmaReminderHour(v);
            await _changed();
          },
        ),
      ),
      const SizedBox(height: 8),
      if (plan.finished)
        FilledButton.icon(
          icon: const Icon(Icons.replay),
          label: const Text('ابدأ ختمة جديدة'),
          onPressed: _start,
        ),
      TextButton(onPressed: _stop, child: const Text('وقّف الختمة')),
    ];
  }

  static String _hourLabel(int h) {
    final h12 = h % 12 == 0 ? 12 : h % 12;
    final part = h < 12
        ? 'الصبح'
        : h < 15
            ? 'الضهر'
            : h < 18
                ? 'العصر'
                : 'بالليل';
    return '$h12 $part';
  }
}
