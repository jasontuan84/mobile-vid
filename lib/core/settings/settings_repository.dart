import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_language.dart';

/// A snapshot of every user setting.
@immutable
class AppSettings {
  const AppSettings({
    this.language = AppLanguage.fallback,
    this.themeMode = ThemeMode.system,
    this.useDynamicColor = true,
  });

  final AppLanguage language;
  final ThemeMode themeMode;
  final bool useDynamicColor;

  AppSettings copyWith({
    AppLanguage? language,
    ThemeMode? themeMode,
    bool? useDynamicColor,
  }) => AppSettings(
    language: language ?? this.language,
    themeMode: themeMode ?? this.themeMode,
    useDynamicColor: useDynamicColor ?? this.useDynamicColor,
  );

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.language == language &&
      other.themeMode == themeMode &&
      other.useDynamicColor == useDynamicColor;

  @override
  int get hashCode => Object.hash(language, themeMode, useDynamicColor);
}

/// Loads and saves [AppSettings].
abstract interface class SettingsRepository {
  Future<AppSettings> load();
  Future<void> save(AppSettings settings);
}

/// Keeps settings on the device with shared_preferences.
class SharedPreferencesSettingsRepository implements SettingsRepository {
  SharedPreferencesSettingsRepository._(this._prefs);

  static const _languageKey = 'settings.language';
  static const _themeModeKey = 'settings.themeMode';
  static const _dynamicColorKey = 'settings.dynamicColor';

  final SharedPreferencesWithCache _prefs;

  static Future<SharedPreferencesSettingsRepository> create() async {
    final prefs = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {_languageKey, _themeModeKey, _dynamicColorKey},
      ),
    );
    return SharedPreferencesSettingsRepository._(prefs);
  }

  @override
  Future<AppSettings> load() async {
    const defaults = AppSettings();
    final themeName = _prefs.getString(_themeModeKey);
    return AppSettings(
      language: AppLanguage.fromCode(_prefs.getString(_languageKey)),
      themeMode: ThemeMode.values.firstWhere(
        (mode) => mode.name == themeName,
        orElse: () => defaults.themeMode,
      ),
      useDynamicColor:
          _prefs.getBool(_dynamicColorKey) ?? defaults.useDynamicColor,
    );
  }

  @override
  Future<void> save(AppSettings settings) async {
    await _prefs.setString(_languageKey, settings.language.code);
    await _prefs.setString(_themeModeKey, settings.themeMode.name);
    await _prefs.setBool(_dynamicColorKey, settings.useDynamicColor);
  }
}

/// Keeps settings in memory only. Used by tests.
class InMemorySettingsRepository implements SettingsRepository {
  InMemorySettingsRepository([this._settings = const AppSettings()]);

  AppSettings _settings;

  @override
  Future<AppSettings> load() async => _settings;

  @override
  Future<void> save(AppSettings settings) async => _settings = settings;
}
