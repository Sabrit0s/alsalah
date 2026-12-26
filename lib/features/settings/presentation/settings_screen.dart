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
import '../../prayer_times/data/custom_adhan.dart';
import '../../../core/notifications/adhan_player.dart';
import '../../prayer_times/data/adhan_sounds.dart';
import '../../prayer_times/domain/prayer_calc_config.dart';
import '../../prayer_times/presentation/prayer_calc_screen.dart';
import '../../reminders/domain/ayah_reminder_plan.dart';
import '../../../core/layout/responsive.dart';
import '../../adhkar/domain/short_dhikr.dart';
import '../../reminders/domain/dhikr_reminder_plan.dart';
import '../../../core/widgets/developer_credit.dart';
import '../../../core/i18n/tr.dart';
import '../../../core/power/adhan_reliability.dart';
import '../../backup/presentation/backup_screen.dart';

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
        title: Text(tr('الاسم')),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 30,
          decoration: InputDecoration(hintText: tr('اكتب اسمك (اختياري)')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('إلغاء')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: Text(tr('حفظ')),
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
      Gender.male => tr('ذكر'),
      Gender.female => tr('أنثى'),
      null => tr('غير محدد'),
    };

    return Scaffold(
      appBar: AppBar(title: Text(tr('الإعدادات'))),
      body: ListView(
        padding: readableInsets(context, EdgeInsets.zero),
        children: [
          _Header(tr('بياناتك')),
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(tr('الاسم')),
            subtitle: Text(_s.userName ?? tr('غير محدد')),
            onTap: _editName,
          ),
          ListTile(
            leading: const Icon(Icons.people_outline),
            title: Text(tr('النوع')),
            subtitle: Text(genderLabel),
            trailing: Wrap(
              spacing: 6,
              children: [
                ChoiceChip(
                  label: Text(tr('ذكر')),
                  selected: _s.gender == Gender.male,
                  onSelected: (_) => _apply(() => _s.setGender(Gender.male)),
                ),
                ChoiceChip(
                  label: Text(tr('أنثى')),
                  selected: _s.gender == Gender.female,
                  onSelected: (_) => _apply(() => _s.setGender(Gender.female)),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.location_on_outlined),
            title: Text(tr('الموقع')),
            subtitle: Text(_s.cityName == null ? tr('غير محدد') : tr(_s.cityName!)),
            onTap: _editLocation,
          ),
          SwitchListTile(
            secondary: const Icon(Icons.travel_explore_outlined),
            title: Text(tr('حدّث الموقع لوحده لما تسافر')),
            subtitle: Text(tr('لما تفتح التطبيق في مكان بيبعد أكتر من 10 كيلو، المواقيت والأذان بيتظبطوا على مكانك الجديد.')),
            value: _s.autoLocation,
            onChanged: (v) => _apply(() => _s.setAutoLocation(v)),
          ),
          ListTile(
            leading: const Icon(Icons.calculate_outlined),
            title: Text(tr('طريقة حساب المواقيت')),
            subtitle: Text(
              '${PrayerCalcConfig.methodName(_s.prayerCalc.method)}'
              '${_s.prayerCalc.hanafiAsr ? ' • ${tr('العصر الحنفي')}' : ''}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const PrayerCalcScreen()),
              );
              if (mounted) setState(() {});
            },
          ),
          ListTile(
            leading: const Icon(Icons.backup_outlined),
            title: Text(tr('النسخة الاحتياطية')),
            subtitle: Text(tr('احفظ بياناتك في ملف أو رجّعها')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const BackupScreen()),
              );
              if (mounted) setState(() {});
            },
          ),
          _Header(tr('الشكل')),
          ListTile(
            leading: const Icon(Icons.translate),
            title: const Text('اللغة / Language'),
            trailing: DropdownButton<String>(
              value: _s.language,
              items: const [
                DropdownMenuItem(value: 'ar', child: Text('العربية')),
                DropdownMenuItem(value: 'en', child: Text('English')),
              ],
              onChanged: (v) async {
                if (v == null || v == _s.language) return;
                await _s.setLanguage(v);
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.dark_mode_outlined),
            title: Text(tr('الوضع')),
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
          _Header(tr('التقويم الهجري')),
          ListTile(
            leading: const Icon(Icons.calendar_month_outlined),
            title: Text(tr('تظبيط التاريخ')),
            subtitle: Text(
              trf('النهارده: {0}', [formatHijri(hijriFromGregorian(DateTime.now(), adjust: _s.hijriAdjust))]),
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
          _Header(tr('التلاوة')),
          ListTile(
            leading: const Icon(Icons.headphones_outlined),
            title: Text(tr('القارئ والتحميلات')),
            subtitle: Text(tr('اختار القارئ وحمّل التلاوات للاستماع بدون إنترنت')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DownloadsScreen()),
            ),
          ),
          _Header(tr('التنبيهات')),
          SwitchListTile(
            secondary: const Icon(Icons.mosque_outlined),
            title: Text(tr('تنبيهات الأذان')),
            subtitle: Text(trf('قبل الأذان بـ {0} دقايق وعند دخول الوقت', [_s.preAdhanMinutes])),
            value: _s.prayerAlerts,
            onChanged: (v) => _apply(() => _s.setPrayerAlerts(v)),
          ),
          if (_s.prayerAlerts)
            ListTile(
              leading: const SizedBox(width: 24),
              title: Text(tr('التنبيه قبل الأذان بـ')),
              trailing: DropdownButton<int>(
                value: _s.preAdhanMinutes,
                items: [
                  DropdownMenuItem(value: 0, child: Text(tr('بدون'))),
                  DropdownMenuItem(value: 5, child: Text(tr('5 دقايق'))),
                  DropdownMenuItem(value: 10, child: Text(tr('10 دقايق'))),
                  DropdownMenuItem(value: 15, child: Text(tr('15 دقيقة'))),
                  DropdownMenuItem(value: 20, child: Text(tr('20 دقيقة'))),
                ],
                onChanged: (v) {
                  if (v != null) _apply(() => _s.setPreAdhanMinutes(v));
                },
              ),
            ),
          if (_s.prayerAlerts) _AdhanSoundTile(onChanged: _apply),
          if (_s.prayerAlerts) const AdhanReliability(inSettings: true),
          SwitchListTile(
            secondary: const Icon(Icons.wb_sunny_outlined),
            title: Text(tr('أذكار الصباح')),
            subtitle: Text(_s.hasLocation
                ? tr('بعد الفجر بنص ساعة')
                : trf('الساعة {0} الصبح (حدّد موقعك عشان تيجي بعد الفجر)', [kMorningAdhkarHour])),
            value: _s.morningAdhkar,
            onChanged: (v) => _apply(() => _s.setMorningAdhkar(v)),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.nights_stay_outlined),
            title: Text(tr('أذكار المساء')),
            subtitle: Text(_s.hasLocation
                ? tr('بعد العصر بنص ساعة')
                : trf('الساعة {0} العصر (حدّد موقعك عشان تيجي بعد العصر)', [kEveningAdhkarHour - 12])),
            value: _s.eveningAdhkar,
            onChanged: (v) => _apply(() => _s.setEveningAdhkar(v)),
          ),
          ListTile(
            leading: const Icon(Icons.favorite_border),
            title: Text(tr('تذكير بالذكر')),
            subtitle: Text(
              _s.dhikrReminderMinutes == 0
                  ? tr('سبحان الله، الله أكبر… كل فترة تختارها')
                  : tr('من 6 الصبح لـ 11 بالليل'),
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
              title: Text(tr('الأذكار اللي تتبعتلك')),
              subtitle: Text(
                _s.dhikrPhrases.length == kShortDhikr.length
                    ? trf('كلهم ({0})', [kShortDhikr.length])
                    : trf('{0} من {1}', [_s.dhikrPhrases.length, kShortDhikr.length]),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: _pickDhikrPhrases,
            ),
          ListTile(
            leading: const Icon(Icons.auto_stories_outlined),
            title: Text(tr('تذكير بآية')),
            subtitle: Text(
              _s.ayahReminderMinutes == 0
                  ? tr('آية من القرآن كل فترة تختارها')
                  : trf('من {0} الصبح لـ {1} بالليل', [AyahReminderPlan.dayStartHour, AyahReminderPlan.dayEndHour - 12]),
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
            secondary: const Icon(Icons.vertical_align_bottom),
            title: Text(tr('التذكير ينزل كشريط فوق الشاشة')),
            subtitle: Text(tr('الآية والذكر والحديث بيظهروا شوية من فوق ويختفوا، وبيفضلوا في قايمة الإشعارات')),
            value: _s.reminderBanner,
            onChanged: (v) => _apply(() => _s.setReminderBanner(v)),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.format_quote_outlined),
            title: Text(tr('حديث وشرحه')),
            subtitle: Text(
              _s.hadithReminder
                  ? trf('كل يوم: {0}', [_s.hadithTimes.map(_clock).join(tr('، '))])
                  : tr('حديث في المواعيد اللي تختارها، والضغط عليه بيفتح الشرح'),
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
                      label: Text(tr('معاد تاني')),
                      onPressed: () => _editHadithTime(null),
                    ),
                ],
              ),
            ),
          ListTile(
            leading: const Icon(Icons.nights_stay_outlined),
            title: Text(tr('تذكير صيام التطوع')),
            subtitle: Text(_s.fastingReminder ? tr('شغّال') : tr('الاتنين والخميس، الأيام البيض، عرفة، عاشوراء')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const FastingScreen()),
              );
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.nightlight_outlined),
            title: Text(tr('تذكير السحور والفطار')),
            subtitle: Text(tr('في رمضان بس: قبل الفجر بـ 45 دقيقة، وقبل المغرب بـ 10')),
            value: _s.ramadanReminders,
            onChanged: (v) => _apply(() => _s.setRamadanReminders(v)),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.volunteer_activism_outlined),
            title: Text(tr('تذكير الجمعة بالدعاء')),
            subtitle: Text(tr('للمهندس صلاح سالم منصور ولجميع موتى المسلمين')),
            value: _s.fridayReminder,
            onChanged: (v) => _apply(() => _s.setFridayReminder(v)),
          ),
          ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: Text(tr('السماح بالإشعارات')),
            subtitle: Text(tr('لو الإشعارات مش بتوصل')),
            onTap: () async {
              await NotificationService.instance.requestPermissions();
              await NotificationService.instance.rescheduleAll();
            },
          ),
          ListTile(
            leading: const Icon(Icons.science_outlined),
            title: Text(tr('جرّب إشعار')),
            onTap: () => NotificationService.instance.showTest(
              tr('الإشعارات شغالة الحمد لله ✅'),
            ),
          ),
          _Header(tr('عن التطبيق')),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(tr('عن الصلاح')),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
            ),
          ),
          const DeveloperCredit(),
          const SizedBox(height: 12),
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

/// اختيار صوت تنبيه دخول وقت الصلاة + زرار تجربة، أو ملف أذان من موبايل المستخدم.
class _AdhanSoundTile extends StatefulWidget {
  const _AdhanSoundTile({required this.onChanged});

  final Future<void> Function(Future<void> Function() change) onChanged;

  @override
  State<_AdhanSoundTile> createState() => _AdhanSoundTileState();
}

class _AdhanSoundTileState extends State<_AdhanSoundTile> {
  SettingsService get _s => SettingsService.instance;

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// بيختار ملف ويقول النتيجة. بيرجع true لو الملف اتحفظ.
  Future<bool> _pick({bool fajr = false}) async {
    final r = await CustomAdhan.pick(fajr: fajr);
    if (!mounted) return r == CustomAdhanPick.saved;
    switch (r) {
      case CustomAdhanPick.saved:
        final name = fajr ? _s.customFajrName : _s.customAdhanName;
        _toast(trf('اتحفظ الملف: {0}', [name ?? '']));
        await widget.onChanged(() async {});
        if (mounted) setState(() {});
        return true;
      case CustomAdhanPick.cancelled:
        return false;
      case CustomAdhanPick.notAudio:
        _toast(tr('الملف ده مش ملف صوت. اختار ملف زي MP3 أو M4A.'));
        return false;
      case CustomAdhanPick.tooBig:
        _toast(tr('الملف أكبر من 30 ميجا. اختار ملف أصغر.'));
        return false;
      case CustomAdhanPick.failed:
        _toast(tr('معرفناش نحفظ الملف. جرّب ملف تاني.'));
        return false;
    }
  }

  Future<void> _select(String id) async {
    if (id == CustomAdhan.id && CustomAdhan.existing() == null) {
      if (!await _pick()) return;
    }
    await widget.onChanged(() => _s.setAdhanSound(id));
    if (mounted) setState(() {});
  }

  Future<void> _test(AdhanSound current) async {
    if (current.kind == AdhanSoundKind.custom) {
      final file = CustomAdhan.existing();
      if (file == null) return;
      final ok = await AdhanPlayer.playNow(
        file: file,
        title: tr('تجربة صوت الأذان'),
        stopLabel: tr('إيقاف الأذان'),
        hint: tr('دوسة على زرار الصوت توقف الأذان'),
      );
      if (!ok && mounted) _toast(tr('الملف ده مش بيشتغل. اختار ملف تاني.'));
      return;
    }
    await NotificationService.instance.showAdhanTest(current);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<List<AdhanSound>>(
      future: AdhanSoundsRepository.load(),
      builder: (context, snap) {
        final sounds = snap.data ?? [AdhanSound.fallback];
        var currentId = _s.adhanSound;
        // "ملف من موبايلك" وملفه اتمسح: التطبيق بيشغّل أذان الحرم.
        if (currentId == CustomAdhan.id && CustomAdhan.existing() == null) {
          currentId = 'haram_1';
        }
        final current = sounds.firstWhere(
          (x) => x.id == currentId,
          orElse: () => sounds.first,
        );
        final custom = current.kind == AdhanSoundKind.custom;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              leading: const SizedBox(width: 24),
              title: Text(tr('صوت الأذان')),
              subtitle: DropdownButton<String>(
                isExpanded: true,
                value: current.id,
                items: [
                  for (final x in sounds)
                    DropdownMenuItem(value: x.id, child: Text(x.name)),
                ],
                onChanged: (v) {
                  if (v != null) _select(v);
                },
              ),
              trailing: IconButton(
                tooltip: tr('جرّب الصوت'),
                icon: const Icon(Icons.play_circle_outline),
                onPressed: () => _test(current),
              ),
            ),
            if (custom)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(72, 0, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trf('الملف: {0}', [_s.customAdhanName ?? '']),
                      style: theme.textTheme.bodySmall,
                    ),
                    Text(
                      CustomAdhan.existing(fajr: true) == null
                          ? tr('الفجر: نفس الملف. تقدر تختار ملف فيه "الصلاة خير من النوم".')
                          : trf('ملف الفجر: {0}', [_s.customFajrName ?? '']),
                      style: theme.textTheme.bodySmall,
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(
                          onPressed: () => _pick(),
                          icon: const Icon(Icons.audio_file_outlined),
                          label: Text(tr('غيّر الملف')),
                        ),
                        TextButton.icon(
                          onPressed: () => _pick(fajr: true),
                          icon: const Icon(Icons.wb_twilight_outlined),
                          label: Text(tr('ملف للفجر')),
                        ),
                        if (CustomAdhan.existing(fajr: true) != null)
                          TextButton(
                            onPressed: () async {
                              await CustomAdhan.remove(fajr: true);
                              await widget.onChanged(() async {});
                              if (mounted) setState(() {});
                            },
                            child: Text(tr('شيل ملف الفجر')),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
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
            Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                tr('اختار الأذكار اللي تتبعتلك، وهتيجي بالدور'),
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
                child: Text(tr('حفظ')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
