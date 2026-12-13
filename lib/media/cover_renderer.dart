import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/return_code.dart';
import 'package:material_ui/material_ui.dart';

import '../data/project_store.dart';
import '../domain/color_effect.dart';
import '../domain/cover.dart';
import '../domain/project.dart';
import 'effect_overlays.dart';
import 'export_builder.dart';
import 'media_service.dart';
import 'text_painter.dart';

/// Runs FFmpeg with these arguments and throws when it fails.
typedef FFmpegRunner = Future<void> Function(List<String> args);

Future<void> _ffmpegKit(List<String> args) async {
  final session = await FFmpegKit.executeWithArguments(args);
  if (!ReturnCode.isSuccess(await session.getReturnCode())) {
    final logs = await session.getAllLogsAsString() ?? '';
    throw MediaException(
      'FFmpeg failed: ${logs.length < 600 ? logs : logs.substring(logs.length - 600)}',
    );
  }
}

/// Draws a project's cover: its picture (a frame of the project, drawn by
/// FFmpeg as the export would, or a photo), graded and titled.
class CoverRenderer {
  CoverRenderer(this.store, {FFmpegRunner? ffmpeg})
    : _ffmpeg = ffmpeg ?? _ffmpegKit;

  final ProjectStore store;
  final FFmpegRunner _ffmpeg;

  /// The cover of [project] at [width]×[height], as PNG bytes.
  Future<Uint8List> renderPng(Project project, int width, int height) async {
    final cover = project.cover ?? const ProjectCover();
    final base = await _base(project, cover, width, height);
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final frame = Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
      canvas.drawRect(frame, Paint()..color = Colors.black);
      if (base != null) {
        final paint = Paint()..filterQuality = FilterQuality.high;
        if (cover.effect != ColorEffect.none) {
          paint.colorFilter = ColorFilter.matrix(
            cover.effect.matrixAt(cover.effectIntensity).values,
          );
        }
        final src = Rect.fromLTWH(
          0,
          0,
          base.width.toDouble(),
          base.height.toDouble(),
        );
        final Rect dst;
        if (cover.source == CoverSource.image) {
          final r = coverImageRect(
            imageW: base.width.toDouble(),
            imageH: base.height.toDouble(),
            frameW: frame.width,
            frameH: frame.height,
            zoom: cover.zoom,
            cx: cover.cx,
            cy: cover.cy,
          );
          dst = Rect.fromLTWH(r.left, r.top, r.width, r.height);
        } else {
          dst = frame;
        }
        canvas.drawImageRect(base, src, dst, paint);
      }
      paintTextClip(canvas, frame.size, cover.titleClip);
      final image = await recorder.endRecording().toImage(width, height);
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    } finally {
      base?.dispose();
    }
  }

  /// Writes the cover at [width]×[height] as a JPEG, for saving or for
  /// storing in an MP4.
  Future<File> writeJpeg(
    Project project,
    int width,
    int height,
    String path,
  ) async {
    final png = File('$path.png');
    await png.writeAsBytes(await renderPng(project, width, height));
    try {
      await _ffmpeg(['-y', '-i', png.path, '-q:v', '2', path]);
    } finally {
      if (await png.exists()) await png.delete();
    }
    return File(path);
  }

  /// The picture under the filter and title, or null for black.
  Future<ui.Image?> _base(
    Project project,
    ProjectCover cover,
    int width,
    int height,
  ) async {
    if (cover.source == CoverSource.image) {
      final media = cover.media;
      if (media == null) return null;
      final file = File(store.mediaPath(project.id, media));
      if (!await file.exists()) return null;
      return _decode(await file.readAsBytes(), maxSide: 2 * width + 2 * height);
    }
    final frameProject = framesNear(project, cover.atUs);
    if (frameProject.durationUs <= 0) return null;
    final work = Directory('${store.cacheDir(project.id).path}/cover');
    await work.create(recursive: true);
    final textImages = <String, String>{};
    for (final c in frameProject.allClips.where(
      (c) => c.kind == ClipKind.text,
    )) {
      final png = File('${work.path}/text_${c.id}.png');
      await png.writeAsBytes(await renderTextClipPng(c, width, height));
      textImages[c.id] = png.path;
    }
    final overlays = await renderOverlays(
      frameProject,
      width: width,
      height: height,
      dir: Directory('${work.path}/fx'),
      atUs: cover.atUs,
    );
    final out = File('${work.path}/frame.png');
    try {
      await _ffmpeg(
        buildStill(
          frameProject,
          atUs: cover.atUs,
          width: width,
          height: height,
          outputPath: out.path,
          mediaPath: (m) => store.mediaPath(project.id, m),
          textImages: textImages,
          overlays: overlays,
        ).args,
      );
      return await _decode(await out.readAsBytes());
    } finally {
      for (final f in [out, ...textImages.values.map(File.new)]) {
        if (await f.exists()) await f.delete();
      }
      final fx = Directory('${work.path}/fx');
      if (await fx.exists()) await fx.delete(recursive: true);
    }
  }

  static Future<ui.Image> _decode(Uint8List bytes, {int? maxSide}) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    final w = descriptor.width, h = descriptor.height;
    final shrink = maxSide != null && (w > maxSide || h > maxSide);
    final codec = await descriptor.instantiateCodec(
      targetWidth: shrink && w >= h ? maxSide : null,
      targetHeight: shrink && h > w ? maxSide : null,
    );
    final frame = await codec.getNextFrame();
    codec.dispose();
    descriptor.dispose();
    buffer.dispose();
    return frame.image;
  }
}

/// [project] with only the clips that can show at [atUs]: enough for
/// FFmpeg to draw that frame without decoding the whole project. Clips
/// a few seconds either side stay, so transitions keep both sides.
Project framesNear(Project project, int atUs) {
  const margin = 5 * usPerSecond;
  return project.copyWith(
    tracks: [
      for (final t in project.tracks)
        t.copyWith(
          clips: [
            for (final c in t.clips)
              if (c.startUs - margin <= atUs && c.endUs + margin >= atUs) c,
          ],
        ),
    ],
  );
}
