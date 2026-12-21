import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/tr.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/time_format.dart';
import '../../quran/data/quran_repository.dart';
import '../../quran/domain/quran_models.dart';
import '../data/quran_player.dart';
import 'player_bar.dart' show showSleepPicker;

/// شاشة التلاوة: الشيخ والسورة ونص الآية اللي بتتقري، وكل التحكم.
class NowPlayingScreen extends StatelessWidget {
  const NowPlayingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = QuranPlayer.instance;
    return Scaffold(
      appBar: AppBar(title: Text(tr('التلاوة'))),
      body: ListenableBuilder(
        listenable: p,
        builder: (context, _) {
          if (!p.hasSession) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  tr('مفيش تلاوة شغالة دلوقتي. اختار شيخ وسورة من "الاستماع".'),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight - 28),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _Header(p: p),
                      const SizedBox(height: 16),
                      _AyahText(sura: p.sura!, aya: p.currentAya),
                      const SizedBox(height: 16),
                      Column(
                        children: [
                          _Progress(p: p),
                          const SizedBox(height: 8),
                          _Controls(p: p),
                          const SizedBox(height: 12),
                          _Extras(p: p),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.p});
  final QuranPlayer p;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final aya = p.currentAya;
    final count = p.ayaCount;
    return Column(
      children: [
        Container(
          width: 96,
          height: 96,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.green,
          ),
          child: Center(child: _Equalizer(playing: p.isPlaying)),
        ),
        const SizedBox(height: 14),
        Text(
          trf('سورة {0}', [p.suraName ?? '']),
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          p.reciterName ?? '',
          style: theme.textTheme.titleMedium?.copyWith(color: AppColors.gold),
          textAlign: TextAlign.center,
        ),
        if (aya != null) ...[
          const SizedBox(height: 4),
          Text(
            count == null
                ? trf('آية {0}', [toArabicDigits(aya)])
                : trf('آية {0} من {1}', [
                    toArabicDigits(aya),
                    toArabicDigits(count),
                  ]),
            style: theme.textTheme.bodyMedium,
          ),
        ],
        if (p.queueTitle != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Chip(
              avatar: const Icon(Icons.queue_music, size: 18),
              label: Text(p.queueTitle!),
            ),
          ),
      ],
    );
  }
}

/// خطوط بتتحرك زي موجة الصوت طول ما التلاوة شغالة.
class _Equalizer extends StatefulWidget {
  const _Equalizer({required this.playing});
  final bool playing;

  @override
  State<_Equalizer> createState() => _EqualizerState();
}

class _EqualizerState extends State<_Equalizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void initState() {
    super.initState();
    if (widget.playing) _c.repeat();
  }

  @override
  void didUpdateWidget(covariant _Equalizer old) {
    super.didUpdateWidget(old);
    if (widget.playing && !_c.isAnimating) _c.repeat();
    if (!widget.playing && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const phases = [0.0, 0.35, 0.7, 0.15, 0.55];
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (final ph in phases)
            Container(
              width: 6,
              height: 12 + 30 * (widget.playing ? _wave(_c.value + ph) : 0.15),
              margin: const EdgeInsets.symmetric(horizontal: 2.5),
              decoration: BoxDecoration(
                color: AppColors.gold,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
        ],
      ),
    );
  }

  static double _wave(double t) {
    final x = (t % 1.0) * 2 - 1; // -1..1
    return 1 - x.abs();
  }
}

/// نص الآية اللي بتتقري، من نفس نص المصحف.
class _AyahText extends StatelessWidget {
  const _AyahText({required this.sura, required this.aya});
  final int sura;
  final int? aya;

  @override
  Widget build(BuildContext context) {
    final a = aya;
    if (a == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return FutureBuilder<QuranData>(
      future: QuranRepository.load(),
      builder: (context, snap) {
        final data = snap.data;
        if (data == null || a < 1 || a > data.sura(sura).ayaCount) {
          return const SizedBox(height: 80);
        }
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, 0.04),
                end: Offset.zero,
              ).animate(a),
              child: child,
            ),
          ),
          child: Container(
            key: ValueKey('$sura:$a'),
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.5,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              '${data.displayVerse(sura, a)} ﴿${quranDigits(a)}﴾',
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: const TextStyle(
                fontFamily: AppFonts.quran,
                fontSize: 24,
                height: 1.9,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// شريط مكان التشغيل جوه الآية، وتحته تقدّم السورة.
class _Progress extends StatelessWidget {
  const _Progress({required this.p});
  final QuranPlayer p;

  @override
  Widget build(BuildContext context) {
    final aya = p.currentAya;
    final count = p.ayaCount;
    return Column(
      children: [
        StreamBuilder<Duration>(
          stream: p.positionStream,
          builder: (context, snap) {
            final total = p.duration ?? Duration.zero;
            final pos = snap.data ?? Duration.zero;
            final max = total.inMilliseconds.toDouble();
            final value = max <= 0
                ? 0.0
                : pos.inMilliseconds.clamp(0, total.inMilliseconds).toDouble();
            return Column(
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Slider(
                    value: value,
                    max: max <= 0 ? 1 : max,
                    onChanged: max <= 0
                        ? null
                        : (v) => p.seek(Duration(milliseconds: v.round())),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _mmss(pos),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          _mmss(total),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        if (aya != null && count != null && count > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (aya / count).clamp(0.0, 1.0),
                minHeight: 4,
                color: AppColors.gold,
              ),
            ),
          ),
      ],
    );
  }
}

String _mmss(Duration d) {
  final m = d.inMinutes;
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

/// أزرار التشغيل. ترتيب أزرار الصوت ثابت (من الشمال لليمين) زي الإشعار
/// وأي مشغّل صوت، حتى في الواجهة العربي.
class _Controls extends StatelessWidget {
  const _Controls({required this.p});
  final QuranPlayer p;

  Future<void> _skipSura(BuildContext context, int step) async {
    final missing = await p.skipSura(step);
    if (missing != null && context.mounted) {
      final data = await QuranRepository.load();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            trf('سورة {0} مش متحمّلة بصوت {1}. نزّلها من صفحة الشيخ الأول.', [
              data.sura(missing).name,
              p.reciterName ?? '',
            ]),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton(
            tooltip: tr('السورة السابقة'),
            iconSize: 30,
            onPressed: p.canPreviousSura ? () => _skipSura(context, -1) : null,
            icon: const Icon(Icons.keyboard_double_arrow_left),
          ),
          IconButton(
            tooltip: tr('الآية السابقة'),
            iconSize: 34,
            onPressed: p.previous,
            icon: const Icon(Icons.skip_previous),
          ),
          IconButton.filled(
            tooltip: p.isPlaying ? tr('إيقاف مؤقت') : tr('تشغيل'),
            iconSize: 44,
            style: IconButton.styleFrom(
              backgroundColor: AppColors.gold,
              foregroundColor: AppColors.green,
              padding: const EdgeInsets.all(14),
            ),
            onPressed: p.toggle,
            icon: Icon(p.isPlaying ? Icons.pause : Icons.play_arrow),
          ),
          IconButton(
            tooltip: tr('الآية التالية'),
            iconSize: 34,
            onPressed: p.next,
            icon: const Icon(Icons.skip_next),
          ),
          IconButton(
            tooltip: tr('السورة التالية'),
            iconSize: 30,
            onPressed: p.canNextSura ? () => _skipSura(context, 1) : null,
            icon: const Icon(Icons.keyboard_double_arrow_right),
          ),
        ],
      ),
    );
  }
}

/// التكرار ومؤقّت النوم والإيقاف.
class _Extras extends StatelessWidget {
  const _Extras({required this.p});
  final QuranPlayer p;

  @override
  Widget build(BuildContext context) {
    final sleepOn = p.sleepMode != SleepMode.off;
    String? sleepText;
    if (p.sleepMode == SleepMode.suraEnd) sleepText = tr('هيقف آخر السورة');
    if (p.sleepMode == SleepMode.minutes && p.sleepAt != null) {
      sleepText = trf('هيقف الساعة {0}', [formatTime(p.sleepAt!)]);
    }
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            if (p.perAyah)
              FilterChip(
                avatar: const Icon(Icons.repeat_one, size: 18),
                label: Text(tr('تكرار الآية')),
                selected: p.repeatAya,
                onSelected: (_) => p.toggleRepeat(),
              ),
            if (!p.isHifz)
              FilterChip(
                avatar: const Icon(Icons.repeat, size: 18),
                label: Text(
                  p.queueTitle == null
                      ? tr('تكرار السورة')
                      : tr('تكرار القايمة'),
                ),
                selected: p.repeatAll,
                onSelected: (v) => p.setRepeatAll(v),
              ),
            FilterChip(
              avatar: const Icon(Icons.bedtime_outlined, size: 18),
              label: Text(tr('مؤقّت النوم')),
              selected: sleepOn,
              onSelected: (_) => unawaited(showSleepPicker(context, p)),
            ),
            ActionChip(
              avatar: const Icon(Icons.stop, size: 18),
              label: Text(tr('إيقاف')),
              onPressed: () async {
                await p.stop();
                if (context.mounted) Navigator.of(context).maybePop();
              },
            ),
          ],
        ),
        if (sleepText != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              sleepText,
              style: const TextStyle(color: AppColors.gold),
            ),
          ),
      ],
    );
  }
}
