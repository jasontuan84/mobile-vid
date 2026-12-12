import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/settings/settings_controller.dart';
import 'core/settings/settings_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final repository = await SharedPreferencesSettingsRepository.create();
  final settingsController = SettingsController(repository);
  // Load saved settings before the first frame so the app never flashes
  // the wrong theme or language.
  await settingsController.load();

  runApp(MobileVidApp(settingsController: settingsController));
}
