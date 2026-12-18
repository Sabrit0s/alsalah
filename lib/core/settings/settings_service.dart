import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum Gender { male, female }

/// كل إعدادات المستخدم. تُخزّن على الجهاز فقط ولا تُرسل لأي مكان.
class SettingsService extends ChangeNotifier {
  SettingsService._(this._prefs);

  static late final SettingsService instance;

  static Future<void> init() async {
    instance = SettingsService._(await SharedPreferences.getInstance());
  }

  final SharedPreferences _prefs;

  static const _kOnboarded = 'onboarded';
  static const _kName = 'user_name';
  static const _kGender = 'user_gender';
  static const _kLat = 'location_lat';
  static const _kLng = 'location_lng';
  static const _kCity = 'location_city';
  static const _kPrayerAlerts = 'notif_prayer';
  static const _kPreAdhanMinutes = 'notif_pre_adhan_minutes';
  static const _kAdhkar = 'notif_adhkar';
  static const _kFriday = 'notif_friday';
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

  // ---------- الإشعارات ----------
  bool get prayerAlerts => _prefs.getBool(_kPrayerAlerts) ?? true;
  Future<void> setPrayerAlerts(bool v) => _setBool(_kPrayerAlerts, v);

  int get preAdhanMinutes => _prefs.getInt(_kPreAdhanMinutes) ?? 10;
  Future<void> setPreAdhanMinutes(int v) async {
    await _prefs.setInt(_kPreAdhanMinutes, v);
    notifyListeners();
  }

  bool get adhkarReminders => _prefs.getBool(_kAdhkar) ?? true;
  Future<void> setAdhkarReminders(bool v) => _setBool(_kAdhkar, v);

  bool get fridayReminder => _prefs.getBool(_kFriday) ?? true;
  Future<void> setFridayReminder(bool v) => _setBool(_kFriday, v);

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
