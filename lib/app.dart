import 'package:dynamic_color/dynamic_color.dart';
import 'package:material_ui/material_ui.dart';

import 'core/services.dart';
import 'core/settings/settings_controller.dart';
import 'core/theme/app_theme.dart';
import 'features/home/home_page.dart';
import 'l10n/generated/app_localizations.dart';

class MobileVidApp extends StatelessWidget {
  const MobileVidApp({
    super.key,
    required this.settingsController,
    required this.services,
  });

  final SettingsController settingsController;
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return ServicesScope(
      services: services,
      child: SettingsScope(
        controller: settingsController,
        child: ListenableBuilder(
          listenable: settingsController,
          builder: (context, _) => DynamicColorBuilder(
            builder: (lightDynamic, darkDynamic) {
              final useDynamic = settingsController.useDynamicColor;
              return MaterialApp(
                debugShowCheckedModeBanner: false,
                onGenerateTitle: (context) =>
                    AppLocalizations.of(context).appTitle,
                locale: settingsController.language.locale,
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  // Material, Cupertino and Widgets strings from material_ui.
                  ...GlobalMaterialLocalizations.delegates,
                ],
                themeMode: settingsController.themeMode,
                theme: AppTheme.light(useDynamic ? lightDynamic : null),
                darkTheme: AppTheme.dark(useDynamic ? darkDynamic : null),
                home: const HomePage(),
              );
            },
          ),
        ),
      ),
    );
  }
}
