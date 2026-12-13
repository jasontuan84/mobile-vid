import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobilevid/app.dart';
import 'package:mobilevid/core/services.dart';
import 'package:mobilevid/core/settings/settings_controller.dart';
import 'package:mobilevid/core/settings/settings_repository.dart';
import 'package:mobilevid/data/project_store.dart';

/// Lets the home page's disk reads finish, step by step.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 100; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
      break;
    }
  }
}

/// Runs animations to their end; a focused field's caret keeps blinking,
/// so pumpAndSettle would never return.
Future<void> animate(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late Directory dir;

  // Real I/O, outside the widget test's fake clock.
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('home');
    final store = ProjectStore(dir);
    final p = await store.create('Old name');
    await store.save(p.copyWith(tags: ['Trip']));
  });
  tearDown(() => dir.delete(recursive: true));

  testWidgets('renaming a project from the home page', (tester) async {
    // A phone screen.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final store = ProjectStore(dir);
    final settings = SettingsController(InMemorySettingsRepository());
    await settings.load();
    await tester.pumpWidget(
      MobileVidApp(settingsController: settings, services: AppServices(store)),
    );
    await settle(tester);
    expect(find.text('Old name'), findsOneWidget);

    await tester.longPress(find.text('Old name'));
    await animate(tester);
    await tester.tap(find.text('Rename'));
    await animate(tester);
    await tester.enterText(find.byType(TextField).last, 'New name');
    expect(tester.takeException(), isNull, reason: 'before save');
    await tester.tap(find.text('Save'));
    // The keyboard closes while the dialog animates out.
    await tester.pump(const Duration(milliseconds: 50));
    tester.view.viewInsets = FakeViewPadding.zero;
    await settle(tester);

    // Before the fix, the name field was built with a disposed controller
    // while the dialog closed.
    expect(tester.takeException(), isNull);
    expect(find.text('New name'), findsOneWidget);
  });
}
