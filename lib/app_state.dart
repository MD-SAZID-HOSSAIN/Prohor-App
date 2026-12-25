import 'package:material_ui/material_ui.dart';

import 'data/settings.dart';

/// Reads the time. Screens take it from here so that tests can set it.
typedef Clock = DateTime Function();

/// The settings, shared with every screen.
class AppState extends ChangeNotifier {
  AppState(this._store) : _settings = _store.load();

  final SettingsStore _store;
  AppSettings? _settings;

  /// Null until the first run is finished.
  AppSettings? get settings => _settings;

  /// Light, dark, or following the phone. Kept apart from the settings, so
  /// that changing it does not reschedule the adhan.
  late final themeMode = ValueNotifier(
    ThemeMode.values.asNameMap()[_store.themeMode] ?? ThemeMode.system,
  );

  /// Takes effect at once; there is nothing to save by hand.
  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode.value = mode;
    await _store.saveThemeMode(mode.name);
  }

  Future<void> save(AppSettings settings) async {
    await _store.save(settings);
    _settings = settings;
    notifyListeners();
  }
}
