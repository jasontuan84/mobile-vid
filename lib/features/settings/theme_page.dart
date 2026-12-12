import 'package:material_ui/material_ui.dart';

import '../../core/settings/settings_controller.dart';
import '../../l10n/generated/app_localizations.dart';
import 'theme_mode_label.dart';
import 'widgets/settings_section.dart';

class ThemePage extends StatelessWidget {
  const ThemePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = SettingsScope.of(context);
    // Dynamic color comes from the wallpaper, which only Android 12+ offers.
    final isAndroid = Theme.of(context).platform == TargetPlatform.android;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(title: Text(l10n.theme)),
          SliverList.list(
            children: [
              RadioGroup<ThemeMode>(
                groupValue: settings.themeMode,
                onChanged: (mode) {
                  if (mode != null) settings.setThemeMode(mode);
                },
                child: SettingsSection(
                  children: [
                    for (final mode in ThemeMode.values)
                      RadioListTile<ThemeMode>(
                        value: mode,
                        secondary: SettingsIconBadge(icon: themeModeIcon(mode)),
                        title: Text(themeModeLabel(l10n, mode)),
                        subtitle: mode == ThemeMode.system
                            ? Text(l10n.themeSystemDescription)
                            : null,
                        controlAffinity: ListTileControlAffinity.trailing,
                      ),
                  ],
                ),
              ),
              if (isAndroid)
                SettingsSection(
                  children: [
                    SwitchListTile(
                      secondary: const SettingsIconBadge(
                        icon: Icons.wallpaper_outlined,
                      ),
                      title: Text(l10n.dynamicColor),
                      subtitle: Text(l10n.dynamicColorDescription),
                      value: settings.useDynamicColor,
                      onChanged: settings.setUseDynamicColor,
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
