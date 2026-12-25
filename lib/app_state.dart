import 'package:flutter/foundation.dart';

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

  Future<void> save(AppSettings settings) async {
    await _store.save(settings);
    _settings = settings;
    notifyListeners();
  }
}
