import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/core/services.dart';
import 'package:mobilevid/data/project_store.dart';
import 'package:mobilevid/domain/color_effect.dart';
import 'package:mobilevid/domain/project.dart';
import 'package:mobilevid/domain/timeline_ops.dart';
import 'package:mobilevid/features/editor/editor_controller.dart';

void main() {
  late Directory root;
  late EditorController editor;

  Project demo() => Project(
    id: 'p',
    name: 'Test',
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
    tracks: [
      Track(
        id: 'v',
        kind: ClipKind.video,
        clips: [
          for (final (id, start) in [('a', 0), ('b', 2)])
            Clip(
              id: id,
              kind: ClipKind.video,
              startUs: start * usPerSecond,
              durationUs: 2 * usPerSecond,
            ),
        ],
      ),
    ],
  );

  setUp(() {
    root = Directory.systemTemp.createTempSync('mobilevid_editor_');
    editor = EditorController(AppServices(ProjectStore(root)), demo());
  });

  tearDown(() {
    editor.dispose();
    root.deleteSync(recursive: true);
  });

  ColorEffect effectOf(String id) => editor.project.find(id)!.clip.effect;

  test(
    'an edit made in a sheet is kept, saved and undoes as one step',
    () async {
      editor.beginGesture();
      for (final e in [ColorEffect.vivid, ColorEffect.mono]) {
        editor.updateGesture(
          updateClip(editor.gestureBase, 'a', (c) => c.copyWith(effect: e)),
        );
      }
      editor.endGesture();

      expect(effectOf('a'), ColorEffect.mono);
      // Splitting gives each part its own effect: the other clip is untouched.
      expect(effectOf('b'), ColorEffect.none);
      expect(editor.canUndo, isTrue);

      await editor.save();
      final saved = await ProjectStore(root).load('p');
      expect(saved.find('a')!.clip.effect, ColorEffect.mono);

      editor.undo();
      expect(effectOf('a'), ColorEffect.none);
      expect(editor.canUndo, isFalse);
    },
  );

  test('a gesture that changes nothing adds no undo step', () {
    editor.beginGesture();
    editor.endGesture();
    expect(editor.canUndo, isFalse);
  });
}
