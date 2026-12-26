import '../../features/prayer_times/domain/prayer_calc_config.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../i18n/tr.dart';

import '../../features/hijri/domain/hijri_date.dart' show clampHijriAdjust;
import '../../features/adhkar/domain/short_dhikr.dart';
import '../../features/khatma/domain/khatma_plan.dart';

enum Gender { male, female }

/// كل إعدادات المستخدم. تُخزّن على الجهاز فقط ولا تُرسل لأي مكان.
class SettingsService extends ChangeNotifier {
  SettingsService._(this._prefs);

  static late final SettingsService instance;

  static Future<void> init() async {
    instance = SettingsService._(await SharedPreferences.getInstance());
    AppLang.english.value = instance._prefs.getString(_kLanguage) == 'en';
    PrayerCalcConfig.active = instance.prayerCalc;
  }

  final SharedPreferences _prefs;

  // ---------- النسخة الاحتياطية ----------

  /// كل الإعدادات والبيانات (العلامات والختمة وسجل الصلوات وقوايم التشغيل…)
  /// في Map واحدة، علشان تتحفظ في ملف لو المستخدم غيّر الموبايل.
  Map<String, Object> exportAll() => {
        for (final k in _prefs.getKeys())
          if (_prefs.get(k) case final Object v)
            k: switch (v) {
              final bool b => {'t': 'b', 'v': b},
              final int i => {'t': 'i', 'v': i},
              final double d => {'t': 'd', 'v': d},
              final List<String> l => {'t': 'l', 'v': l},
              _ => {'t': 's', 'v': v.toString()},
            },
      };

  /// بيرجّع الإعدادات من نسخة احتياطية. بيرجع عدد اللي اترجع.
  Future<int> importAll(Map<String, dynamic> data) async {
    var n = 0;
    for (final e in data.entries) {
      final m = e.value;
      if (m is! Map) continue;
      final v = m['v'];
      switch (m['t']) {
        case 'b' when v is bool:
          await _prefs.setBool(e.key, v);
        case 'i' when v is int:
          await _prefs.setInt(e.key, v);
        case 'd' when v is num:
          await _prefs.setDouble(e.key, v.toDouble());
        case 'l' when v is List:
          await _prefs.setStringList(e.key, [for (final x in v) '$x']);
        case 's' when v is String:
          await _prefs.setString(e.key, v);
        default:
          continue;
      }
      n++;
    }
    AppLang.english.value = _prefs.getString(_kLanguage) == 'en';
    PrayerCalcConfig.active = prayerCalc;
    notifyListeners();
    return n;
  }

  static const _kOnboarded = 'onboarded';
  static const _kName = 'user_name';
  static const _kGender = 'user_gender';
  static const _kLat = 'location_lat';
  static const _kLng = 'location_lng';
  static const _kCity = 'location_city';
  static const _kAutoLocation = 'location_auto';
  static const _kPrayerCalc = 'prayer_calc';
  static const _kPrayerAlerts = 'notif_prayer';
  static const _kPreAdhanMinutes = 'notif_pre_adhan_minutes';
  static const _kAdhkar = 'notif_adhkar'; // قديم: مفتاح واحد للصباح والمساء
  static const _kAdhkarMorning = 'notif_adhkar_morning';
  static const _kAdhkarEvening = 'notif_adhkar_evening';
  static const _kDhikrEveryMinutes = 'notif_dhikr_every_minutes';
  static const _kReminderBanner = 'notif_reminder_banner';
  static const _kBatteryTipDismissed = 'battery_tip_dismissed';
  static const _kTafsirId = 'tafsir_id';
  static const _kTajweed = 'quran_tajweed_colors';
  static const _kDhikrPhrases = 'notif_dhikr_phrases';
  static const _kFriday = 'notif_friday';
  static const _kRamadan = 'notif_ramadan';
  static const _kAyahEveryHours = 'notif_ayah_every_hours'; // قديم، بالساعات
  static const _kAyahEveryMinutes = 'notif_ayah_every_minutes';
  static const _kAdhanSound = 'notif_adhan_sound';
  static const _kCustomAdhanPath = 'custom_adhan_path';
  static const _kCustomAdhanName = 'custom_adhan_name';
  static const _kCustomFajrPath = 'custom_adhan_fajr_path';
  static const _kCustomFajrName = 'custom_adhan_fajr_name';
  static const _kThemeMode = 'app_theme_mode';
  static const _kLanguage = 'app_language';
  static const _kHijriAdjust = 'hijri_adjust_days';
  static const _kQuranLastSura = 'quran_last_sura';
  static const _kQuranLastAya = 'quran_last_aya';
  static const _kQuranBookmarks = 'quran_bookmarks';
  static const _kQuranFontSize = 'quran_font_size';
  static const _kQuranShowTafsir = 'quran_show_tafsir';
  static const _kQuranLastPage = 'quran_last_page';
  static const _kQuranPageMode = 'quran_page_mode';
  static const _kKhatmaStart = 'khatma_start';
  static const _kKhatmaDays = 'khatma_days';
  static const _kKhatmaLastPage = 'khatma_last_page';
  static const _kKhatmaCompleted = 'khatma_completed';
  static const _kKhatmaReminderHour = 'khatma_reminder_hour';
  static const _kQuranShowTranslation = 'quran_show_translation';
  static const _kReciter = 'audio_reciter';
  static const _kWifiOnly = 'audio_wifi_only';
  static const _kPendingDownloads = 'audio_pending_downloads';
  static const _kPlaylists = 'audio_playlists';
  static const _kListenResume = 'audio_resume';
  static const _kMosquesConsent = 'mosques_consent';
  static const _kPrayerLog = 'prayer_log';
  static const _kFastingReminder = 'notif_fasting';
  static const _kFastingKinds = 'notif_fasting_kinds';
  static const _kZakat = 'zakat_inputs';
  static const _kHadithReminder = 'notif_hadith';
  static const _kHadithTimes = 'notif_hadith_times';
  static const _kTasbihTotal = 'tasbih_total';
  static const _kTasbihPhrase = 'tasbih_phrase';
  static const _kTasbihTarget = 'tasbih_target';

  // ---------- الترحيب ----------
  bool get onboarded => _prefs.getBool(_kOnboarded) ?? false;
  Future<void> setOnboarded() async {
    await _prefs.setBool(_kOnboarded, true);
    notifyListeners();
  }

  // ---------- الاسم والنوع ----------
  String? get userName {
    final n = _prefs.getString(_kName)?.trim();
    return (n == null || n.isEmpty) ? null : n;
  }

  Future<void> setUserName(String? name) async {
    final n = name?.trim() ?? '';
    if (n.isEmpty) {
      await _prefs.remove(_kName);
    } else {
      await _prefs.setString(_kName, n);
    }
    notifyListeners();
  }

  Gender? get gender => switch (_prefs.getString(_kGender)) {
        'male' => Gender.male,
        'female' => Gender.female,
        _ => null,
      };

  Future<void> setGender(Gender? g) async {
    if (g == null) {
      await _prefs.remove(_kGender);
    } else {
      await _prefs.setString(_kGender, g.name);
    }
    notifyListeners();
  }

  // ---------- الموقع ----------
  double? get latitude => _prefs.getDouble(_kLat);
  double? get longitude => _prefs.getDouble(_kLng);
  String? get cityName => _prefs.getString(_kCity);
  bool get hasLocation => latitude != null && longitude != null;

  Future<void> setLocation({
    required double latitude,
    required double longitude,
    String? cityName,
  }) async {
    await _prefs.setDouble(_kLat, latitude);
    await _prefs.setDouble(_kLng, longitude);
    if (cityName == null) {
      await _prefs.remove(_kCity);
    } else {
      await _prefs.setString(_kCity, cityName);
    }
    notifyListeners();
  }

  /// تحديث الموقع لوحده لما المستخدم يفتح التطبيق في مكان بعيد (بإذن الموقع اللي اداه قبل كده).
  bool get autoLocation => _prefs.getBool(_kAutoLocation) ?? true;
  Future<void> setAutoLocation(bool v) => _setBool(_kAutoLocation, v);

  // ---------- الإشعارات ----------
  bool get prayerAlerts => _prefs.getBool(_kPrayerAlerts) ?? true;
  Future<void> setPrayerAlerts(bool v) => _setBool(_kPrayerAlerts, v);

  int get preAdhanMinutes => _prefs.getInt(_kPreAdhanMinutes) ?? 10;
  Future<void> setPreAdhanMinutes(int v) async {
    await _prefs.setInt(_kPreAdhanMinutes, v);
    notifyListeners();
  }

  /// تذكير أذكار الصباح والمساء، كل واحد لوحده.
  /// النسخ القديمة كان ليها مفتاح واحد للاتنين، فبنبدأ منه.
  bool get morningAdhkar =>
      _prefs.getBool(_kAdhkarMorning) ?? _prefs.getBool(_kAdhkar) ?? true;
  Future<void> setMorningAdhkar(bool v) => _setBool(_kAdhkarMorning, v);

  bool get eveningAdhkar =>
      _prefs.getBool(_kAdhkarEvening) ?? _prefs.getBool(_kAdhkar) ?? true;
  Future<void> setEveningAdhkar(bool v) => _setBool(_kAdhkarEvening, v);

  /// تذكير بذكر قصير في نص اليوم كل كام دقيقة (0 = مقفول).
  int get dhikrReminderMinutes => _prefs.getInt(_kDhikrEveryMinutes) ?? 0;

  /// طريقة حساب المواقيت ومذهب العصر والتعديلات.
  PrayerCalcConfig get prayerCalc => PrayerCalcConfig.decode(_prefs.getString(_kPrayerCalc));

  Future<void> setPrayerCalc(PrayerCalcConfig c) async {
    await _prefs.setString(_kPrayerCalc, c.encode());
    PrayerCalcConfig.active = c;
    notifyListeners();
  }

  /// تذكير الآية والذكر والحديث بينزل كشريط من فوق الشاشة (أولوية عالية).
  bool get reminderBanner => _prefs.getBool(_kReminderBanner) ?? true;

  Future<void> setReminderBanner(bool v) async {
    await _prefs.setBool(_kReminderBanner, v);
    notifyListeners();
  }

  /// ألوان أحكام التجويد في المصحف.
  bool get tajweedColors => _prefs.getBool(_kTajweed) ?? false;

  Future<void> setTajweedColors(bool v) async {
    await _prefs.setBool(_kTajweed, v);
    notifyListeners();
  }

  /// التفسير اللي بيظهر في ورقة الآية ('muyassar' أو تفسير متحمّل زي 'ar.saadi').
  String get tafsirId => _prefs.getString(_kTafsirId) ?? 'muyassar';

  Future<void> setTafsirId(String v) async {
    await _prefs.setString(_kTafsirId, v);
    notifyListeners();
  }

  /// المستخدم قفل كارت "البطارية" من الرئيسية (بيفضل موجود في الإعدادات).
  bool get batteryTipDismissed => _prefs.getBool(_kBatteryTipDismissed) ?? false;

  Future<void> setBatteryTipDismissed(bool v) async {
    await _prefs.setBool(_kBatteryTipDismissed, v);
    notifyListeners();
  }
  Future<void> setDhikrReminderMinutes(int v) async {
    await _prefs.setInt(_kDhikrEveryMinutes, v);
    notifyListeners();
  }

  /// الأذكار اللي تتبعت (أرقامها في [kShortDhikr]). الافتراضي: كلهم.
  List<int> get dhikrPhrases {
    final all = [for (var i = 0; i < kShortDhikr.length; i++) i];
    final saved = _prefs.getStringList(_kDhikrPhrases);
    if (saved == null) return all;
    final picked = {
      for (final v in saved)
        if (int.tryParse(v) case final i? when i >= 0 && i < kShortDhikr.length) i,
    }.toList()
      ..sort();
    return picked.isEmpty ? all : picked;
  }

  Future<void> setDhikrPhrases(List<int> v) async {
    await _prefs.setStringList(_kDhikrPhrases, [for (final i in v) '$i']);
    notifyListeners();
  }

  /// تذكير السحور والفطار (بيشتغل في أيام رمضان بس).
  bool get ramadanReminders => _prefs.getBool(_kRamadan) ?? true;
  Future<void> setRamadanReminders(bool v) => _setBool(_kRamadan, v);

  bool get fridayReminder => _prefs.getBool(_kFriday) ?? true;
  Future<void> setFridayReminder(bool v) => _setBool(_kFriday, v);

  /// صوت تنبيه دخول وقت الصلاة (id من content/adhan/sounds.json).
  /// اللي ما اختارش صوت بيسمع أذان الحرم (قرار 90).
  String get adhanSound => _prefs.getString(_kAdhanSound) ?? 'haram_1';
  Future<void> setAdhanSound(String id) async {
    await _prefs.setString(_kAdhanSound, id);
    notifyListeners();
  }

  /// ملف أذان اختاره المستخدم من موبايله (اتنسخ جوه ملفات التطبيق)، ونسخة الفجر لو اختارها.
  String? get customAdhanPath => _prefs.getString(_kCustomAdhanPath);
  String? get customAdhanName => _prefs.getString(_kCustomAdhanName);
  String? get customFajrPath => _prefs.getString(_kCustomFajrPath);
  String? get customFajrName => _prefs.getString(_kCustomFajrName);

  Future<void> setCustomAdhan({required bool fajr, String? path, String? name}) async {
    final kp = fajr ? _kCustomFajrPath : _kCustomAdhanPath;
    final kn = fajr ? _kCustomFajrName : _kCustomAdhanName;
    if (path == null) {
      await _prefs.remove(kp);
      await _prefs.remove(kn);
    } else {
      await _prefs.setString(kp, path);
      await _prefs.setString(kn, name ?? '');
    }
    notifyListeners();
  }

  /// شكل التطبيق: 'system' (حسب الموبايل) أو 'light' أو 'dark'.
  String get themeMode => themeModeListenable.value;

  /// منفصل عن باقي الإعدادات عشان التطبيق كله يتبني تاني لما الوضع يتغير بس.
  late final ValueNotifier<String> themeModeListenable =
      ValueNotifier(_prefs.getString(_kThemeMode) ?? 'system');

  /// لغة الواجهة: 'ar' أو 'en'. المحتوى الديني بيفضل بالعربي في الحالتين.
  String get language => AppLang.isEnglish ? 'en' : 'ar';

  Future<void> setLanguage(String lang) async {
    await _prefs.setString(_kLanguage, lang);
    AppLang.english.value = lang == 'en';
    notifyListeners();
  }

  Future<void> setThemeMode(String mode) async {
    await _prefs.setString(_kThemeMode, mode);
    themeModeListenable.value = mode;
    notifyListeners();
  }

  /// تظبيط التاريخ الهجري بالأيام (من −2 لـ +2) عشان يطابق الرؤية المعلنة.
  int get hijriAdjust => clampHijriAdjust(_prefs.getInt(_kHijriAdjust) ?? 0);
  Future<void> setHijriAdjust(int days) async {
    await _prefs.setInt(_kHijriAdjust, clampHijriAdjust(days));
    notifyListeners();
  }

  /// تذكير بآية كل كام دقيقة (0 = مقفول، وأقل حاجة 30).
  /// النسخ القديمة كانت بتحفظ بالساعات، فبنحوّلها.
  int get ayahReminderMinutes =>
      _prefs.getInt(_kAyahEveryMinutes) ??
      (_prefs.getInt(_kAyahEveryHours) ?? 0) * 60;
  Future<void> setAyahReminderMinutes(int v) async {
    await _prefs.setInt(_kAyahEveryMinutes, v);
    await _prefs.remove(_kAyahEveryHours);
    notifyListeners();
  }

  /// تحميلات التلاوة اللي ما خلصتش، عشان تكمّل لما التطبيق يتفتح تاني.
  List<String> get pendingDownloads =>
      _prefs.getStringList(_kPendingDownloads) ?? const [];
  Future<void> setPendingDownloads(List<String> v) =>
      _prefs.setStringList(_kPendingDownloads, v);

  // ---------- المصحف ----------
  int? get quranLastSura => _prefs.getInt(_kQuranLastSura);
  int? get quranLastAya => _prefs.getInt(_kQuranLastAya);

  Future<void> setQuranLastRead(int sura, int aya) async {
    await _prefs.setInt(_kQuranLastSura, sura);
    await _prefs.setInt(_kQuranLastAya, aya);
    notifyListeners();
  }

  /// العلامات المرجعية بصيغة "سورة:آية".
  List<String> get quranBookmarks =>
      _prefs.getStringList(_kQuranBookmarks) ?? const [];

  bool isBookmarked(int sura, int aya) =>
      quranBookmarks.contains('$sura:$aya');

  Future<void> toggleBookmark(int sura, int aya) async {
    final key = '$sura:$aya';
    final list = [...quranBookmarks];
    list.contains(key) ? list.remove(key) : list.insert(0, key);
    await _prefs.setStringList(_kQuranBookmarks, list);
    notifyListeners();
  }

  double get quranFontSize => _prefs.getDouble(_kQuranFontSize) ?? 26;
  Future<void> setQuranFontSize(double v) => _prefs.setDouble(_kQuranFontSize, v);

  /// آخر صفحة اتفتحت في عرض المصحف بالصفحات.
  int get quranLastPage => _prefs.getInt(_kQuranLastPage) ?? 1;

  /// طريقة القراية: صفحات المصحف زي المطبوع (الافتراضي)، أو آيات متصلة.
  bool get quranPageMode => _prefs.getBool(_kQuranPageMode) ?? true;

  Future<void> setQuranPageMode(bool v) async {
    await _prefs.setBool(_kQuranPageMode, v);
    notifyListeners();
  }
  Future<void> setQuranLastPage(int v) => _prefs.setInt(_kQuranLastPage, v);

  // ---------- الختمة ----------
  /// خطة الختمة الحالية (null = مفيش).
  KhatmaPlan? get khatma {
    final start = DateTime.tryParse(_prefs.getString(_kKhatmaStart) ?? '');
    final days = _prefs.getInt(_kKhatmaDays);
    if (start == null || days == null || days <= 0) return null;
    return KhatmaPlan(
      start: start,
      days: days,
      lastPage: _prefs.getInt(_kKhatmaLastPage) ?? 0,
    );
  }

  Future<void> startKhatma(int days, {DateTime? today}) async {
    final t = today ?? DateTime.now();
    await _prefs.setString(
      _kKhatmaStart,
      DateTime(t.year, t.month, t.day).toIso8601String(),
    );
    await _prefs.setInt(_kKhatmaDays, days);
    await _prefs.setInt(_kKhatmaLastPage, 0);
    notifyListeners();
  }

  /// يسجّل إنه قرا لحد صفحة [page]. لو خلص المصحف بيزوّد عدد الختمات.
  Future<void> setKhatmaProgress(int page) async {
    final plan = khatma;
    if (plan == null) return;
    final before = plan.finished;
    final p = page.clamp(0, KhatmaPlan.totalPages);
    await _prefs.setInt(_kKhatmaLastPage, p);
    if (!before && p >= KhatmaPlan.totalPages) {
      await _prefs.setInt(_kKhatmaCompleted, khatmaCompleted + 1);
    }
    notifyListeners();
  }

  Future<void> stopKhatma() async {
    await _prefs.remove(_kKhatmaStart);
    await _prefs.remove(_kKhatmaDays);
    await _prefs.remove(_kKhatmaLastPage);
    notifyListeners();
  }

  /// عدد الختمات اللي خلصت.
  int get khatmaCompleted => _prefs.getInt(_kKhatmaCompleted) ?? 0;

  /// ساعة تذكير الورد (-1 = مقفول).
  int get khatmaReminderHour => _prefs.getInt(_kKhatmaReminderHour) ?? 21;
  Future<void> setKhatmaReminderHour(int v) async {
    await _prefs.setInt(_kKhatmaReminderHour, v);
    notifyListeners();
  }

  /// عرض التفسير الميسر / الترجمة الإنجليزية تحت كل آية في القراءة.
  bool get quranShowTafsir => _prefs.getBool(_kQuranShowTafsir) ?? false;
  Future<void> setQuranShowTafsir(bool v) => _prefs.setBool(_kQuranShowTafsir, v);
  bool get quranShowTranslation => _prefs.getBool(_kQuranShowTranslation) ?? false;
  Future<void> setQuranShowTranslation(bool v) =>
      _prefs.setBool(_kQuranShowTranslation, v);

  // ---------- التلاوة ----------
  String get reciterId => _prefs.getString(_kReciter) ?? 'husary';
  Future<void> setReciterId(String id) async {
    await _prefs.setString(_kReciter, id);
    notifyListeners();
  }

  /// التحميل على الواي فاي بس (مفعّل افتراضيًا عشان باقة المستخدم).
  bool get wifiOnly => _prefs.getBool(_kWifiOnly) ?? true;
  Future<void> setWifiOnly(bool v) => _setBool(_kWifiOnly, v);

  /// قوايم التشغيل اللي المستخدم عملها (JSON).
  String? get playlistsJson => _prefs.getString(_kPlaylists);
  Future<void> setPlaylistsJson(String v) => _prefs.setString(_kPlaylists, v);

  /// آخر مكان في الاستماع، عشان "كمّل" (JSON).
  String? get listenResumeJson => _prefs.getString(_kListenResume);
  Future<void> setListenResumeJson(String? v) => v == null
      ? _prefs.remove(_kListenResume)
      : _prefs.setString(_kListenResume, v);

  /// المستخدم وافق إن موقعه (مقرّب) يتبعت لـ OpenStreetMap عشان أقرب مسجد.
  bool get mosquesConsent => _prefs.getBool(_kMosquesConsent) ?? false;
  Future<void> setMosquesConsent(bool v) => _setBool(_kMosquesConsent, v);

  // ---------- متابعة الصلوات ----------
  String? get prayerLogJson => _prefs.getString(_kPrayerLog);
  Future<void> setPrayerLogJson(String v) async {
    await _prefs.setString(_kPrayerLog, v);
    notifyListeners();
  }

  // ---------- صيام التطوع ----------
  bool get fastingReminder => _prefs.getBool(_kFastingReminder) ?? false;
  Future<void> setFastingReminder(bool v) => _setBool(_kFastingReminder, v);

  /// أنواع الصيام اللي المستخدم عايز تذكير بيها (أسماء FastKind)، والافتراضي كلهم.
  List<String>? get fastingKinds => _prefs.getStringList(_kFastingKinds);
  Future<void> setFastingKinds(List<String> v) async {
    await _prefs.setStringList(_kFastingKinds, v);
    notifyListeners();
  }

  // ---------- الزكاة ----------
  String? get zakatJson => _prefs.getString(_kZakat);
  Future<void> setZakatJson(String v) => _prefs.setString(_kZakat, v);

  // ---------- حديث اليوم ----------
  bool get hadithReminder => _prefs.getBool(_kHadithReminder) ?? false;
  Future<void> setHadithReminder(bool v) => _setBool(_kHadithReminder, v);

  /// مواعيد إشعار الحديث بالدقايق من أول اليوم (افتراضي 1 الضهر).
  List<int> get hadithTimes {
    final saved = _prefs.getStringList(_kHadithTimes);
    if (saved == null) return const [13 * 60];
    final v = [
      for (final t in saved)
        if (int.tryParse(t) case final m? when m >= 0 && m < 24 * 60) m,
    ]..sort();
    return v.toSet().toList();
  }

  Future<void> setHadithTimes(List<int> v) async {
    await _prefs.setStringList(_kHadithTimes, [for (final m in v) '$m']);
    notifyListeners();
  }

  // ---------- السبحة ----------
  int get tasbihTotal => _prefs.getInt(_kTasbihTotal) ?? 0;
  Future<void> setTasbihTotal(int v) => _prefs.setInt(_kTasbihTotal, v);

  int get tasbihPhrase => _prefs.getInt(_kTasbihPhrase) ?? 0;
  Future<void> setTasbihPhrase(int v) => _prefs.setInt(_kTasbihPhrase, v);

  /// 0 = بدون هدف.
  int get tasbihTarget => _prefs.getInt(_kTasbihTarget) ?? 33;
  Future<void> setTasbihTarget(int v) => _prefs.setInt(_kTasbihTarget, v);

  Future<void> _setBool(String key, bool v) async {
    await _prefs.setBool(key, v);
    notifyListeners();
  }
}
