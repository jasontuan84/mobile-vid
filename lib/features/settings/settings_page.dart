import 'package:material_ui/material_ui.dart';

import '../../core/settings/settings_controller.dart';
import '../../l10n/generated/app_localizations.dart';
import 'about_page.dart';
import 'language_page.dart';
import 'library_settings.dart';
import 'theme_page.dart';
import 'theme_mode_label.dart';
import 'widgets/settings_section.dart';

/// The settings menu: rows grouped by topic, each opening its own page.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = SettingsScope.of(context);

    void open(Widget page) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => page));

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(title: Text(l10n.settings)),
          SliverList.list(
            children: [
              SettingsSection(
                title: l10n.sectionGeneral,
                children: [
                  SettingsTile(
                    icon: Icons.language,
                    title: l10n.language,
                    subtitle: settings.language.nativeName,
                    onTap: () => open(const LanguagePage()),
                  ),
                  SettingsTile(
                    icon: Icons.cloud_outlined,
                    title: l10n.libraryAddress,
                    subtitle: settings.settings.effectiveLibraryUrl,
                    onTap: () => editLibraryAddress(context),
                  ),
                ],
              ),
              SettingsSection(
                title: l10n.sectionAppearance,
                children: [
                  SettingsTile(
                    icon: Icons.palette_outlined,
                    title: l10n.theme,
                    subtitle: themeModeLabel(l10n, settings.themeMode),
                    onTap: () => open(const ThemePage()),
                  ),
                ],
              ),
              SettingsSection(
                title: l10n.sectionInformation,
                children: [
                  SettingsTile(
                    icon: Icons.info_outline,
                    title: l10n.about,
                    subtitle: l10n.aboutSubtitle,
                    onTap: () => open(const AboutPage()),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ],
      ),
    );
  }
}
