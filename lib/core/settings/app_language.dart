import 'package:flutter/widgets.dart';

/// Languages the app supports. The first entry is the default.
enum AppLanguage {
  english('en', 'English'),
  vietnamese('vi', 'Tiếng Việt');

  const AppLanguage(this.code, this.nativeName);

  /// ISO 639-1 language code, also the value stored in preferences.
  final String code;

  /// The language's name written in that language, so every user can find
  /// their own language whatever the current UI language is.
  final String nativeName;

  Locale get locale => Locale(code);

  static const fallback = AppLanguage.english;

  static AppLanguage fromCode(String? code) => AppLanguage.values.firstWhere(
    (language) => language.code == code,
    orElse: () => fallback,
  );
}
