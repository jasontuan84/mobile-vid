import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_info.dart';
import '../../l10n/generated/app_localizations.dart';
import 'widgets/settings_section.dart';

class AboutPage extends StatefulWidget {
  const AboutPage({super.key});

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  late final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();

  Future<void> _open(Uri uri) async {
    final opened = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    ).catchError((Object _) => false);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).linkOpenFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(title: Text(l10n.about)),
          SliverList.list(
            children: [
              _AppHeader(packageInfo: _packageInfo),
              SettingsSection(
                children: [
                  SettingsTile(
                    icon: Icons.person_outline,
                    title: l10n.author,
                    subtitle: AppInfo.authorName,
                  ),
                  SettingsTile(
                    icon: Icons.mail_outline,
                    title: l10n.email,
                    subtitle: AppInfo.authorEmail,
                    trailing: const Icon(Icons.open_in_new, size: 20),
                    onTap: () => _open(AppInfo.emailUri),
                  ),
                  SettingsTile(
                    icon: Icons.public,
                    title: l10n.website,
                    subtitle: AppInfo.websiteHost,
                    trailing: const Icon(Icons.open_in_new, size: 20),
                    onTap: () => _open(AppInfo.websiteUri),
                  ),
                ],
              ),
              SettingsSection(
                children: [
                  SettingsTile(
                    icon: Icons.description_outlined,
                    title: l10n.licenses,
                    onTap: () => showLicensePage(
                      context: context,
                      applicationName: AppInfo.appName,
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                child: Text(
                  l10n.copyright(AppInfo.copyrightYear, AppInfo.authorName),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AppHeader extends StatelessWidget {
  const _AppHeader({required this.packageInfo});

  final Future<PackageInfo> packageInfo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      child: Column(
        children: [
          ClipRRect(
            // Same rounding as the iOS home screen icon at this size.
            borderRadius: BorderRadius.circular(20),
            child: Image.asset(
              AppInfo.iconAsset,
              width: 88,
              height: 88,
              semanticLabel: AppInfo.appName,
            ),
          ),
          const SizedBox(height: 16),
          Text(AppInfo.appName, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          FutureBuilder<PackageInfo>(
            future: packageInfo,
            builder: (context, snapshot) {
              final info = snapshot.data;
              return Text(
                info == null
                    ? ''
                    : l10n.version(info.version, info.buildNumber),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            l10n.appDescription,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
