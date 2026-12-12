// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'MobileVid';

  @override
  String get homeWelcome => 'Welcome to MobileVid';

  @override
  String get homeHint => 'Open Settings to change the language or theme.';

  @override
  String get settings => 'Settings';

  @override
  String get sectionGeneral => 'General';

  @override
  String get sectionAppearance => 'Appearance';

  @override
  String get sectionInformation => 'Information';

  @override
  String get language => 'Language';

  @override
  String get theme => 'Theme';

  @override
  String get themeSystem => 'System default';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeSystemDescription => 'Follow the device setting';

  @override
  String get dynamicColor => 'Dynamic color';

  @override
  String get dynamicColorDescription => 'Use colors from your wallpaper';

  @override
  String get about => 'About';

  @override
  String get aboutSubtitle => 'Version, author and licenses';

  @override
  String get appDescription =>
      'A Flutter application for watching and managing videos on mobile.';

  @override
  String version(String version, String build) {
    return 'Version $version ($build)';
  }

  @override
  String get author => 'Author';

  @override
  String get email => 'Email';

  @override
  String get website => 'Website';

  @override
  String get licenses => 'Open source licenses';

  @override
  String copyright(String year, String author) {
    return '© $year $author. All rights reserved.';
  }

  @override
  String get linkOpenFailed => 'Could not open the link';
}
