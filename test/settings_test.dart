import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dart:io';

import 'package:mobilevid/app.dart';
import 'package:mobilevid/core/services.dart';
import 'package:mobilevid/data/project_store.dart';
import 'package:mobilevid/core/app_info.dart';
import 'package:mobilevid/core/settings/app_language.dart';
import 'package:mobilevid/core/settings/settings_controller.dart';
import 'package:mobilevid/core/settings/settings_repository.dart';

Future<SettingsController> pumpApp(
  WidgetTester tester, {
  SettingsRepository? repository,
}) async {
  final controller = SettingsController(
    repository ?? InMemorySettingsRepository(),
  );
  await controller.load();
  final services = AppServices(
    ProjectStore(Directory('${Directory.systemTemp.path}/mobilevid_test_none')),
  );
  await tester.pumpWidget(
    MobileVidApp(settingsController: controller, services: services),
  );
  // The home page lists projects from disk in a few steps; let each step's
  // real I/O finish until its spinner is gone.
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
  }
  await tester.pumpAndSettle();
  return controller;
}

Future<void> openSettings(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.settings_outlined));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('defaults to English and the system theme', (tester) async {
    final controller = await pumpApp(tester);

    expect(controller.language, AppLanguage.english);
    expect(controller.themeMode, ThemeMode.system);

    await openSettings(tester);
    expect(find.text('Settings'), findsWidgets);
    expect(find.text('General'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Information'), findsOneWidget);
    expect(find.text('System default'), findsOneWidget);
  });

  testWidgets('switching to Vietnamese translates the UI and is saved', (
    tester,
  ) async {
    final repository = InMemorySettingsRepository();
    await pumpApp(tester, repository: repository);
    await openSettings(tester);

    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiếng Việt'));
    await tester.pumpAndSettle();

    expect(find.text('Ngôn ngữ'), findsWidgets);
    expect((await repository.load()).language, AppLanguage.vietnamese);
  });

  testWidgets('choosing Dark applies the dark theme and is saved', (
    tester,
  ) async {
    final repository = InMemorySettingsRepository();
    await pumpApp(tester, repository: repository);
    await openSettings(tester);

    await tester.tap(find.text('Theme'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
    expect((await repository.load()).themeMode, ThemeMode.dark);
  });

  testWidgets('About page opens from settings', (tester) async {
    await pumpApp(tester);
    await openSettings(tester);

    await tester.tap(find.text('About'));
    await tester.pumpAndSettle();

    expect(find.text('Jason Tuan'), findsOneWidget);
    expect(find.text('tuanquynh.com'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName == AppInfo.iconAsset,
      ),
      findsOneWidget,
    );
  });
}
