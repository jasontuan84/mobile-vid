import 'package:material_ui/material_ui.dart';

import '../../core/settings/app_language.dart';
import '../../core/settings/settings_controller.dart';
import '../../l10n/generated/app_localizations.dart';
import 'widgets/settings_section.dart';

class LanguagePage extends StatelessWidget {
  const LanguagePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = SettingsScope.of(context);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(title: Text(l10n.language)),
          SliverToBoxAdapter(
            child: RadioGroup<AppLanguage>(
              groupValue: settings.language,
              onChanged: (language) {
                if (language != null) settings.setLanguage(language);
              },
              child: SettingsSection(
                children: [
                  for (final language in AppLanguage.values)
                    RadioListTile<AppLanguage>(
                      value: language,
                      title: Text(language.nativeName),
                      subtitle: Text(language.code.toUpperCase()),
                      controlAffinity: ListTileControlAffinity.trailing,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
