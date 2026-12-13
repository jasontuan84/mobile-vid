import 'package:material_ui/material_ui.dart';

import '../data/project_store.dart';
import '../media/cover_renderer.dart';
import '../media/export_service.dart';
import '../media/media_service.dart';

/// App-wide services, created once in main().
class AppServices {
  AppServices(this.store)
    : media = MediaService(store),
      exporter = ExportService(store),
      covers = CoverRenderer(store);

  final ProjectStore store;
  final MediaService media;
  final ExportService exporter;
  final CoverRenderer covers;
}

class ServicesScope extends InheritedWidget {
  const ServicesScope({
    super.key,
    required this.services,
    required super.child,
  });

  final AppServices services;

  static AppServices of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ServicesScope>()!.services;

  @override
  bool updateShouldNotify(ServicesScope oldWidget) => false;
}
