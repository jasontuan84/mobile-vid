import 'package:material_ui/material_ui.dart';

import 'app_language.dart';
import 'settings_repository.dart';

/// Holds the current settings, notifies the UI when they change and saves
/// every change through the [SettingsRepository].
class SettingsController extends ChangeNotifier {
  SettingsController(this._repository);

  final SettingsRepository _repository;
  AppSettings _settings = const AppSettings();

  AppSettings get settings => _settings;
  AppLanguage get language => _settings.language;
  ThemeMode get themeMode => _settings.themeMode;
  bool get useDynamicColor => _settings.useDynamicColor;

  Future<void> load() async {
    _settings = await _repository.load();
    notifyListeners();
  }

  Future<void> setLanguage(AppLanguage language) =>
      _update(_settings.copyWith(language: language));

  Future<void> setThemeMode(ThemeMode mode) =>
      _update(_settings.copyWith(themeMode: mode));

  /// The library service's address; empty for the built-in default.
  Future<void> setLibraryUrl(String url) =>
      _update(_settings.copyWith(libraryUrl: url.trim()));

  Future<void> setUseDynamicColor(bool value) =>
      _update(_settings.copyWith(useDynamicColor: value));

  Future<void> _update(AppSettings next) async {
    if (next == _settings) return;
    _settings = next;
    notifyListeners();
    await _repository.save(next);
  }
}

/// Makes the [SettingsController] available to the widget tree and rebuilds
/// dependents whenever a setting changes.
class SettingsScope extends InheritedNotifier<SettingsController> {
  const SettingsScope({
    super.key,
    required SettingsController controller,
    required super.child,
  }) : super(notifier: controller);

  static SettingsController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SettingsScope>();
    assert(scope != null, 'No SettingsScope found in context');
    return scope!.notifier!;
  }
}
