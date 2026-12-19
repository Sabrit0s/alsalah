import 'package:material_ui/material_ui.dart';

import '../../fasting/presentation/fasting_screen.dart';

import '../../../core/utils/time_format.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/settings/settings_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../about/presentation/about_screen.dart';
import '../../audio/presentation/downloads_screen.dart';
import '../../hijri/domain/hijri_date.dart';
import '../../onboarding/presentation/location_picker.dart';
import '../../prayer_times/data/adhan_sounds.dart';
import '../../reminders/domain/ayah_reminder_plan.dart';
import '../../../core/layout/responsive.dart';
import '../../adhkar/domain/short_dhikr.dart';
import '../../reminders/domain/dhikr_reminder_plan.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  SettingsService get _s => SettingsService.instance;

  /// أي تغيير في الإعدادات يعيد جدولة الإشعارات.
  Future<void> _apply(Future<void> Function() change) async {
    await change();
    await NotificationService.instance.rescheduleAll();
    if (mounted) setState(() {});
  }

  Future<void> _editName() async {
    final ctrl = TextEditingController(text: _s.userName ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('الاسم'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 30,
          decoration: const InputDecoration(hintText: 'اكتب اسمك (اختياري)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (result != null) await _apply(() => _s.setUserName(result));
  }

  Future<void> _editLocation() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: LocationPicker(onSaved: () => Navigator.pop(ctx)),
      ),
    );
    await NotificationService.instance.rescheduleAll();
    if (mounted) setState(() {});
  }

  Future<void> _pickDhikrPhrases() async {
    final picked = await showModalBottomSheet<List<int>>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _DhikrPicker(initial: _s.dhikrPhrases),
    );
    if (picked != null && picked.isNotEmpty) {
      await _apply(() => _s.setDhikrPhrases(picked));
    }
  }

  String _clock(int minutes) =>
      formatTime(DateTime(2000, 1, 1, minutes ~/ 60, minutes % 60));

  /// بيغيّر معاد حديث موجود ([old]) أو بيضيف معاد جديد (null).
  Future<void> _editHadithTime(int? old) async {
    final start = old ?? 20 * 60;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: start ~/ 60, minute: start % 60),
    );
    if (t == null) return;
    final m = t.hour * 60 + t.minute;
    final next = [
      for (final x in _s.hadithTimes)
        if (x != old) x,
      m,
    ];
    await _apply(() => _s.setHadithTimes(next));
  }

  @override
  Widget build(BuildContext context) {
    final genderLabel = switch (_s.gender) {
      Gender.male => 'ذكر',
      Gender.female => 'أنثى',
      null => 'غير محدد',
    };

    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: readableInsets(context, EdgeInsets.zero),
        children: [
          const _Header('بياناتك'),
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('الاسم'),
            subtitle: Text(_s.userName ?? 'غير محدد'),
            onTap: _editName,
          ),
          ListTile(
            leading: const Icon(Icons.people_outline),
            title: const Text('النوع'),
            subtitle: Text(genderLabel),
            trailing: Wrap(
              spacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('ذكر'),
                  selected: _s.gender == Gender.male,
                  onSelected: (_) => _apply(() => _s.setGender(Gender.male)),
                ),
                ChoiceChip(
                  label: const Text('أنثى'),
                  selected: _s.gender == Gender.female,
                  onSelected: (_) => _apply(() => _s.setGender(Gender.female)),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.location_on_outlined),
            title: const Text('الموقع'),
            subtitle: Text(_s.cityName ?? 'غير محدد'),
            onTap: _editLocation,
          ),
          const _Header('الشكل'),
          ListTile(
            leading: const Icon(Icons.dark_mode_outlined),
            title: const Text('الوضع'),
            trailing: DropdownButton<String>(
              value: themeModeOptions.any((o) => o.$1 == _s.themeMode)
                  ? _s.themeMode
                  : 'system',
              items: [
                for (final (value, label) in themeModeOptions)
                  DropdownMenuItem(value: value, child: Text(label)),
              ],
              onChanged: (v) async {
                if (v == null) return;
                await _s.setThemeMode(v);
                if (mounted) setState(() {});
              },
            ),
          ),
          const _Header('التقويم الهجري'),
          ListTile(
            leading: const Icon(Icons.calendar_month_outlined),
            title: const Text('تظبيط التاريخ'),
            subtitle: Text(
              'النهارده: ${formatHijri(hijriFromGregorian(DateTime.now(), adjust: _s.hijriAdjust))}',
            ),
            trailing: DropdownButton<int>(
              value: _s.hijriAdjust,
              items: [
                for (var d = -kHijriAdjustRange; d <= kHijriAdjustRange; d++)
                  DropdownMenuItem(value: d, child: Text(hijriAdjustLabel(d))),
              ],
              onChanged: (v) async {
                if (v == null) return;
                await _s.setHijriAdjust(v);
                if (mounted) setState(() {});
              },
            ),
          ),
          const _Header('التلاوة'),
          ListTile(
            leading: const Icon(Icons.headphones_outlined),
            title: const Text('القارئ والتحميلات'),
            subtitle: const Text('اختار القارئ وحمّل التلاوات للاستماع بدون إنترنت'),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DownloadsScreen()),
            ),
          ),
          const _Header('التنبيهات'),
          SwitchListTile(
            secondary: const Icon(Icons.mosque_outlined),
            title: const Text('تنبيهات الأذان'),
            subtitle: Text('قبل الأذان بـ ${_s.preAdhanMinutes} دقايق وعند دخول الوقت'),
            value: _s.prayerAlerts,
            onChanged: (v) => _apply(() => _s.setPrayerAlerts(v)),
          ),
          if (_s.prayerAlerts)
            ListTile(
              leading: const SizedBox(width: 24),
              title: const Text('التنبيه قبل الأذان بـ'),
              trailing: DropdownButton<int>(
                value: _s.preAdhanMinutes,
                items: const [
                  DropdownMenuItem(value: 0, child: Text('بدون')),
                  DropdownMenuItem(value: 5, child: Text('5 دقايق')),
                  DropdownMenuItem(value: 10, child: Text('10 دقايق')),
                  DropdownMenuItem(value: 15, child: Text('15 دقيقة')),
                  DropdownMenuItem(value: 20, child: Text('20 دقيقة')),
                ],
                onChanged: (v) {
                  if (v != null) _apply(() => _s.setPreAdhanMinutes(v));
                },
              ),
            ),
          if (_s.prayerAlerts) _AdhanSoundTile(onChanged: _apply),
          SwitchListTile(
            secondary: const Icon(Icons.wb_sunny_outlined),
            title: const Text('أذكار الصباح'),
            subtitle: Text(_s.hasLocation
                ? 'بعد الفجر بنص ساعة'
                : 'الساعة $kMorningAdhkarHour الصبح (حدّد موقعك عشان تيجي بعد الفجر)'),
            value: _s.morningAdhkar,
            onChanged: (v) => _apply(() => _s.setMorningAdhkar(v)),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.nights_stay_outlined),
            title: const Text('أذكار المساء'),
            subtitle: Text(_s.hasLocation
                ? 'بعد العصر بنص ساعة'
                : 'الساعة ${kEveningAdhkarHour - 12} العصر (حدّد موقعك عشان تيجي بعد العصر)'),
            value: _s.eveningAdhkar,
            onChanged: (v) => _apply(() => _s.setEveningAdhkar(v)),
          ),
          ListTile(
            leading: const Icon(Icons.favorite_border),
            title: const Text('تذكير بالذكر'),
            subtitle: Text(
              _s.dhikrReminderMinutes == 0
                  ? 'سبحان الله، الله أكبر… كل فترة تختارها'
                  : 'من 9 الصبح لـ 9 بالليل',
            ),
            trailing: DropdownButton<int>(
              value: DhikrReminderPlan.options.contains(_s.dhikrReminderMinutes)
                  ? _s.dhikrReminderMinutes
                  : 0,
              items: [
                for (final m in DhikrReminderPlan.options)
                  DropdownMenuItem(
                    value: m,
                    child: Text(DhikrReminderPlan.label(m)),
                  ),
              ],
              onChanged: (v) {
                if (v != null) _apply(() => _s.setDhikrReminderMinutes(v));
              },
            ),
          ),
          if (_s.dhikrReminderMinutes > 0)
            ListTile(
              leading: const SizedBox(width: 24),
              title: const Text('الأذكار اللي تتبعتلك'),
              subtitle: Text(
                _s.dhikrPhrases.length == kShortDhikr.length
                    ? 'كلهم (${kShortDhikr.length})'
                    : '${_s.dhikrPhrases.length} من ${kShortDhikr.length}',
              ),
              trailing: const Icon(Icons.chevron_left),
              onTap: _pickDhikrPhrases,
            ),
          ListTile(
            leading: const Icon(Icons.auto_stories_outlined),
            title: const Text('تذكير بآية'),
            subtitle: Text(
              _s.ayahReminderMinutes == 0
                  ? 'آية من القرآن كل فترة تختارها'
                  : 'من ${AyahReminderPlan.dayStartHour} الصبح لـ '
                      '${AyahReminderPlan.dayEndHour - 12} بالليل',
            ),
            trailing: DropdownButton<int>(
              value: AyahReminderPlan.options.contains(_s.ayahReminderMinutes)
                  ? _s.ayahReminderMinutes
                  : 0,
              items: [
                for (final h in AyahReminderPlan.options)
                  DropdownMenuItem(
                    value: h,
                    child: Text(AyahReminderPlan.label(h)),
                  ),
              ],
              onChanged: (v) {
                if (v != null) _apply(() => _s.setAyahReminderMinutes(v));
              },
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.format_quote_outlined),
            title: const Text('حديث وشرحه'),
            subtitle: Text(
              _s.hadithReminder
                  ? 'كل يوم: ${_s.hadithTimes.map(_clock).join('، ')}'
                  : 'حديث في المواعيد اللي تختارها، والضغط عليه بيفتح الشرح',
            ),
            value: _s.hadithReminder,
            onChanged: (v) => _apply(() => _s.setHadithReminder(v)),
          ),
          if (_s.hadithReminder)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(72, 0, 16, 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final m in _s.hadithTimes)
                    InputChip(
                      label: Text(_clock(m)),
                      onPressed: () => _editHadithTime(m),
                      onDeleted: _s.hadithTimes.length > 1
                          ? () => _apply(() => _s.setHadithTimes(
                              [for (final x in _s.hadithTimes) if (x != m) x]))
                          : null,
                    ),
                  if (_s.hadithTimes.length < kMaxHadithTimes)
                    ActionChip(
                      avatar: const Icon(Icons.add, size: 18),
                      label: const Text('معاد تاني'),
                      onPressed: () => _editHadithTime(null),
                    ),
                ],
              ),
            ),
          ListTile(
            leading: const Icon(Icons.nights_stay_outlined),
            title: const Text('تذكير صيام التطوع'),
            subtitle: Text(_s.fastingReminder ? 'شغّال' : 'الاتنين والخميس، الأيام البيض، عرفة، عاشوراء'),
            trailing: const Icon(Icons.chevron_left),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const FastingScreen()),
              );
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.nightlight_outlined),
            title: const Text('تذكير السحور والفطار'),
            subtitle: const Text('في رمضان بس: قبل الفجر بـ 45 دقيقة، وقبل المغرب بـ 10'),
            value: _s.ramadanReminders,
            onChanged: (v) => _apply(() => _s.setRamadanReminders(v)),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.volunteer_activism_outlined),
            title: const Text('تذكير الجمعة بالدعاء'),
            subtitle: const Text('للمهندس صلاح سالم منصور ولجميع موتى المسلمين'),
            value: _s.fridayReminder,
            onChanged: (v) => _apply(() => _s.setFridayReminder(v)),
          ),
          ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: const Text('السماح بالإشعارات'),
            subtitle: const Text('لو الإشعارات مش بتوصل'),
            onTap: () async {
              await NotificationService.instance.requestPermissions();
              await NotificationService.instance.rescheduleAll();
            },
          ),
          ListTile(
            leading: const Icon(Icons.science_outlined),
            title: const Text('جرّب إشعار'),
            onTap: () => NotificationService.instance.showTest(
              'الإشعارات شغالة الحمد لله ✅',
            ),
          ),
          const _Header('عن التطبيق'),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('عن الصلاح'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.secondary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// اختيار صوت تنبيه دخول وقت الصلاة + زرار تجربة.
class _AdhanSoundTile extends StatelessWidget {
  const _AdhanSoundTile({required this.onChanged});

  final Future<void> Function(Future<void> Function() change) onChanged;

  @override
  Widget build(BuildContext context) {
    final s = SettingsService.instance;
    return FutureBuilder<List<AdhanSound>>(
      future: AdhanSoundsRepository.load(),
      builder: (context, snap) {
        final sounds = snap.data ?? const [AdhanSound.fallback];
        final current = sounds.firstWhere(
          (x) => x.id == s.adhanSound,
          orElse: () => sounds.first,
        );
        return ListTile(
          leading: const SizedBox(width: 24),
          title: const Text('صوت الأذان'),
          subtitle: DropdownButton<String>(
            isExpanded: true,
            value: current.id,
            items: [
              for (final x in sounds)
                DropdownMenuItem(value: x.id, child: Text(x.name)),
            ],
            onChanged: (v) {
              if (v != null) onChanged(() => s.setAdhanSound(v));
            },
          ),
          trailing: IconButton(
            tooltip: 'جرّب الصوت',
            icon: const Icon(Icons.play_circle_outline),
            onPressed: () => NotificationService.instance.showAdhanTest(current),
          ),
        );
      },
    );
  }
}

/// اختيار الأذكار اللي تتبعت في تذكير الذكر (لازم واحد على الأقل).
class _DhikrPicker extends StatefulWidget {
  const _DhikrPicker({required this.initial});
  final List<int> initial;

  @override
  State<_DhikrPicker> createState() => _DhikrPickerState();
}

class _DhikrPickerState extends State<_DhikrPicker> {
  late final Set<int> _picked = {...widget.initial};

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'اختار الأذكار اللي تتبعتلك، وهتيجي بالدور',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            for (var i = 0; i < kShortDhikr.length; i++)
              CheckboxListTile(
                value: _picked.contains(i),
                title: Text(kShortDhikr[i]),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _picked.add(i);
                  } else if (_picked.length > 1) {
                    _picked.remove(i);
                  }
                }),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                onPressed: () =>
                    Navigator.pop(context, _picked.toList()..sort()),
                child: const Text('حفظ'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
