import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'core/services.dart';
import 'core/settings/settings_controller.dart';
import 'core/settings/settings_repository.dart';
import 'data/project_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final repository = await SharedPreferencesSettingsRepository.create();
  final settingsController = SettingsController(repository);
  // Load saved settings before the first frame so the app never flashes
  // the wrong theme or language.
  await settingsController.load();

  final docs = await getApplicationDocumentsDirectory();
  final services = AppServices(
    ProjectStore(Directory('${docs.path}/projects')),
  );

  runApp(
    MobileVidApp(settingsController: settingsController, services: services),
  );
}
