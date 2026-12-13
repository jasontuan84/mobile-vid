import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/domain/presets.dart';
import 'package:mobilevid/domain/project.dart';
import 'package:mobilevid/domain/visual_effect.dart';
import 'package:mobilevid/features/editor/effect_shader.dart';
import 'package:mobilevid/media/effect_overlays.dart';
import 'package:mobilevid/media/effect_painters.dart';
import 'package:mobilevid/media/export_builder.dart';

import 'export_builder_test.dart' show ffmpegPath;

/// [e] without the steps that cannot match pixel for pixel: random grain,
/// the blur (a Flutter filter, not the shader) and drawn particles.
EffectSpec comparable(EffectSpec e) => EffectSpec(
  shake: e.shake,
  shakeAmount: e.shakeAmount,
  shakeHz: e.shakeHz,
  mirror: e.mirror,
  pixel: e.pixel,
  rgbSplit: e.rgbSplit,
  color: e.color,
  posterize: e.posterize,
  hueSpin: e.hueSpin,
  flicker: e.flicker,
  strobe: e.strobe,
  strobeHz: e.strobeHz,
  vignette: e.vignette,
  scanlines: e.scanlines,
  scanlineDark: e.scanlineDark,
  scratch: e.scratch,
);

void main() {
  final ffmpeg = ffmpegPath();
  const w = 360, h = 640, fps = 30;
  late Directory dir;
  late String picture;
  late ui.Image image;

  setUpAll(() async {
    if (ffmpeg == null) return;
    dir = await Directory.systemTemp.createTemp('mobilevid_fx');
    picture = '${dir.path}/in.png';
    // Smooth color, with shapes so moves and mirrors show.
    final r = await Process.run(ffmpeg, [
      '-y', '-loglevel', 'error', //
      '-f', 'lavfi', '-i', 'testsrc2=s=${w}x$h,gblur=sigma=3',
      '-frames:v', '1', picture,
    ]);
    expect(r.exitCode, 0, reason: r.stderr.toString());
  });

  tearDownAll(() async {
    if (ffmpeg != null) await dir.delete(recursive: true);
  });

  /// FFmpeg's picture for [spec] at [seconds] into the effect, RGB.
  Future<Uint8List> exported(EffectSpec spec, double seconds) async {
    final frame = (seconds * fps).round();
    final r = await Process.run(ffmpeg!, [
      '-loglevel', 'error', //
      '-loop', '1', '-framerate', '$fps', '-t', '2', '-i', picture,
      '-filter_complex',
      '${effectGraph(spec, w: w, h: h, fps: fps, startUs: 0, endUs: 2 * usPerSecond)}'
          ';[out]select=eq(n\\,$frame)[pick]',
      '-map', '[pick]', '-frames:v', '1',
      '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-',
    ], stdoutEncoding: null);
    expect(r.exitCode, 0, reason: r.stderr.toString());
    return Uint8List.fromList(r.stdout as List<int>);
  }

  /// The preview shader's picture for [spec] at [seconds], RGB.
  Future<Uint8List> previewed(EffectSpec spec, double seconds) async {
    final shader = VisualEffectShaders.shaderFor(
      spec,
      seconds,
      const ui.Size(w * 1.0, h * 1.0),
    )!..setImageSampler(0, image);
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      const ui.Rect.fromLTWH(0, 0, w * 1.0, h * 1.0),
      ui.Paint()..shader = shader,
    );
    final out = await recorder.endRecording().toImage(w, h);
    final data = await out.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    out.dispose();
    final rgba = data!.buffer.asUint8List();
    return Uint8List.fromList([
      for (var i = 0; i < w * h; i++) ...[
        rgba[i * 4],
        rgba[i * 4 + 1],
        rgba[i * 4 + 2],
      ],
    ]);
  }

  testWidgets('every effect looks in the preview as in the export', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await VisualEffectShaders.load();
      final bytes = await File(picture).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      image = (await codec.getNextFrame()).image;
      final report = <String>[], failed = <String>[];
      for (final e in VisualEffect.values) {
        final spec = comparable(e.spec);
        // On frames, as the export sees time; off step boundaries.
        for (final t in [13 / fps, 41 / fps]) {
          final want = await exported(spec, t);
          final got = await previewed(spec, t);
          var sum = 0, far = 0;
          for (var i = 0; i < want.length; i++) {
            final d = (want[i] - got[i]).abs();
            sum += d;
            if (d > 40) far++;
          }
          final mean = sum / want.length;
          final farShare = far / want.length;
          report.add(
            '${e.name.padRight(15)} t=$t mean=${mean.toStringAsFixed(1)}'
            ' far=${(farShare * 100).toStringAsFixed(1)}%',
          );
          // Same look: small average gap, and few pixels far off (edges
          // of moved or cut shapes may land a pixel apart).
          if (mean >= 8 || farShare >= 0.03) failed.add(report.last);
        }
      }
      expect(failed, isEmpty, reason: report.join('\n'));
    });
  }, skip: ffmpeg == null);

  testWidgets(
    'exports particles, looped past one loop, and every effect',
    (tester) async {
      await tester.runAsync(() async {
        const s = usPerSecond;
        final effects = [
          for (final e in VisualEffect.values)
            if (e != VisualEffect.snow) e,
        ];
        final project = Project(
          id: 'fx',
          name: 'fx',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
          aspect: AspectPreset.portrait9x16,
          fps: fps,
          tracks: [
            Track(
              id: 'fx',
              kind: ClipKind.effect,
              clips: [
                // Longer than one loop of pictures.
                const Clip(
                  id: 'snow',
                  kind: ClipKind.effect,
                  startUs: 0,
                  durationUs: 5 * s,
                  visualEffect: VisualEffect.snow,
                ),
                for (final (i, e) in effects.indexed)
                  Clip(
                    id: e.name,
                    kind: ClipKind.effect,
                    startUs: 5 * s + i * s ~/ 5,
                    durationUs: s ~/ 5,
                    visualEffect: e,
                  ),
              ],
            ),
          ],
        );
        final overlays = await renderOverlays(
          project,
          width: 720,
          height: 1280,
          dir: Directory('${dir.path}/fx'),
        );
        expect(overlays.keys, containsAll(['snow', 'rain', 'lightLeak']));
        expect(overlays['snow']!.count, overlayLoopSeconds * fps);
        final out = '${dir.path}/fx.mp4';
        final plan = buildExport(
          project,
          ExportOptions(
            resolution: ExportResolution.p720,
            videoEncoder: 'h264_videotoolbox',
            outputPath: out,
          ),
          mediaPath: (m) => '${dir.path}/$m',
          textImages: const {},
          overlays: overlays,
        );
        final run = await Process.run(ffmpeg!, [
          '-loglevel',
          'error',
          ...plan.args,
        ]);
        expect(run.exitCode, 0, reason: run.stderr.toString());
        // Snow over black, after the pictures have looped once.
        final frame = await Process.run(ffmpeg, [
          '-loglevel', 'error', '-ss', '4.5', '-i', out, //
          '-frames:v', '1', '-f', 'rawvideo', '-pix_fmt', 'gray', '-',
        ], stdoutEncoding: null);
        final px = frame.stdout as List<int>;
        expect(px.length, 720 * 1280);
        expect(px.where((v) => v > 120).length, greaterThan(500));
      });
    },
    skip: ffmpeg == null,
    timeout: const Timeout(Duration(minutes: 3)),
  );

  testWidgets('particles draw at every point of the loop', (tester) async {
    await tester.runAsync(() async {
      for (final o in EffectOverlay.values) {
        for (final t in [0.0, 1.7, overlayLoopSeconds - 0.01]) {
          final recorder = ui.PictureRecorder();
          paintOverlay(ui.Canvas(recorder), const ui.Size(90, 160), o, t, 1);
          final pic = await recorder.endRecording().toImage(90, 160);
          final data = await pic.toByteData(
            format: ui.ImageByteFormat.rawStraightRgba,
          );
          pic.dispose();
          final px = data!.buffer.asUint8List();
          var lit = 0;
          for (var i = 3; i < px.length; i += 4) {
            if (px[i] > 0) lit++;
          }
          if (o == EffectOverlay.none) {
            expect(lit, 0);
          } else {
            expect(lit, greaterThan(0), reason: '${o.name} at $t');
          }
        }
      }
    });
  });
}
