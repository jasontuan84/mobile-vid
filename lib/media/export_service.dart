import 'package:flutter/foundation.dart';

import 'dart:async';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/return_code.dart';

import '../data/project_store.dart';
import '../domain/presets.dart';
import '../domain/project.dart';
import 'export_builder.dart';
import 'media_service.dart';
import 'text_painter.dart';

/// Runs an export and reports progress from 0 to 1.
class ExportService {
  ExportService(this.store);

  final ProjectStore store;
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

    final safeName = project.name.replaceAll(RegExp(r'[^\w\- ]'), '').trim();
    final out = File(
      '${work.path}/${safeName.isEmpty ? 'MobileVid' : safeName}'
      '_${resolution.label}.mp4',
    );

    Object? lastError;
    for (final encoder in encoders) {
      final plan = buildExport(
        project,
        ExportOptions(
          resolution: resolution,
          videoEncoder: encoder,
          outputPath: out.path,
        ),
        mediaPath: (m) => store.mediaPath(project.id, m),
        textImages: textImages,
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
    throw lastError ?? MediaException('Export failed');
  }

  Future<void> _run(ExportPlan plan, void Function(double) onProgress) async {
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
          if (RegExp(r'video:0\s*[kK]i?B').hasMatch(logs)) {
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
      (stats) => onProgress((stats.getTime() / totalMs).clamp(0, 1)),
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
