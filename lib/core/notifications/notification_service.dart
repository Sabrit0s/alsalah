import 'package:adhan/adhan.dart' show Prayer;
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../features/prayer_times/data/adhan_sounds.dart';
import '../../features/prayer_times/domain/prayer_times_service.dart';
import '../../features/quran/data/quran_repository.dart';
import '../../features/quran/data/selected_ayat_repository.dart';
import '../../features/quran/domain/ayah_selection.dart';
import '../../features/reminders/domain/ayah_reminder_plan.dart';
import '../content/content_repository.dart';
import '../settings/settings_service.dart';
import '../text/personalize.dart';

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

  static const _prayerChannel = AndroidNotificationDetails(
    'prayer_times',
    'مواقيت الصلاة',
    channelDescription: 'تنبيه قبل الأذان وعند دخول وقت الصلاة',
    importance: Importance.high,
    priority: Priority.high,
  );

  static const _reminderChannel = AndroidNotificationDetails(
    'reminders',
    'التذكيرات',
    channelDescription: 'أذكار الصباح والمساء وتذكير الجمعة',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  );

  static const _prayerDetails = NotificationDetails(
    android: _prayerChannel,
    iOS: DarwinNotificationDetails(),
  );

  static const _reminderDetails = NotificationDetails(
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
    );
    _initialized = true;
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

    if (s.hasLocation) {
      final service = PrayerTimesService(s.latitude!, s.longitude!);
      final adhanSound = await AdhanSoundsRepository.byId(s.adhanSound);
      final adhanDetails = adhanNotificationDetails(adhanSound);
      final fajrDetails = adhanNotificationDetails(adhanSound, fajr: true);
      for (var day = 0; day < daysAhead; day++) {
        final date = today.add(Duration(days: day));
        final times = service.timesFor(date);
        final base = day * 100;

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
                title: 'اقترب أذان $name',
                body: '${p.vocative}باقي $mins دقايق على أذان $name 🕌',
                details: _prayerDetails,
              ));
            }
            essential.add(_Planned(
              id: base + i * 2 + 1,
              at: t,
              title: 'حان الآن موعد أذان $name',
              body: '${p.vocative}حيّ على الصلاة 🕌',
              details: prayer == Prayer.fajr ? fajrDetails : adhanDetails,
            ));
            i++;
          }
        }

        if (s.adhkarReminders) {
          essential.add(_Planned(
            id: base + 20,
            at: times.fajr.add(const Duration(minutes: 30)),
            title: 'أذكار الصباح',
            body: 'صباح الخير${p.trailingName}، '
                '${p.pick(male: 'متنساش', female: 'متنسيش')} أذكار الصباح ☀️',
            details: _reminderDetails,
          ));
          essential.add(_Planned(
            id: base + 21,
            at: times.asr.add(const Duration(minutes: 30)),
            title: 'أذكار المساء',
            body: 'مساء الخير${p.trailingName}، وقت أذكار المساء 🌙',
            details: _reminderDetails,
          ));
        }

        if (s.fridayReminder && date.weekday == DateTime.friday) {
          final d = await ContentRepository.dedication();
          essential.add(_Planned(
            id: base + 30,
            at: DateTime(date.year, date.month, date.day, 11),
            title: 'دعوة في يوم الجمعة',
            body: p.pick(male: d.fridayTextMale, female: d.fridayTextFemale),
            details: _reminderDetails,
          ));
        }
      }
    }

    // تذكير الآيات: مش محتاج موقع.
    if (s.ayahReminderHours > 0) {
      optional.addAll(await _ayahReminders(now, today, s.ayahReminderHours));
    }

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
      );
    }
  }

  Future<List<_Planned>> _ayahReminders(
    DateTime now,
    DateTime today,
    int everyHours,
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
      for (final t in AyahReminderPlan.times(now, daysAhead, everyHours))
        () {
          final ref = ayat[reminderIndex(AyahReminderPlan.slotOf(t), ayat.length)];
          final day = DateTime(t.year, t.month, t.day).difference(today).inDays;
          final text = passagePlainText(data, ref);
          return _Planned(
            // 40..54 في كل يوم (أقصى حاجة 15 تذكير في اليوم).
            id: day * 100 + 40 + (t.hour - AyahReminderPlan.dayStartHour).clamp(0, 14),
            at: t,
            title: ayahRefLabel(ref, data.sura(ref.sura).name),
            body: text,
            details: NotificationDetails(
              android: AndroidNotificationDetails(
                'ayah_reminders',
                'تذكير بآية',
                channelDescription: 'آية من القرآن كل فترة تختارها',
                importance: Importance.defaultImportance,
                priority: Priority.defaultPriority,
                styleInformation: BigTextStyleInformation(text),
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
      case AdhanSoundKind.silent:
        return const NotificationDetails(
          android: AndroidNotificationDetails(
            'prayer_adhan_silent',
            'الأذان (اهتزاز بس)',
            channelDescription: 'تنبيه دخول وقت الصلاة من غير صوت',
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
            useFajr ? 'أذان الفجر: ${sound.name}' : 'الأذان: ${sound.name}',
            channelDescription: 'تنبيه دخول وقت الصلاة بصوت الأذان',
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
      title: 'تجربة صوت الأذان',
      body: sound.name,
      notificationDetails: adhanNotificationDetails(sound),
    );
  }

  /// للتجربة: إشعار فوري.
  Future<void> showTest(String body) async {
    await init();
    await _plugin.show(
      id: 999,
      title: 'الصلاح',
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
  });

  final int id;
  final DateTime at;
  final String title;
  final String body;
  final NotificationDetails details;
}
