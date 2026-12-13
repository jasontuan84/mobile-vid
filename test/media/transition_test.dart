import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/domain/presets.dart';
import 'package:mobilevid/features/editor/transition_shader.dart';

import 'export_builder_test.dart' show ffmpegPath;

/// Every transition the preview draws with the mask shader shows, pixel
/// by pixel, what FFmpeg's xfade draws on export.
void main() {
  final ffmpeg = ffmpegPath();
  const w = 96, h = 54, fps = 20;

  /// Red share of each pixel of xfade from red to blue at [frame].
  Future<List<double>> xfade(TransitionType t, int frame) async {
    final r = await Process.run(ffmpeg!, [
      '-loglevel', 'error', //
      '-f', 'lavfi', '-i', 'color=c=red:s=${w}x$h:r=$fps:d=3,format=gbrp',
      '-f', 'lavfi', '-i', 'color=c=blue:s=${w}x$h:r=$fps:d=3,format=gbrp',
      '-filter_complex',
      '[0][1]xfade=transition=${t.xfade}:duration=1:offset=0'
          ',select=eq(n\\,$frame)',
      '-frames:v', '1', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-',
    ], stdoutEncoding: null);
    expect(r.exitCode, 0, reason: r.stderr.toString());
    final px = r.stdout as List<int>;
    return [for (var i = 0; i < w * h; i++) px[i * 3] / 255];
  }

  /// The mask shader's alpha over a w×h frame at [progress].
  Future<List<double>> mask(TransitionType t, double progress) async {
    final shader = TransitionMask.shader(
      t,
      progress,
      const ui.Size(w * 1.0, h * 1.0),
    )!;
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      const ui.Rect.fromLTWH(0, 0, w * 1.0, h * 1.0),
      ui.Paint()..shader = shader,
    );
    final image = await recorder.endRecording().toImage(w, h);
    final data = await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    image.dispose();
    final px = data!.buffer.asUint8List();
    return [for (var i = 0; i < w * h; i++) px[i * 4 + 3] / 255];
  }

  test('every transition is one FFmpeg knows', () async {
    for (final t in TransitionType.values) {
      final px = await xfade(t, 10);
      expect(px, hasLength(w * h), reason: t.name);
    }
  }, skip: ffmpeg == null);

  testWidgets('mask transitions match xfade', (tester) async {
    await tester.runAsync(() async {
      await TransitionMask.load();
      for (final t in TransitionType.values) {
        if (TransitionMask.id(t) == null) continue;
        for (final frame in [3, 8, 10, 13, 17]) {
          final want = await xfade(t, frame);
          final got = await mask(t, frame / fps);
          var bad = 0;
          for (var i = 0; i < want.length; i++) {
            if ((want[i] - got[i]).abs() > 0.08) bad++;
          }
          // Hard edges may land a pixel apart from float rounding.
          expect(
            bad / want.length,
            lessThan(0.01),
            reason: '${t.name} at frame $frame: $bad pixels differ',
          );
        }
      }
    });
  }, skip: ffmpeg == null);
}
