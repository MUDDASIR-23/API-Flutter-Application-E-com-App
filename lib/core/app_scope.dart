import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/sath_repository.dart';

/// Small, simple settings holder (theme preference). Persisted locally.
class AppSettings extends ChangeNotifier {
  AppSettings(this._prefs) {
    final stored = _prefs.getString(_themeKey);
    _themeMode = switch (stored) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
  }

  static const String _themeKey = 'sath_theme_mode';
  static const String _onboardingKey = 'sath_onboarding_seen';

  final SharedPreferences _prefs;
  late ThemeMode _themeMode;

  ThemeMode get themeMode => _themeMode;

  bool get onboardingSeen => _prefs.getBool(_onboardingKey) ?? false;

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    await _prefs.setString(_themeKey, mode.name);
  }

  Future<void> markOnboardingSeen() async {
    await _prefs.setBool(_onboardingKey, true);
    notifyListeners();
  }
}

/// Makes the repository and settings available to every screen without any
/// third-party state management package.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.repository,
    required this.settings,
    required super.child,
  });

  final SathRepository repository;
  final AppSettings settings;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope is missing above this context');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      repository != oldWidget.repository || settings != oldWidget.settings;
}
