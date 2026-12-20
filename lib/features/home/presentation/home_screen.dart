import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/notifications/notification_service.dart';
import '../../../core/settings/settings_service.dart';
import '../../../core/text/personalize.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/time_format.dart';
import '../../adhkar/presentation/adhkar_home_screen.dart';
import '../../adhkar/presentation/notification_target.dart';
import '../../audio/data/download_manager.dart';
import '../../audio/presentation/listen_screen.dart';
import '../../qibla/presentation/qibla_screen.dart';
import '../data/home_widget_service.dart';
import '../../hijri/domain/hijri_date.dart';
import '../../duas/presentation/duas_screen.dart';
import '../../hadith/presentation/hadith_screen.dart';
import '../../hifz/presentation/hifz_screen.dart';
import '../../khatma/presentation/khatma_screen.dart';
import '../../ramadan/domain/ramadan_plan.dart';
import '../../ramadan/presentation/imsakiya_screen.dart';
import '../../hijri/presentation/hijri_calendar_screen.dart';
import '../../prayer_times/domain/prayer_times_service.dart';
import '../../quran/data/quran_repository.dart';
import '../../quran/data/selected_ayat_repository.dart';
import '../../quran/domain/ayah_selection.dart';
import '../../quran/domain/quran_models.dart';
import '../../quran/presentation/quran_index_screen.dart';
import '../../prayer_times/presentation/prayer_times_screen.dart';
import '../../fasting/presentation/fasting_screen.dart';
import '../../mosques/presentation/mosques_screen.dart';
import '../../tracker/presentation/prayer_tracker_screen.dart';
import '../../zakat/presentation/zakat_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../../core/layout/responsive.dart';
import '../../audio/presentation/player_launcher.dart';
import '../../../core/widgets/developer_credit.dart';
import '../../../core/i18n/tr.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _ticker;
  DateTime _now = DateTime.now();

  SettingsService get _s => SettingsService.instance;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _s.addListener(_onSettings);
    // نعيد جدولة الإشعارات مع كل فتح، عشان تفضل دايمًا متجددة.
    NotificationService.instance.rescheduleAll();
    // ويدجت الشاشة الرئيسية بياخد مواعيد الصلاة من هنا.
    HomeWidgetService.update();
    // تحميلات التلاوة اللي اتقطعت لما التطبيق اتقفل بتكمّل لوحدها.
    DownloadManager.instance.resumePending();
    // لو اتفتحنا من إشعار أذكار أو ذكر، نفتح الشاشة بتاعته.
    NotificationService.instance.pendingTap.addListener(_onNotificationTap);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onNotificationTap());
    // إشعار التلاوة أو ويدجت التلاوة بيفتحوا شاشة التلاوة.
    PlayerLauncher.requests.addListener(_onPlayerRequest);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onPlayerRequest());
  }

  void _onPlayerRequest() {
    if (mounted) PlayerLauncher.openIfPending(context);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _s.removeListener(_onSettings);
    NotificationService.instance.pendingTap.removeListener(_onNotificationTap);
    PlayerLauncher.requests.removeListener(_onPlayerRequest);
    super.dispose();
  }

  void _onNotificationTap() {
    if (!mounted || NotificationService.instance.pendingTap.value == null) return;
    final page = pageForNotification(NotificationService.instance.takePendingTap());
    if (page != null) _open(page);
  }

  void _onSettings() {
    if (mounted) setState(() {});
    // الموقع أو تظبيط الهجري ممكن يكونوا اتغيروا.
    HomeWidgetService.update();
  }

  String get _greeting {
    final p = Personalize.fromSettings(_s);
    final part = _now.hour < 12 ? tr('صباح الخير') : tr('مساء الخير');
    return '$part${p.trailingName}';
  }

  /// كارت رمضان: يظهر قبله بشهر، وطول الشهر بمواعيد الإمساك والمغرب.
  Widget? _ramadanCard() {
    final (_, first, length) = upcomingRamadan(_now, adjust: _s.hijriAdjust);
    final until = daysUntilRamadan(_now, first);
    if (until > 30 || until <= -length) return null;
    String text;
    if (until > 0) {
      text = trf('باقي {0} يوم على رمضان', [toArabicDigits(until)]);
    } else if (_s.hasLocation) {
      final t = PrayerTimesService(_s.latitude!, _s.longitude!).timesFor(_now);
      text = trf('الإمساك {0} • المغرب {1}', [formatTime(t.fajr.subtract(const Duration(minutes: kImsakMinutesBeforeFajr))), formatTime(t.maghrib)]);
    } else {
      text = tr('رمضان كريم 🌙');
    }
    return Card(
      child: ListTile(
        leading: const Icon(Icons.nightlight_outlined, color: AppColors.gold),
        title: Text(tr('رمضان')),
        subtitle: Text(text),
        trailing: const Icon(Icons.chevron_left),
        onTap: () => _open(const ImsakiyaScreen()),
      ),
    );
  }

  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = _s.hasLocation
        ? PrayerTimesService(_s.latitude!, _s.longitude!)
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('الصلاح')),
        actions: [
          IconButton(
            tooltip: tr('الإعدادات'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => _open(const SettingsScreen()),
          ),
        ],
      ),
      body: ListView(
        padding: readableInsets(
          context,
          const EdgeInsets.all(20),
          maxWidth: kHomeWidth,
        ),
        children: [
          Text(
            _greeting,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            tr('لا يزال لسانك رطبًا من ذكر الله'),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontFamily: AppFonts.scripture,
              color: theme.colorScheme.secondary,
            ),
          ),
          const SizedBox(height: 12),
          _DateCard(
            now: _now,
            adjust: _s.hijriAdjust,
            onTap: () => _open(const HijriCalendarScreen()),
          ),
          const SizedBox(height: 12),
          if (service != null)
            _NextPrayerCard(service: service, now: _now)
          else
            _NoLocationCard(onTap: () => _open(const SettingsScreen())),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: Column(
                children: [
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    title: Text(tr('صلوات النهارده')),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () => _open(const PrayerTrackerScreen()),
                  ),
                  DayPrayersRow(day: _now, compact: true),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _AyahOfTheDayCard(date: _now),
          if (_ramadanCard() case final card?) ...[
            const SizedBox(height: 12),
            card,
          ],
          if (_s.khatma case final plan? when !plan.finished) ...[
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.flag_outlined, color: AppColors.gold),
                title: Text(tr('ورد الختمة')),
                subtitle: Text(switch (plan.todayWird(_now)) {
                  null => tr('خلصت ورد النهارده ✅'),
                  final w => trf('النهارده من صفحة {0} لـ {1}', [toArabicDigits(w.$1), toArabicDigits(w.$2)]),
                }),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => _open(const KhatmaScreen()),
              ),
            ),
          ],
          if (_s.quranLastSura != null && _s.quranLastAya != null) ...[
            const SizedBox(height: 12),
            _ContinueReadingCard(
              sura: _s.quranLastSura!,
              aya: _s.quranLastAya!,
            ),
          ],
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, box) => GridView.count(
            crossAxisCount: gridColumnsFor(box.maxWidth),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.35,
            children: [
              _Tile(
                icon: Icons.menu_book_outlined,
                label: tr('المصحف'),
                onTap: () => _open(const QuranIndexScreen()),
              ),
              _Tile(
                icon: Icons.headphones_outlined,
                label: tr('الاستماع'),
                onTap: () => _open(const ListenScreen()),
              ),
              _Tile(
                icon: Icons.auto_awesome_outlined,
                label: tr('الأذكار'),
                onTap: () => _open(const AdhkarHomeScreen()),
              ),
              _Tile(
                icon: Icons.access_time,
                label: tr('المواقيت'),
                onTap: () => _open(const PrayerTimesScreen()),
              ),
              _Tile(
                icon: Icons.explore_outlined,
                label: tr('القبلة'),
                onTap: () => _open(const QiblaScreen()),
              ),
              _Tile(
                icon: Icons.task_alt,
                label: tr('متابعة الصلوات'),
                onTap: () => _open(const PrayerTrackerScreen()),
              ),
              _Tile(
                icon: Icons.nights_stay_outlined,
                label: tr('صيام التطوع'),
                onTap: () => _open(const FastingScreen()),
              ),
              _Tile(
                icon: Icons.calculate_outlined,
                label: tr('الزكاة'),
                onTap: () => _open(const ZakatScreen()),
              ),
              _Tile(
                icon: Icons.mosque_outlined,
                label: tr('أقرب مسجد'),
                onTap: () => _open(const MosquesScreen()),
              ),
              _Tile(
                icon: Icons.flag_outlined,
                label: tr('الختمة'),
                onTap: () => _open(const KhatmaScreen()),
              ),
              _Tile(
                icon: Icons.record_voice_over_outlined,
                label: tr('الحفظ'),
                onTap: () => _open(const HifzScreen()),
              ),
              _Tile(
                icon: Icons.format_quote_outlined,
                label: tr('الأحاديث'),
                onTap: () => _open(const HadithScreen()),
              ),
              _Tile(
                icon: Icons.volunteer_activism_outlined,
                label: tr('الأدعية'),
                onTap: () => _open(const DuasScreen()),
              ),
              _Tile(
                icon: Icons.settings_outlined,
                label: tr('الإعدادات'),
                onTap: () => _open(const SettingsScreen()),
              ),
            ],
            ),
          ),
          const DeveloperCredit(),
        ],
      ),
    );
  }
}

class _NextPrayerCard extends StatelessWidget {
  const _NextPrayerCard({required this.service, required this.now});

  final PrayerTimesService service;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final next = service.nextPrayer(now);
    final remaining = next.time.difference(now);
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.green, AppColors.greenLight],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('الصلاة القادمة'),
            style: TextStyle(color: Colors.white.withValues(alpha: 0.75)),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                next.nameAr,
                style: const TextStyle(
                  color: AppColors.gold,
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 12),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  formatTime(next.time),
                  style: const TextStyle(color: Colors.white, fontSize: 18),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            trf('باقي {0}', [formatCountdown(remaining)]),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w500,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// آية اليوم: آية ثابتة لكل يوم من الآيات المختارة، والنص من Tanzil.
class _AyahOfTheDayCard extends StatefulWidget {
  const _AyahOfTheDayCard({required this.date});
  final DateTime date;

  @override
  State<_AyahOfTheDayCard> createState() => _AyahOfTheDayCardState();
}

class _AyahOfTheDayCardState extends State<_AyahOfTheDayCard> {
  late final Future<(QuranData, List<AyahRef>)> _future = () async {
    final data = await QuranRepository.load();
    final ayat = await SelectedAyatRepository.load();
    return (data, ayat);
  }();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<(QuranData, List<AyahRef>)>(
      future: _future,
      builder: (context, snap) {
        final v = snap.data;
        if (v == null) {
          return const SizedBox(height: 0);
        }
        final (data, ayat) = v;
        final ref = ayat[dailyIndex(widget.date, ayat.length)];
        final label = ayahRefLabel(ref, data.sura(ref.sura).name);
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => openReader(context, data, ref.start),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_stories_outlined,
                          color: AppColors.gold, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        tr('آية اليوم'),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    passageText(data, ref),
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                      fontFamily: AppFonts.quran,
                      fontSize: 22,
                      height: 2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ContinueReadingCard extends StatelessWidget {
  const _ContinueReadingCard({required this.sura, required this.aya});
  final int sura;
  final int aya;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<QuranData>(
      future: QuranRepository.load(),
      builder: (context, snap) {
        final data = snap.data;
        return Card(
          child: ListTile(
            leading: const Icon(Icons.menu_book, color: AppColors.gold),
            title: Text(tr('متابعة القراءة')),
            subtitle: Text(
              data == null
                  ? '...'
                  : trf('سورة {0} — آية {1}', [data.sura(sura).name, toArabicDigits(aya)]),
            ),
            trailing: const Icon(Icons.chevron_left),
            onTap: data == null
                ? null
                : () => openReader(context, data, QuranPosition(sura, aya)),
          ),
        );
      },
    );
  }
}

/// التاريخ الهجري والميلادي، وبيفتح التقويم.
class _DateCard extends StatelessWidget {
  const _DateCard({
    required this.now,
    required this.adjust,
    required this.onTap,
  });

  final DateTime now;
  final int adjust;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hijri = hijriFromGregorian(now, adjust: adjust);
    final occasion = hijriOccasion(hijri);
    return Card(
      child: ListTile(
        leading: const Icon(Icons.calendar_month_outlined,
            color: AppColors.gold),
        title: Text('${weekdayName(now)} ${formatHijri(hijri)}'),
        subtitle: Text(
          occasion == null
              ? formatGregorian(now)
              : '${formatGregorian(now)} · $occasion',
        ),
        trailing: const Icon(Icons.chevron_left),
        onTap: onTap,
      ),
    );
  }
}

class _NoLocationCard extends StatelessWidget {
  const _NoLocationCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.location_off_outlined),
        title: Text(tr('حدد موقعك عشان نعرض مواقيت الصلاة')),
        trailing: const Icon(Icons.chevron_left),
        onTap: onTap,
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 34, color: theme.colorScheme.primary),
            const SizedBox(height: 10),
            Text(
              label,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
