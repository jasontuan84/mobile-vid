// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get appTitle => 'MobileVid';

  @override
  String get homeWelcome => 'Chào mừng đến với MobileVid';

  @override
  String get homeHint => 'Mở Cài đặt để đổi ngôn ngữ hoặc giao diện.';

  @override
  String get settings => 'Cài đặt';

  @override
  String get sectionGeneral => 'Chung';

  @override
  String get sectionAppearance => 'Giao diện';

  @override
  String get sectionInformation => 'Thông tin';

  @override
  String get language => 'Ngôn ngữ';

  @override
  String get theme => 'Chủ đề';

  @override
  String get themeSystem => 'Theo hệ thống';

  @override
  String get themeLight => 'Sáng';

  @override
  String get themeDark => 'Tối';

  @override
  String get themeSystemDescription => 'Dùng theo cài đặt của thiết bị';

  @override
  String get dynamicColor => 'Màu động';

  @override
  String get dynamicColorDescription => 'Dùng màu theo hình nền của bạn';

  @override
  String get about => 'Giới thiệu';

  @override
  String get aboutSubtitle => 'Phiên bản, tác giả và giấy phép';

  @override
  String get appDescription =>
      'Ứng dụng Flutter để xem và quản lý video trên điện thoại.';

  @override
  String version(String version, String build) {
    return 'Phiên bản $version ($build)';
  }

  @override
  String get author => 'Tác giả';

  @override
  String get email => 'Email';

  @override
  String get website => 'Website';

  @override
  String get licenses => 'Giấy phép mã nguồn mở';

  @override
  String copyright(String year, String author) {
    return '© $year $author. Bảo lưu mọi quyền.';
  }

  @override
  String get linkOpenFailed => 'Không mở được liên kết';
}
