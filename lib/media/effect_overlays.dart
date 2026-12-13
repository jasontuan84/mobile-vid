import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import '../domain/project.dart';
import '../domain/visual_effect.dart';
import 'effect_painters.dart';
import 'export_builder.dart';

/// Particles are drawn at most this tall on the short side and scaled up
/// by FFmpeg: soft shapes lose nothing, and drawing stays quick.
const _maxShortSide = 720;

/// Draws the particles of every effect clip of [project] that has some,
/// for a [width]×[height] export at the project's frame rate, into [dir].
/// With [atUs], only the one picture at that time (for a still).
Future<Map<String, OverlayFrames>> renderOverlays(
  Project project, {
  required int width,
  required int height,
  required Directory dir,
  int? atUs,
}) async {
  final out = <String, OverlayFrames>{};
  for (final track in project.tracks) {
    if (track.kind != ClipKind.effect || track.hidden) continue;
    for (final c in track.clips) {
      final effect = c.visualEffect;
      final k = c.effectIntensity.clamp(0.0, 1.0);
      if (effect == null ||
          k <= 0 ||
          effect.spec.overlay == EffectOverlay.none) {
        continue;
      }
      if (atUs != null && !c.containsUs(atUs)) continue;
      out[c.id] = await _render(
        c,
        effect.spec.overlay,
        k,
        width: width,
        height: height,
        fps: project.fps,
        dir: dir,
        atUs: atUs,
      );
    }
  }
  return out;
}

Future<OverlayFrames> _render(
  Clip c,
  EffectOverlay overlay,
  double k, {
  required int width,
  required int height,
  required int fps,
  required Directory dir,
  int? atUs,
}) async {
  await dir.create(recursive: true);
  final scale = math.min(1.0, _maxShortSide / math.min(width, height));
  final w = math.max(2, (width * scale).round());
  final h = math.max(2, (height * scale).round());
  final times = atUs != null
      ? [(atUs - c.startUs) / usPerSecond]
      : [for (var i = 0; i < overlayLoopSeconds * fps; i++) i / fps];
  for (var i = 0; i < times.length; i++) {
    final recorder = ui.PictureRecorder();
    paintOverlay(
      ui.Canvas(recorder),
      ui.Size(w.toDouble(), h.toDouble()),
      overlay,
      times[i],
      k,
    );
    final image = await recorder.endRecording().toImage(w, h);
    try {
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('${dir.path}/fx_${c.id}_${i.toString().padLeft(4, '0')}.png')
          .writeAsBytes(png!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  }
  return OverlayFrames(
    pattern: '${dir.path}/fx_${c.id}_%04d.png',
    count: times.length,
    fps: fps,
  );
}
