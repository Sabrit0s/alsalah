import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/layout/responsive.dart';

/// السبحة الإلكترونية.
class TasbihScreen extends StatefulWidget {
  const TasbihScreen({super.key});

  static const List<String> phrases = [
    'سُبْحَانَ اللَّهِ',
    'الْحَمْدُ لِلَّهِ',
    'اللَّهُ أَكْبَرُ',
    'لَا إِلَهَ إِلَّا اللَّهُ',
    'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
    'أَسْتَغْفِرُ اللَّهَ',
    'اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ',
    'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
  ];

  static const List<int> targets = [33, 100, 1000, 0];

  @override
  State<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends State<TasbihScreen> {
  SettingsService get _s => SettingsService.instance;

  int _count = 0;
  late int _phrase = _s.tasbihPhrase.clamp(0, TasbihScreen.phrases.length - 1);
  late int _target = _s.tasbihTarget;
  late int _total = _s.tasbihTotal;

  void _tap() {
    setState(() {
      _count++;
      _total++;
    });
    _s.setTasbihTotal(_total);
    if (_target > 0 && _count % _target == 0) {
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('أتممت $_target 🤍'),
            duration: const Duration(seconds: 1),
          ),
        );
    } else {
      HapticFeedback.selectionClick();
    }
  }

  void _reset() => setState(() => _count = 0);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress =
        _target > 0 ? (_count % _target) / _target : 0.0;
    final rounds = _target > 0 ? _count ~/ _target : 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('السبحة'),
        actions: [
          IconButton(
            tooltip: 'تصفير',
            icon: const Icon(Icons.refresh),
            onPressed: _reset,
          ),
        ],
      ),
      body: SafeArea(
        child: ReadableWidth(
          child: Column(
          children: [
            SizedBox(
              height: 52,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: TasbihScreen.phrases.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) => ChoiceChip(
                  label: Text(TasbihScreen.phrases[i]),
                  selected: _phrase == i,
                  onSelected: (_) {
                    setState(() {
                      _phrase = i;
                      _count = 0;
                    });
                    _s.setTasbihPhrase(i);
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final t in TasbihScreen.targets)
                  ChoiceChip(
                    label: Text(t == 0 ? 'بدون هدف' : '$t'),
                    selected: _target == t,
                    onSelected: (_) {
                      setState(() => _target = t);
                      _s.setTasbihTarget(t);
                    },
                  ),
              ],
            ),
            const Spacer(),
            Text(
              TasbihScreen.phrases[_phrase],
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppFonts.scripture,
                fontSize: 30,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 28),
            GestureDetector(
              onTap: _tap,
              child: SizedBox(
                width: 240,
                height: 240,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: _target > 0 ? progress : null,
                        strokeWidth: 10,
                        color: AppColors.gold,
                        backgroundColor:
                            theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
                      ),
                    ),
                    Container(
                      width: 200,
                      height: 200,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [AppColors.green, AppColors.greenLight],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$_count',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 56,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_target > 0 && rounds > 0)
              Text('عدد الدورات: $rounds', style: theme.textTheme.titleMedium),
            const Spacer(),
            Text(
              'إجمالي تسبيحك: $_total',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'اضغط على الدائرة للتسبيح',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
          ],
        ),
        ),
      ),
    );
  }
}
