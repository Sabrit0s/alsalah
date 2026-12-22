import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/power/adhan_reliability.dart';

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
import '../data/app_shortcuts.dart';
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
import 'home_widgets.dart';
import '../../prayer_times/data/egypt_places.dart';
import '../../../core/location/location_auto_update.dart';
import '../../../core/i18n/tr.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _ticker;
  DateTime _now = DateTime.now();
  AppLifecycleListener? _lifecycle;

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
    // لو المستخدم سافر لمكان تاني، الموقع والمواقيت بيتحدّثوا لوحدهم.
    EgyptPlaces.load();
    _checkLocation();
    _lifecycle = AppLifecycleListener(onResume: _checkLocation);
  }

  Future<void> _checkLocation() async {
    final name = await LocationAutoUpdate.check();
    if (name == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(trf('اتحدّث موقعك لـ {0}، والمواقيت والأذان اتظبطوا على مكانك الجديد.', [tr(name)])),
        duration: const Duration(seconds: 6),
      ),
    );
  }

  void _onPlayerRequest() {
    if (mounted) PlayerLauncher.openIfPending(context);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _lifecycle?.dispose();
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
    // الموقع أو تظبيط الهجري أو اللغة أو التذكيرات ممكن يكونوا اتغيروا.
    HomeWidgetService.update();
    AppShortcuts.update();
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
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _open(const ImsakiyaScreen()),
      ),
    );
  }

  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  String get _dateLine {
    final hijri = hijriFromGregorian(_now, adjust: _s.hijriAdjust);
    final occasion = hijriOccasion(hijri);
    return [
      '${weekdayName(_now)} ${formatHijri(hijri)}',
      formatGregorian(_now),
      ?occasion,
    ].join(' · ');
  }

  List<Widget> _sections(BuildContext context, PrayerTimesService? service) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    Color c(Color light, Color night) => dark ? night : light;
    return [
      HomeHero(
        greeting: _greeting,
        slogan: tr('لا يزال لسانك رطبًا من ذكر الله'),
        dateLine: _dateLine,
        service: service,
        now: _now,
        onTapPrayers: () => _open(const PrayerTimesScreen()),
        onTapDate: () => _open(const HijriCalendarScreen()),
        onSetLocation: () => _open(const SettingsScreen()),
      ),
      Row(
        children: [
          Expanded(
            child: QuickAction(
              icon: Icons.menu_book_rounded,
              label: tr('المصحف'),
              color: c(AppColors.green, AppColors.goldSoft),
              onTap: () => _open(const QuranIndexScreen()),
            ),
          ),
          Expanded(
            child: QuickAction(
              icon: Icons.headphones_rounded,
              label: tr('الاستماع'),
              color: c(const Color(0xFF1F7A8C), const Color(0xFF7FC8D6)),
              onTap: () => _open(const ListenScreen()),
            ),
          ),
          Expanded(
            child: QuickAction(
              icon: Icons.auto_awesome_rounded,
              label: tr('الأذكار'),
              color: c(const Color(0xFFB8860B), AppColors.gold),
              onTap: () => _open(const AdhkarHomeScreen()),
            ),
          ),
          Expanded(
            child: QuickAction(
              icon: Icons.explore_rounded,
              label: tr('القبلة'),
              color: c(const Color(0xFF6A4C93), const Color(0xFFC3A9E8)),
              onTap: () => _open(const QiblaScreen()),
            ),
          ),
        ],
      ),
      const AdhanReliability(),
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
          child: Column(
            children: [
              ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                title: Text(tr('صلوات النهارده')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(const PrayerTrackerScreen()),
              ),
              DayPrayersRow(day: _now, compact: true),
            ],
          ),
        ),
      ),
      _AyahOfTheDayCard(date: _now),
      ?_ramadanCard(),
      if (_s.khatma case final plan? when !plan.finished)
        Card(
          child: ListTile(
            leading: const Icon(Icons.flag_outlined, color: AppColors.gold),
            title: Text(tr('ورد الختمة')),
            subtitle: Text(switch (plan.todayWird(_now)) {
              null => tr('خلصت ورد النهارده ✅'),
              final w => trf('النهارده من صفحة {0} لـ {1}', [toArabicDigits(w.$1), toArabicDigits(w.$2)]),
            }),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(const KhatmaScreen()),
          ),
        ),
      if (_s.quranLastSura != null && _s.quranLastAya != null)
        _ContinueReadingCard(sura: _s.quranLastSura!, aya: _s.quranLastAya!),
      HomeSection(title: tr('القرآن'), tiles: [
        HomeTileData(Icons.menu_book_outlined, tr('المصحف'), () => _open(const QuranIndexScreen())),
        HomeTileData(Icons.headphones_outlined, tr('الاستماع'), () => _open(const ListenScreen())),
        HomeTileData(Icons.flag_outlined, tr('الختمة'), () => _open(const KhatmaScreen())),
        HomeTileData(Icons.record_voice_over_outlined, tr('الحفظ'), () => _open(const HifzScreen())),
      ]),
      HomeSection(title: tr('الصلاة'), tiles: [
        HomeTileData(Icons.access_time, tr('المواقيت'), () => _open(const PrayerTimesScreen())),
        HomeTileData(Icons.explore_outlined, tr('القبلة'), () => _open(const QiblaScreen())),
        HomeTileData(Icons.task_alt, tr('متابعة الصلوات'), () => _open(const PrayerTrackerScreen())),
        HomeTileData(Icons.mosque_outlined, tr('أقرب مسجد'), () => _open(const MosquesScreen())),
      ]),
      HomeSection(title: tr('الذكر والحديث'), tiles: [
        HomeTileData(Icons.auto_awesome_outlined, tr('الأذكار'), () => _open(const AdhkarHomeScreen())),
        HomeTileData(Icons.volunteer_activism_outlined, tr('الأدعية'), () => _open(const DuasScreen())),
        HomeTileData(Icons.format_quote_outlined, tr('الأحاديث'), () => _open(const HadithScreen())),
        HomeTileData(Icons.calendar_month_outlined, tr('التقويم الهجري'), () => _open(const HijriCalendarScreen())),
      ]),
      HomeSection(title: tr('أدوات'), tiles: [
        HomeTileData(Icons.nights_stay_outlined, tr('صيام التطوع'), () => _open(const FastingScreen())),
        HomeTileData(Icons.calculate_outlined, tr('الزكاة'), () => _open(const ZakatScreen())),
        HomeTileData(Icons.nightlight_outlined, tr('إمساكية رمضان'), () => _open(const ImsakiyaScreen())),
        HomeTileData(Icons.settings_outlined, tr('الإعدادات'), () => _open(const SettingsScreen())),
      ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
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
          const EdgeInsets.fromLTRB(16, 8, 16, 20),
          maxWidth: kHomeWidth,
        ),
        children: [
          for (final (i, w) in _sections(context, service).indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Reveal(index: i, child: w),
            ),
          const DeveloperCredit(),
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
    // بتكبر بنعومة لما الآية تتحمّل بدل ما تزق اللي تحتها مرة واحدة.
    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: _content(theme),
    );
  }

  Widget _content(ThemeData theme) {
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
            trailing: const Icon(Icons.chevron_right),
            onTap: data == null
                ? null
                : () => openReader(context, data, QuranPosition(sura, aya)),
          ),
        );
      },
    );
  }
}



