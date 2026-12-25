import 'dart:convert';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// Starting minute adjustments for a new setup. They bring the Karachi method
/// within 2 minutes of the Islamic Foundation's Dhaka timetable, which adds a
/// safety margin after noon and sunset. The user can change them.
const islamicFoundationMargins = {PrayerSlot.dhuhr: 2, PrayerSlot.maghrib: 3};

/// Everything the user chooses. Kept until they change it.
@immutable
class AppSettings {
  const AppSettings({
    required this.locationName,
    required this.latitude,
    required this.longitude,
    required this.timeZone,
    this.method = CalculationMethod.karachi,
    this.madhab = Madhab.hanafi,
    this.adjustments = const {},
    this.adhanEnabled = true,
  });

  factory AppSettings.fromJson(Map<String, Object?> json) {
    final adjustments = json['adjustments'] as Map<String, Object?>;
    return AppSettings(
      locationName: json['locationName'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      timeZone: json['timeZone'] as String,
      method: CalculationMethod.values.byName(json['method'] as String),
      madhab: Madhab.values.byName(json['madhab'] as String),
      adjustments: {
        for (final entry in adjustments.entries)
          PrayerSlot.values.byName(entry.key): entry.value as int,
      },
      // Settings saved before adhan could be switched off have no entry.
      adhanEnabled: json['adhanEnabled'] as bool? ?? true,
    );
  }

  /// A district name, or a label for a typed-in position.
  final String locationName;
  final double latitude;
  final double longitude;

  /// IANA name. Times are shown in this zone, not the phone's current one.
  final String timeZone;
  final CalculationMethod method;
  final Madhab madhab;

  /// Minutes added to or taken from each prayer.
  final Map<PrayerSlot, int> adjustments;

  /// Off means a silent message at prayer times instead of the adhan.
  final bool adhanEnabled;

  Map<String, Object> toJson() => {
    'locationName': locationName,
    'latitude': latitude,
    'longitude': longitude,
    'timeZone': timeZone,
    'method': method.name,
    'madhab': madhab.name,
    'adjustments': {
      for (final entry in adjustments.entries) entry.key.name: entry.value,
    },
    'adhanEnabled': adhanEnabled,
  };

  AppSettings copyWith({
    String? locationName,
    double? latitude,
    double? longitude,
    String? timeZone,
    CalculationMethod? method,
    Madhab? madhab,
    Map<PrayerSlot, int>? adjustments,
    bool? adhanEnabled,
  }) => AppSettings(
    locationName: locationName ?? this.locationName,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    timeZone: timeZone ?? this.timeZone,
    method: method ?? this.method,
    madhab: madhab ?? this.madhab,
    adjustments: adjustments ?? this.adjustments,
    adhanEnabled: adhanEnabled ?? this.adhanEnabled,
  );

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.locationName == locationName &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.timeZone == timeZone &&
      other.method == method &&
      other.madhab == madhab &&
      other.adhanEnabled == adhanEnabled &&
      mapEquals(other.adjustments, adjustments);

  @override
  int get hashCode =>
      Object.hash(locationName, latitude, longitude, timeZone, method, madhab);
}

/// Saves the settings in shared preferences.
class SettingsStore {
  SettingsStore._(this._prefs);

  static const _key = 'settings';
  static const _untilKey = 'scheduledUntil';
  static const _testKey = 'testAt';
  static const _exportKey = 'lastExport';
  static const _budgetKey = 'budgets';
  static const _themeKey = 'theme';
  final SharedPreferencesWithCache _prefs;

  static Future<SettingsStore> open() async => SettingsStore._(
    await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {
          _key,
          _untilKey,
          _testKey,
          _exportKey,
          _budgetKey,
          _themeKey,
        },
      ),
    ),
  );

  /// The date of the last scheduled adhan.
  DateTime? get scheduledUntil => _date(_untilKey);

  Future<void> saveScheduledUntil(DateTime? date) => date == null
      ? _prefs.remove(_untilKey)
      : _prefs.setString(_untilKey, date.toIso8601String());

  /// When the test adhan is due. A past value is simply ignored.
  DateTime? get testAt => _date(_testKey);

  Future<void> saveTestAt(DateTime time) =>
      _prefs.setString(_testKey, time.toIso8601String());

  /// When the user last saved a backup.
  DateTime? get lastExport => _date(_exportKey);

  Future<void> saveLastExport(DateTime time) =>
      _prefs.setString(_exportKey, time.toIso8601String());

  /// Monthly budgets in paisa, keyed by the 'YYYY-MM' they start in.
  Map<String, int> get budgets {
    final text = _prefs.getString(_budgetKey);
    if (text == null) return {};
    return (jsonDecode(text) as Map<String, Object?>).cast<String, int>();
  }

  Future<void> saveBudgets(Map<String, int> budgets) =>
      _prefs.setString(_budgetKey, jsonEncode(budgets));

  /// The name of the chosen theme mode, if one was chosen.
  String? get themeMode => _prefs.getString(_themeKey);

  Future<void> saveThemeMode(String name) => _prefs.setString(_themeKey, name);

  DateTime? _date(String key) {
    final text = _prefs.getString(key);
    return text == null ? null : DateTime.parse(text);
  }

  /// Null before the first run is finished.
  AppSettings? load() {
    final text = _prefs.getString(_key);
    if (text == null) return null;
    return AppSettings.fromJson(jsonDecode(text) as Map<String, Object?>);
  }

  Future<void> save(AppSettings settings) =>
      _prefs.setString(_key, jsonEncode(settings.toJson()));
}
