import 'package:material_ui/material_ui.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../audio/data/audio_repository.dart';
import '../../audio/data/download_manager.dart';
import '../../audio/data/quran_player.dart';
import '../../audio/presentation/player_bar.dart';
import '../../quran/data/quran_repository.dart';
import '../../quran/domain/quran_models.dart';
import '../../../core/i18n/tr.dart';

/// أدوات الحفظ: تكرار مقطع بالصوت، و"سمّع لنفسك" بإخفاء الآيات.
class HifzScreen extends StatefulWidget {
  const HifzScreen({super.key, this.sura = 1, this.fromAya = 1});

  final int sura;
  final int fromAya;

  @override
  State<HifzScreen> createState() => _HifzScreenState();
}

class _HifzScreenState extends State<HifzScreen> {
  QuranData? _data;
  late int _sura = widget.sura;
  late int _from = widget.fromAya;
  late int _to = widget.fromAya;
  int _verseRepeat = 3;
  int _rangeRepeat = 3;

  /// الآيات اللي اتكشفت في وضع التسميع.
  final Set<int> _revealed = {};
  bool _test = false;

  @override
  void initState() {
    super.initState();
    QuranRepository.load().then((d) {
      if (!mounted) return;
      setState(() {
        _data = d;
        _to = (_from + 4).clamp(_from, d.sura(_sura).ayaCount);
      });
    });
  }

  void _setSura(int s) {
    setState(() {
      _sura = s;
      _from = 1;
      _to = _data!.sura(s).ayaCount.clamp(1, 5);
      _revealed.clear();
    });
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _play() async {
    final data = _data!;
    final sura = data.sura(_sura);
    final reciter = await AudioRepository.reciter(SettingsService.instance.reciterId);
    if (reciter.perSurah) {
      // ملفات الشيخ ده سور كاملة، فمينفعش نكرر آية آية.
      _toast(trf('تلاوة {0} ملف واحد لكل سورة، فمينفعش تتكرر آية آية. اختار شيخ تاني من الاستماع للحفظ.', [reciter.name]));
      return;
    }
    final played = await QuranPlayer.instance.playRange(
      reciter: reciter,
      sura: _sura,
      suraName: sura.name,
      fromAya: _from,
      toAya: _to,
      verseRepeat: _verseRepeat,
      rangeRepeat: _rangeRepeat,
    );
    if (played > 0 || !mounted) return;
    // الآيات مش متحمّلة: نحمّل السورة بصوت الشيخ المختار.
    try {
      await DownloadManager.instance.downloadSura(
        reciter.id,
        _sura,
        sura.ayaCount,
        sura.name,
      );
      _toast(trf('بنحمّل سورة {0} بصوت {1}. اضغط تشغيل تاني لما تخلص.', [sura.name, reciter.name]));
    } on DownloadException catch (e) {
      _toast(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      appBar: AppBar(title: Text(tr('الحفظ'))),
      bottomNavigationBar: const PlayerBar(),
      body: Directionality(textDirection: TextDirection.rtl, child: data == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: readableInsets(context, const EdgeInsets.all(16)),
              children: [
                _picker(context, data),
                const SizedBox(height: 12),
                _repeatCard(context),
                const SizedBox(height: 12),
                _testCard(context, data),
              ],
            )),
    );
  }

  Widget _picker(BuildContext context, QuranData data) {
    final count = data.sura(_sura).ayaCount;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<int>(
              initialValue: _sura,
              isExpanded: true,
              decoration: InputDecoration(labelText: tr('السورة')),
              items: [
                for (final s in data.suras)
                  DropdownMenuItem(
                    value: s.index,
                    child: Text('${toArabicDigits(s.index)}. ${s.name}'),
                  ),
              ],
              onChanged: (v) {
                if (v != null) _setSura(v);
              },
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _NumberField(
                    label: tr('من آية'),
                    value: _from,
                    max: count,
                    onChanged: (v) => setState(() {
                      _from = v;
                      if (_to < v) _to = v;
                      _revealed.clear();
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _NumberField(
                    label: tr('لحد آية'),
                    value: _to,
                    max: count,
                    onChanged: (v) => setState(() {
                      _to = v < _from ? _from : v;
                      _revealed.clear();
                    }),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _repeatCard(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('التكرار بالصوت'), style: theme.textTheme.titleMedium),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('كل آية تتكرر')),
              trailing: DropdownButton<int>(
                value: _verseRepeat,
                items: [
                  for (final n in [1, 2, 3, 5, 7, 10])
                    DropdownMenuItem(value: n, child: Text(trf('{0} مرة', [n]))),
                ],
                onChanged: (v) => setState(() => _verseRepeat = v ?? 1),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('المقطع كله يتكرر')),
              trailing: DropdownButton<int>(
                value: _rangeRepeat,
                items: [
                  for (final n in [1, 2, 3, 5, 10])
                    DropdownMenuItem(value: n, child: Text(trf('{0} مرة', [n]))),
                  DropdownMenuItem(value: 0, child: Text(tr('من غير ما يقف'))),
                ],
                onChanged: (v) => setState(() => _rangeRepeat = v ?? 1),
              ),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.repeat),
              label: Text(tr('شغّل التكرار')),
              onPressed: _play,
            ),
          ],
        ),
      ),
    );
  }

  Widget _testCard(BuildContext context, QuranData data) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('سمّع لنفسك')),
              subtitle: Text(tr('الآيات بتستخبى، واضغط على أي آية عشان تشوفها')),
              value: _test,
              onChanged: (v) => setState(() {
                _test = v;
                _revealed.clear();
              }),
            ),
            for (var a = _from; a <= _to; a++)
              _HiddenAya(
                text: data.displayVerse(_sura, a),
                number: a,
                hidden: _test && !_revealed.contains(a),
                onTap: () => setState(() {
                  if (!_revealed.remove(a)) _revealed.add(a);
                }),
              ),
            if (_test)
              TextButton(
                onPressed: () => setState(() {
                  if (_revealed.length == _to - _from + 1) {
                    _revealed.clear();
                  } else {
                    _revealed.addAll([for (var a = _from; a <= _to; a++) a]);
                  }
                }),
                child: Text(
                  _revealed.length == _to - _from + 1 ? tr('خبّي الكل') : tr('اكشف الكل'),
                  style: theme.textTheme.labelLarge,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HiddenAya extends StatelessWidget {
  const _HiddenAya({
    required this.text,
    required this.number,
    required this.hidden,
    required this.onTap,
  });

  final String text;
  final int number;
  final bool hidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: hidden
            ? Row(
                children: [
                  Text('﴿${toArabicDigits(number)}﴾',
                      style: TextStyle(color: theme.colorScheme.secondary)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 22,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                ],
              )
            : Text(
                '$text ﴿${toArabicDigits(number)}﴾',
                textAlign: TextAlign.justify,
                style: const TextStyle(fontFamily: AppFonts.quran, fontSize: 22, height: 2),
              ),
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label),
      child: Row(
        children: [
          IconButton(
            tooltip: tr('أقل'),
            icon: const Icon(Icons.remove),
            onPressed: value > 1 ? () => onChanged(value - 1) : null,
          ),
          Expanded(child: Text(toArabicDigits(value), textAlign: TextAlign.center)),
          IconButton(
            tooltip: tr('أكتر'),
            icon: const Icon(Icons.add),
            onPressed: value < max ? () => onChanged(value + 1) : null,
          ),
        ],
      ),
    );
  }
}
