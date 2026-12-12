/// Static information about the app and its author, shown on the About page.
abstract final class AppInfo {
  static const appName = 'MobileVid';
  static const authorName = 'Jason Tuan';
  static const authorEmail = 'jasontuan.dev@gmail.com';
  static const websiteHost = 'tuanquynh.com';
  static const copyrightYear = '2026';

  /// App icon for use inside the app. Derived from docs/icon-app.png.
  static const iconAsset = 'assets/images/app_icon.png';

  static final websiteUri = Uri.https(websiteHost);
  static final emailUri = Uri(scheme: 'mailto', path: authorEmail);
}
