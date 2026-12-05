import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController extends ChangeNotifier {
  static const _preferenceKey = 'app_theme_mode';

  ThemeController([this._mode = ThemeMode.system]);

  ThemeMode _mode;
  Future<void> _pendingWrite = Future.value();

  ThemeMode get mode => _mode;

  static Future<ThemeMode> loadMode() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      return switch (preferences.getString(_preferenceKey)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    } catch (_) {
      debugPrint('Preferensi tema tidak dapat dibaca.');
      return ThemeMode.system;
    }
  }

  Future<void> setMode(ThemeMode mode) {
    if (_mode == mode) return _pendingWrite;
    _mode = mode;
    _pendingWrite = _pendingWrite.then((_) async {
      try {
        final preferences = await SharedPreferences.getInstance();
        if (!await preferences.setString(_preferenceKey, mode.name)) {
          debugPrint('Preferensi tema tidak dapat disimpan.');
        }
      } catch (_) {
        debugPrint('Preferensi tema tidak dapat disimpan.');
      }
    });
    notifyListeners();
    return _pendingWrite;
  }
}
