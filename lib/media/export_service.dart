import 'package:flutter/foundation.dart';

import 'dart:async';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/return_code.dart';

import '../data/project_store.dart';
import '../domain/presets.dart';
import '../domain/project.dart';
import 'clip_export.dart';
import 'cover_renderer.dart';
import 'effect_overlays.dart';
import 'export_builder.dart';
import 'media_service.dart';
import 'text_painter.dart';

/// Runs an export and reports progress from 0 to 1.
class ExportService {
  ExportService(this.store) : covers = CoverRenderer(store);

  final ProjectStore store;
  final CoverRenderer covers;
  int? _sessionId;

  /// Hardware encoders first; OpenH264 (software) if the device refuses.
  static List<String> get encoders => [
    if (Platform.isAndroid) 'h264_mediacodec',
    if (Platform.isIOS || Platform.isMacOS) 'h264_videotoolbox',
    'libopenh264',
  ];

  Future<File> export(
    Project project,
    ExportResolution resolution, {
    required void Function(double progress) onProgress,
  }) async {
    final work = Directory('${store.cacheDir(project.id).path}/export');
    if (await work.exists()) await work.delete(recursive: true);
    await work.create(recursive: true);

    final size = project.aspect.frameSize(resolution.shortSide);
    final textImages = <String, String>{};
    for (final c in project.allClips.where((c) => c.kind == ClipKind.text)) {
      final png = File('${work.path}/text_${c.id}.png');
      await png.writeAsBytes(
        await renderTextClipPng(c, size.width, size.height),
      );
      textImages[c.id] = png.path;
    }

    // Effect particles, drawn once per loop and repeated by FFmpeg.
    final overlays = await renderOverlays(
      project,
      width: size.width,
      height: size.height,
      dir: Directory('${work.path}/fx'),
    );

    final safeName = project.name.replaceAll(RegExp(r'[^\w\- ]'), '').trim();
    final out = File(
      '${work.path}/${safeName.isEmpty ? 'MobileVID' : safeName}'
      '_${resolution.label}.mp4',
    );

    // The cover, as the first frame and as the file's picture.
    String? coverFrame, attachedCover;
    final cover = project.cover;
    if (cover != null && (cover.firstFrame || cover.embed)) {
      try {
        if (cover.firstFrame) {
          final png = File('${work.path}/cover.png');
          await png.writeAsBytes(
            await covers.renderPng(project, size.width, size.height),
          );
          coverFrame = png.path;
        }
        if (cover.embed) {
          attachedCover = (await covers.writeJpeg(
            project,
            size.width,
            size.height,
            '${work.path}/cover.jpg',
          )).path;
        }
      } on Object catch (e) {
        // The video matters more than its cover.
        debugPrint('Cover failed: $e');
      }
    }

    Object? lastError;
    // If no encoder takes the cover picture, export without it.
    for (final attach in {attachedCover, null}) {
      for (final encoder in encoders) {
        final plan = buildExport(
          project,
          ExportOptions(
            resolution: resolution,
            videoEncoder: encoder,
            outputPath: out.path,
            coverFrame: coverFrame,
            attachedCover: attach,
          ),
          mediaPath: (m) => store.mediaPath(project.id, m),
          textImages: textImages,
          overlays: overlays,
        );
        try {
          await _run(plan, onProgress);
          return out;
        } on ExportCancelled {
          rethrow;
        } on Object catch (e) {
          debugPrint('Export with $encoder failed: $e');
          lastError = e;
        }
      }
    }
    throw lastError ?? MediaException('Export failed');
  }

  /// Saves one clip on its own (see [buildClipExport]) and returns the
  /// file, in the project's cache until saved or shared.
  Future<File> exportClip(
    Project project,
    Clip clip,
    ClipExportKind kind, {
    required bool edits,
    required void Function(double progress) onProgress,
  }) async {
    final work = Directory('${store.cacheDir(project.id).path}/clip_export');
    // Earlier clips were saved or shared already.
    if (await work.exists()) await work.delete(recursive: true);
    await work.create(recursive: true);

    final input = store.mediaPath(project.id, clip.media!);
    final dot = input.lastIndexOf('.');
    final ext = exportExtension(
      clip,
      kind,
      edits: edits,
      sourceExtension: dot < 0 ? 'bin' : input.substring(dot + 1).toLowerCase(),
    );
    final t = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp =
        '${t.year}${two(t.month)}${two(t.day)}_${two(t.hour)}${two(t.minute)}${two(t.second)}';
    final safeName = project.name.replaceAll(RegExp(r'[^\w\- ]'), '').trim();
    final out = File(
      '${work.path}/${safeName.isEmpty ? 'MobileVID' : safeName}'
      '_${kind.name}_$stamp.$ext',
    );

    if (exportIsCopy(clip, kind, edits: edits)) {
      await File(input).copy(out.path);
      onProgress(1);
      return out;
    }
    final video = kind == ClipExportKind.video;
    Object? lastError;
    for (final encoder in video ? encoders : const ['-']) {
      final plan = buildClipExport(
        clip,
        kind,
        input: input,
        output: out.path,
        edits: edits,
        audioKbps: project.audioBitrateKbps,
        videoEncoder: encoder,
      );
      try {
        await _run(plan, onProgress, expectVideo: video);
        return out;
      } on ExportCancelled {
        rethrow;
      } on Object catch (e) {
        debugPrint('Clip export with $encoder failed: $e');
        lastError = e;
      }
    }
    throw lastError ?? MediaException('Export failed');
  }

  Future<void> _run(
    ExportPlan plan,
    void Function(double) onProgress, {
    bool expectVideo = true,
  }) async {
    final done = Completer<void>();
    final totalMs = plan.durationUs / 1000;
    final session = await FFmpegKit.executeWithArgumentsAsync(
      plan.args,
      (session) async {
        final code = await session.getReturnCode();
        if (ReturnCode.isSuccess(code)) {
          // Some hardware encoders (seen on the Android emulator) finish
          // without writing a single frame; treat that as a failure so the
          // next encoder is tried.
          final logs = await session.getAllLogsAsString() ?? '';
          if (expectVideo && wroteNoVideo(logs)) {
            done.completeError(MediaException('Encoder wrote no video'));
          } else {
            done.complete();
          }
        } else if (ReturnCode.isCancel(code)) {
          done.completeError(ExportCancelled());
        } else {
          final logs = await session.getAllLogsAsString() ?? '';
          done.completeError(MediaException(_errorLines(logs)));
        }
      },
      null,
      (stats) {
        if (totalMs > 0) onProgress((stats.getTime() / totalMs).clamp(0, 1));
      },
    );
    _sessionId = session.getSessionId();
    try {
      await done.future;
    } finally {
      _sessionId = null;
    }
  }

  /// The lines of an FFmpeg log that say what went wrong, without the
  /// filter graph it echoes.
  static String _errorLines(String logs) {
    final hits = logs
        .split('\n')
        .where((l) => l.length < 400)
        .where(
          (l) => RegExp(
            r'rror|No such|not found|Invalid|Unknown|unsupported|Cannot',
          ).hasMatch(l),
        )
        .toList();
    final text = hits.isEmpty ? logs : hits.join('\n');
    return text.length > 1500 ? text.substring(text.length - 1500) : text;
  }

  Future<void> cancel() async {
    final id = _sessionId;
    if (id != null) await FFmpegKit.cancel(id);
  }
}

class ExportCancelled implements Exception {}

/// Whether FFmpeg's log says the video encoder wrote nothing. The frame
/// count tells, not the size: a stored cover picture counts as video too.
@visibleForTesting
bool wroteNoVideo(String logs) {
  final frames = RegExp(r'frame=\s*(\d+)').allMatches(logs).lastOrNull;
  if (frames != null) return frames.group(1) == '0';
  return RegExp(r'video:0\s*[kK]i?B').hasMatch(logs);
}
