import 'package:adhan/adhan.dart' show Prayer;
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'adhan_player.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../features/adhkar/domain/short_dhikr.dart';
import '../../features/fasting/domain/fasting_plan.dart';
import '../../features/hadith/data/explained_hadith_repository.dart';
import '../../features/hijri/domain/hijri_date.dart';
import '../../features/prayer_times/data/adhan_sounds.dart';
import '../../features/ramadan/domain/ramadan_plan.dart';
import '../../features/prayer_times/domain/prayer_times_service.dart';
import '../../features/quran/data/quran_repository.dart';
import '../../features/quran/data/selected_ayat_repository.dart';
import '../../features/quran/domain/ayah_selection.dart';
import '../../features/reminders/domain/ayah_reminder_plan.dart';
import '../../features/reminders/domain/dhikr_reminder_plan.dart';
import '../content/content_repository.dart';
import '../settings/settings_service.dart';
import '../text/personalize.dart';
import '../i18n/tr.dart';

/// ساعة أذكار الصباح والمساء لو مفيش موقع (مفيش فجر وعصر نحسب منهم).
/// كل يوم ليه 200 رقم إشعار: الصلوات 0–9، والأذكار والختمة ورمضان والصيام
/// والجمعة 20–30، والحديث 94–97، والآيات 100–134، والذكر 140–173.
const int kNotificationIdsPerDay = 200;
const int kAyahIdOffset = 100;
const int kDhikrIdOffset = 140;

const int kMorningAdhkarHour = 7;
const int kEveningAdhkarHour = 17;

/// اللي بيتبعت مع الإشعار عشان الضغط عليه يفتح الشاشة المناسبة.
const String kPayloadMorning = 'adhkar:morning';
const String kPayloadEvening = 'adhkar:evening';
const String kPayloadTasbihPrefix = 'tasbih:';
const String kPayloadKhatma = 'khatma';
const String kPayloadImsakiya = 'imsakiya';
const String kPayloadHadithPrefix = 'hadith:';
const String kPayloadFasting = 'fasting';

/// أقصى عدد لتذكير الحديث في اليوم (الـ ids من 94 لـ 97).
const int kMaxHadithTimes = 4;

/// الأذان الكامل (أندرويد) بيتسجّل كام يوم قدام.
const int kFullAdhanDays = 30;

/// كل الإشعارات محلية (من الموبايل نفسه)، بدون أي سيرفر.
///
/// بنجدول إشعارات [daysAhead] أيام قدام، وبنعيد الجدولة مع كل فتح للتطبيق
/// ومع أي تغيير في الإعدادات. (iOS يسمح بحد أقصى 64 إشعار مجدول.)
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const int daysAhead = 5;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  static AndroidNotificationDetails get _prayerChannel => AndroidNotificationDetails(
    'prayer_times',
    tr('مواقيت الصلاة'),
    channelDescription: tr('تنبيه قبل الأذان وعند دخول وقت الصلاة'),
    importance: Importance.high,
    priority: Priority.high,
  );

  static AndroidNotificationDetails get _reminderChannel => AndroidNotificationDetails(
    'reminders',
    tr('التذكيرات'),
    channelDescription: tr('أذكار الصباح والمساء وتذكير الجمعة'),
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  );

  static NotificationDetails get _prayerDetails => NotificationDetails(
    android: _prayerChannel,
    iOS: DarwinNotificationDetails(),
  );

  static NotificationDetails get _reminderDetails => NotificationDetails(
    android: _reminderChannel,
    iOS: DarwinNotificationDetails(),
  );

  Future<void> init() async {
    if (_initialized) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_stat_notify'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) => _onTap(r.payload),
    );
    _initialized = true;
    // لو التطبيق اتفتح من إشعار وهو مقفول خالص.
    try {
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        pendingTap.value = launch!.notificationResponse?.payload;
      }
    } catch (e) {
      debugPrint('Failed to read notification launch details: $e');
    }
  }

  /// آخر إشعار اتضغط عليه ولسه ما اتفتحش (الشاشة الرئيسية بتفتحه).
  final ValueNotifier<String?> pendingTap = ValueNotifier(null);

  void _onTap(String? payload) {
    if (payload == null || payload.isEmpty) return;
    pendingTap.value = payload;
  }

  /// بيفتح الشاشة اللي الـ payload بيشاور عليها (من الويدجت أو اختصارات الأيقونة).
  void openPayload(String payload) => _onTap(payload);

  /// بياخد الإشعار المستني ويفضّيه.
  String? takePendingTap() {
    final v = pendingTap.value;
    pendingTap.value = null;
    return v;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();

  /// يطلب إذن الإشعارات (وإذن المنبّهات الدقيقة على أندرويد).
  Future<bool> requestPermissions() async {
    await init();
    if (defaultTargetPlatform == TargetPlatform.android) {
      final granted = await _android?.requestNotificationsPermission() ?? false;
      if (granted && !(await _canScheduleExact())) {
        await _android?.requestExactAlarmsPermission();
      }
      return granted;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return await _ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return false;
  }

  Future<bool> _canScheduleExact() async =>
      await _android?.canScheduleExactNotifications() ?? false;

  /// iOS بيسمح بـ 64 إشعار مجدول بس؛ أندرويد مفيهوش حد صغير بس بنحط حد معقول.
  static int get _maxPending =>
      defaultTargetPlatform == TargetPlatform.iOS ? 64 : 200;

  /// يلغي كل الإشعارات المجدولة ويعيد جدولتها حسب الإعدادات الحالية.
  ///
  /// الإشعارات الأساسية (الأذان والأذكار والجمعة) ليها الأولوية،
  /// وتذكير الآيات بياخد المكان اللي فاضل (مهم في iOS بسبب حد الـ 64).
  Future<void> rescheduleAll() async {
    await init();
    await _plugin.cancelAll();

    final s = SettingsService.instance;
    final p = Personalize.fromSettings(s);
    final mode = await _canScheduleExact()
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final essential = <_Planned>[];
    final optional = <_Planned>[];
    final fullAdhanAlarms = <AdhanAlarm>[];

    if (s.hasLocation) {
      final service = PrayerTimesService(s.latitude!, s.longitude!);
      final adhanSound = await AdhanSoundsRepository.byId(s.adhanSound);
      final adhanDetails = adhanNotificationDetails(adhanSound);
      final fajrDetails = adhanNotificationDetails(adhanSound, fajr: true);
      // تسجيلات الأذان على أندرويد بتشتغل كاملة من خدمة أندرويد (مش صوت إشعار).
      final fullAdhan = AdhanPlayer.supported &&
          (adhanSound.kind == AdhanSoundKind.recording ||
              adhanSound.kind == AdhanSoundKind.custom) &&
          adhanSound.file != null;
      // الأذان الكامل بيتسجّل في أندرويد 30 يوم قدام، فبيفضل شغال حتى لو
      // التطبيق ما اتفتحش فترة طويلة.
      if (fullAdhan && s.prayerAlerts) {
        for (var day = 0; day < kFullAdhanDays; day++) {
          final times = service.timesFor(today.add(Duration(days: day)));
          var i = 0;
          for (final prayer in PrayerTimesService.obligatory) {
            final t = times.timeForPrayer(prayer)!;
            final name = prayerNameAr(prayer);
            if (t.isAfter(now)) {
              fullAdhanAlarms.add(AdhanAlarm(
                id: day * 10 + i,
                at: t,
                title: trf('حان الآن موعد أذان {0}', [name]),
                body: trf('{0}حيّ على الصلاة 🕌', [p.vocative]),
                file: prayer == Prayer.fajr
                    ? (adhanSound.fajrFile ?? adhanSound.file!)
                    : adhanSound.file!,
                stopLabel: tr('إيقاف الأذان'),
                hint: tr('دوسة على زرار الصوت توقف الأذان'),
              ));
            }
            i++;
          }
        }
      }
      for (var day = 0; day < daysAhead; day++) {
        final date = today.add(Duration(days: day));
        final times = service.timesFor(date);
        final base = day * kNotificationIdsPerDay;

        if (s.prayerAlerts) {
          var i = 0;
          for (final prayer in PrayerTimesService.obligatory) {
            final t = times.timeForPrayer(prayer)!;
            final name = prayerNameAr(prayer);
            final mins = s.preAdhanMinutes;

            if (mins > 0) {
              essential.add(_Planned(
                id: base + i * 2,
                at: t.subtract(Duration(minutes: mins)),
                title: trf('اقترب أذان {0}', [name]),
                body: trf('{0}باقي {1} دقايق على أذان {2} 🕌', [p.vocative, mins, name]),
                details: _prayerDetails,
              ));
            }
            if (!fullAdhan) {
              essential.add(_Planned(
                id: base + i * 2 + 1,
                at: t,
                title: trf('حان الآن موعد أذان {0}', [name]),
                body: trf('{0}حيّ على الصلاة 🕌', [p.vocative]),
                details: prayer == Prayer.fajr ? fajrDetails : adhanDetails,
              ));
            }
            i++;
          }
        }

        essential.addAll(_adhkarReminders(
          s,
          p,
          base: base,
          morning: times.fajr.add(const Duration(minutes: 30)),
          evening: times.asr.add(const Duration(minutes: 30)),
        ));

        if (s.ramadanReminders &&
            isRamadan(hijriFromGregorian(date, adjust: s.hijriAdjust))) {
          essential.add(_Planned(
            id: base + 26,
            at: times.fajr.subtract(const Duration(minutes: kSuhoorReminderMinutes)),
            title: tr('السحور'),
            body: trf('{0}باقي {1} دقيقة على الإمساك 🌙', [p.vocative, kSuhoorReminderMinutes - kImsakMinutesBeforeFajr]),
            details: _reminderDetails,
            payload: kPayloadImsakiya,
          ));
          essential.add(_Planned(
            id: base + 27,
            at: times.maghrib.subtract(const Duration(minutes: kIftarReminderMinutes)),
            title: tr('الفطار'),
            body: trf('{0}باقي {1} دقايق على المغرب 🍽️', [p.vocative, kIftarReminderMinutes]),
            details: _reminderDetails,
            payload: kPayloadImsakiya,
          ));
        }

        if (s.fridayReminder && date.weekday == DateTime.friday) {
          final d = await ContentRepository.dedication();
          essential.add(_Planned(
            id: base + 30,
            at: DateTime(date.year, date.month, date.day, 11),
            title: tr('دعوة في يوم الجمعة'),
            body: p.pick(male: d.fridayTextMale, female: d.fridayTextFemale),
            details: _reminderDetails,
          ));
        }
      }
    }

    // من غير موقع مفيش فجر وعصر، فأذكار الصباح 7 والمساء 5.
    if (!s.hasLocation) {
      for (var day = 0; day < daysAhead; day++) {
        final date = today.add(Duration(days: day));
        essential.addAll(_adhkarReminders(
          s,
          p,
          base: day * kNotificationIdsPerDay,
          morning: DateTime(date.year, date.month, date.day, kMorningAdhkarHour),
          evening: DateTime(date.year, date.month, date.day, kEveningAdhkarHour),
        ));
      }
    }

    // ورد الختمة: مرة في اليوم في الساعة اللي اختارها.
    final plan = s.khatma;
    if (plan != null && !plan.finished && s.khatmaReminderHour >= 0) {
      for (var day = 0; day < daysAhead; day++) {
        final date = today.add(Duration(days: day));
        final at = DateTime(date.year, date.month, date.day, s.khatmaReminderHour);
        final wird = day == 0
            ? plan.todayWird(now)
            : plan.plannedFor(plan.dayIndex(date));
        if (wird == null || date.isAfter(plan.endDate)) continue;
        essential.add(_Planned(
          id: day * kNotificationIdsPerDay + 25,
          at: at,
          title: tr('ورد الختمة'),
          body: trf('{0}وردك النهارده من صفحة {1} لـ {2} 📖', [p.vocative, wird.$1, wird.$2]),
          details: _reminderDetails,
          payload: kPayloadKhatma,
        ));
      }
    }

    // صيام التطوع: تذكير بالليل قبل اليوم (الساعة 9).
    if (s.fastingReminder) {
      final kinds = FastKind.fromNames(s.fastingKinds).toSet();
      for (var day = 0; day < daysAhead; day++) {
        final date = today.add(Duration(days: day));
        final tomorrow = DateTime(date.year, date.month, date.day + 1);
        final kind = fastKindFor(tomorrow, kinds, adjust: s.hijriAdjust);
        if (kind == null) continue;
        essential.add(_Planned(
          id: day * kNotificationIdsPerDay + 28,
          at: DateTime(date.year, date.month, date.day, kFastReminderHour),
          title: trf('صيام {0}', [kind.title]),
          body: fastReminderText(tomorrow, kind, female: p.gender == Gender.female),
          details: _reminderDetails,
          payload: kPayloadFasting,
        ));
      }
    }

    // حديث وشرحه في المواعيد اللي المستخدم اختارها.
    if (s.hadithReminder) {
      essential.addAll(await _hadithReminders(today, s.hadithTimes));
    }

    // تذكير بذكر في نص اليوم: مش محتاج موقع.
    if (s.dhikrReminderMinutes > 0) {
      optional.addAll(_dhikrReminders(now, today, s.dhikrReminderMinutes, s.dhikrPhrases));
    }

    // تذكير الآيات: مش محتاج موقع.
    if (s.ayahReminderMinutes > 0) {
      optional.addAll(await _ayahReminders(now, today, s.ayahReminderMinutes));
    }

    // بيلغي المواعيد القديمة دايمًا (حتى لو الأذان اتقفل أو الصوت اتغيّر).
    await AdhanPlayer.scheduleAll(fullAdhanAlarms);

    final chosen = fitBudget<_Planned>(
      essential: [
        for (final e in essential)
          if (e.at.isAfter(now)) e,
      ],
      optional: optional,
      timeOf: (e) => e.at,
      max: _maxPending,
    );
    for (final e in chosen) {
      await _schedule(
        id: e.id,
        at: e.at,
        title: e.title,
        body: e.body,
        details: e.details,
        mode: mode,
        payload: e.payload,
      );
    }
  }

  /// قناة إشعار للتذكير: لو الشريط شغال بنستخدم قناة بأولوية عالية
  /// (أندرويد بيعرضها كشريط بينزل من فوق الشاشة ويختفي)، وإلا القناة العادية.
  /// أهمية القناة ما بتتغيرش بعد ما تتعمل، فكل وضع ليه قناة باسم مختلف.
  @visibleForTesting
  static AndroidNotificationDetails reminderChannel({
    required String id,
    required String name,
    required String description,
    required bool banner,
    String? bigText,
  }) =>
      AndroidNotificationDetails(
        banner ? '${id}_banner' : id,
        banner ? trf('{0} (شريط فوق الشاشة)', [name]) : name,
        channelDescription: description,
        importance: banner ? Importance.high : Importance.defaultImportance,
        priority: banner ? Priority.high : Priority.defaultPriority,
        visibility: NotificationVisibility.public,
        category: AndroidNotificationCategory.reminder,
        styleInformation: bigText == null ? null : BigTextStyleInformation(bigText),
      );

  static bool get _banner => SettingsService.instance.reminderBanner;

  static NotificationDetails get _dhikrDetails => NotificationDetails(
    android: reminderChannel(
      id: 'dhikr_reminders',
      name: tr('تذكير بالذكر'),
      description: tr('ذكر قصير زي سبحان الله والله أكبر كل فترة تختارها'),
      banner: _banner,
    ),
    iOS: DarwinNotificationDetails(),
  );

  List<_Planned> _adhkarReminders(
    SettingsService s,
    Personalize p, {
    required int base,
    required DateTime morning,
    required DateTime evening,
  }) =>
      [
        if (s.morningAdhkar)
          _Planned(
            id: base + 20,
            at: morning,
            title: tr('أذكار الصباح'),
            body: trf('صباح الخير{0}، {1} أذكار الصباح ☀️', [p.trailingName, p.pick(male: tr('متنساش'), female: tr('متنسيش'))]),
            details: _reminderDetails,
            payload: kPayloadMorning,
          ),
        if (s.eveningAdhkar)
          _Planned(
            id: base + 21,
            at: evening,
            title: tr('أذكار المساء'),
            body: trf('مساء الخير{0}، وقت أذكار المساء 🌙', [p.trailingName]),
            details: _reminderDetails,
            payload: kPayloadEvening,
          ),
      ];

  List<_Planned> _dhikrReminders(
    DateTime now,
    DateTime today,
    int everyMinutes,
    List<int> phrases,
  ) =>
      [
        for (final t in DhikrReminderPlan.times(now, daysAhead, everyMinutes))
          () {
            final i = DhikrReminderPlan.phraseFor(t, phrases);
            final day = DateTime(t.year, t.month, t.day).difference(today).inDays;
            return _Planned(
              // 70..93 في كل يوم (أقصى حاجة 24 تذكير، كل نص ساعة).
              id: day * kNotificationIdsPerDay + kDhikrIdOffset + DhikrReminderPlan.indexInDay(t),
              at: t,
              title: tr('اذكر الله'),
              body: kShortDhikr[i],
              details: _dhikrDetails,
              payload: '$kPayloadTasbihPrefix$i',
            );
          }(),
      ];

  Future<List<_Planned>> _hadithReminders(DateTime today, List<int> times) async {
    final ExplainedHadithBook book;
    try {
      book = await ExplainedHadithRepository.load();
    } catch (e) {
      debugPrint('Failed to load hadith for reminders: $e');
      return const [];
    }
    final pool = book.reminderPool;
    if (pool.isEmpty || times.isEmpty) return const [];
    final slots = times.take(kMaxHadithTimes).toList();
    final epochDay = DateTime.utc(today.year, today.month, today.day)
        .difference(DateTime.utc(1970))
        .inDays;
    return [
      for (var day = 0; day < daysAhead; day++)
        for (var k = 0; k < slots.length; k++)
          () {
            final date = today.add(Duration(days: day));
            final h = pool[hadithIndexFor(epochDay + day, k, slots.length, pool.length)];
            return _Planned(
              id: day * kNotificationIdsPerDay + 94 + k,
              at: DateTime(date.year, date.month, date.day, slots[k] ~/ 60, slots[k] % 60),
              title: h.grade.isEmpty ? tr('حديث وشرحه') : trf('حديث وشرحه ({0})', [h.grade]),
              body: h.text,
              payload: '$kPayloadHadithPrefix${h.id}',
              details: NotificationDetails(
                android: reminderChannel(
                  id: 'hadith_reminders',
                  name: tr('حديث وشرحه'),
                  description: tr('حديث شريف في المواعيد اللي تختارها، والضغط عليه بيفتح الشرح'),
                  banner: _banner,
                  bigText: h.text,
                ),
                iOS: const DarwinNotificationDetails(),
              ),
            );
          }(),
    ];
  }

  Future<List<_Planned>> _ayahReminders(
    DateTime now,
    DateTime today,
    int everyMinutes,
  ) async {
    final QuranData data;
    final List<AyahRef> ayat;
    try {
      data = await QuranRepository.load();
      ayat = await SelectedAyatRepository.load();
    } catch (e) {
      debugPrint('Failed to load ayat for reminders: $e');
      return const [];
    }
    if (ayat.isEmpty) return const [];

    return [
      for (final t in AyahReminderPlan.times(now, daysAhead, everyMinutes))
        () {
          final ref = ayat[reminderIndex(AyahReminderPlan.slotOf(t), ayat.length)];
          final day = DateTime(t.year, t.month, t.day).difference(today).inDays;
          final text = passagePlainText(data, ref);
          return _Planned(
            // 40..68 في كل يوم (أقصى حاجة 29 تذكير في اليوم، كل نص ساعة).
            id: day * kNotificationIdsPerDay + kAyahIdOffset + AyahReminderPlan.indexInDay(t),
            at: t,
            title: ayahRefLabel(ref, data.sura(ref.sura).name),
            body: text,
            details: NotificationDetails(
              android: reminderChannel(
                id: 'ayah_reminders',
                name: tr('تذكير بآية'),
                description: tr('آية من القرآن كل فترة تختارها'),
                banner: _banner,
                bigText: text,
              ),
              iOS: const DarwinNotificationDetails(),
            ),
          );
        }(),
    ];
  }

  Future<void> _schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required NotificationDetails details,
    required AndroidScheduleMode mode,
    String? payload,
  }) async {
    if (!at.isAfter(DateTime.now())) return;
    // بنحوّل الوقت لـ UTC، فمش محتاجين نعرف المنطقة الزمنية للجهاز،
    // والتوقيت الصيفي/الشتوي محسوب تلقائيًا.
    final when = tz.TZDateTime.from(at.toUtc(), tz.UTC);
    try {
      await _plugin.zonedSchedule(
        id: id,
        scheduledDate: when,
        notificationDetails: details,
        androidScheduleMode: mode,
        title: title,
        body: body,
        payload: payload,
      );
    } catch (e) {
      debugPrint('Failed to schedule notification $id: $e');
    }
  }

  /// تفاصيل إشعار دخول الوقت حسب الصوت المختار.
  ///
  /// في أندرويد صوت القناة ما يتغيرش بعد ما تتعمل، فكل صوت ليه قناة لوحده.
  /// [fajr]: لو التسجيل ليه نسخة فجر، بنستخدمها في أذان الفجر (وليها قناة لوحدها).
  static NotificationDetails adhanNotificationDetails(
    AdhanSound sound, {
    bool fajr = false,
  }) {
    switch (sound.kind) {
      case AdhanSoundKind.system:
        return _prayerDetails;
      // ملف من الموبايل مينفعش يبقى صوت إشعار؛ بيتشغّل من خدمة الأذان الكامل.
      case AdhanSoundKind.custom:
        return _prayerDetails;
      case AdhanSoundKind.silent:
        return NotificationDetails(
          android: AndroidNotificationDetails(
            'prayer_adhan_silent',
            tr('الأذان (اهتزاز بس)'),
            channelDescription: tr('تنبيه دخول وقت الصلاة من غير صوت'),
            importance: Importance.high,
            priority: Priority.high,
            playSound: false,
            enableVibration: true,
          ),
          iOS: DarwinNotificationDetails(presentSound: false),
        );
      case AdhanSoundKind.recording:
        final useFajr = fajr && sound.fajrFile != null;
        final file = useFajr ? sound.fajrFile! : sound.file!;
        return NotificationDetails(
          android: AndroidNotificationDetails(
            useFajr ? 'prayer_adhan_${sound.id}_fajr' : 'prayer_adhan_${sound.id}',
            useFajr ? trf('أذان الفجر: {0}', [sound.name]) : trf('الأذان: {0}', [sound.name]),
            channelDescription: tr('تنبيه دخول وقت الصلاة بصوت الأذان'),
            importance: Importance.high,
            priority: Priority.high,
            sound: RawResourceAndroidNotificationSound(file),
            audioAttributesUsage: AudioAttributesUsage.alarm,
          ),
          iOS: DarwinNotificationDetails(sound: '$file.caf'),
        );
    }
  }

  /// يجرّب صوت الأذان المختار دلوقتي.
  Future<void> showAdhanTest(AdhanSound sound) async {
    await init();
    await _plugin.show(
      id: 998,
      title: tr('تجربة صوت الأذان'),
      body: sound.name,
      notificationDetails: adhanNotificationDetails(sound),
    );
  }

  /// للتجربة: إشعار فوري.
  Future<void> showTest(String body) async {
    await init();
    await _plugin.show(
      id: 999,
      title: tr('الصلاح'),
      body: body,
      notificationDetails: _reminderDetails,
    );
  }
}

class _Planned {
  const _Planned({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
    required this.details,
    this.payload,
  });

  final int id;
  final DateTime at;
  final String title;
  final String body;
  final NotificationDetails details;
  final String? payload;
}
