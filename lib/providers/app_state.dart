import 'package:flutter/material.dart';

/// Global app state provider using ChangeNotifier.
///
/// Currently manages theme mode only. Currency and auth state
/// are handled by dedicated services (CurrencyService, AuthService).
class AppState extends ChangeNotifier {
  // Theme mode
  ThemeMode _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    notifyListeners();
  }

  void toggleTheme() {
    _themeMode = _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
  }
}
