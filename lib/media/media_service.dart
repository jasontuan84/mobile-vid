import 'dart:io';
import 'dart:typed_data';

import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/return_code.dart';

import '../data/project_store.dart';
import '../domain/presets.dart';
import '../domain/project.dart';

/// What FFprobe reports about a media file.
class MediaInfo {
  const MediaInfo({
    required this.durationUs,
    required this.width,
    required this.height,
    required this.hasVideo,
    required this.hasAudio,
  });

  final int? durationUs;

  /// Display size, with phone rotation metadata already applied.
  final int? width;
  final int? height;
  final bool hasVideo;
  final bool hasAudio;
}

class MediaException implements Exception {
  MediaException(this.message);

  final String message;

  @override
  String toString() => 'MediaException: $message';
}

/// A media file copied into a project.
class ImportedMedia {
  const ImportedMedia({required this.fileName, required this.info});

  final String fileName;
  final MediaInfo info;
}

/// Media work done with FFmpeg: probing, importing, thumbnails, waveforms
/// and extracting audio.
class MediaService {
  MediaService(this.store);

  final ProjectStore store;

  /// Waveform resolution: peaks per second of audio.
  static const peaksPerSecond = 50;

  Future<MediaInfo> probe(String path) async {
    final session = await FFprobeKit.getMediaInformation(path);
    final info = session.getMediaInformation();
    if (info == null) throw MediaException('Unreadable media: $path');
    final duration = double.tryParse(info.getDuration() ?? '');
    int? width, height;
    var hasVideo = false, hasAudio = false;
    for (final stream in info.getStreams()) {
      final props = stream.getAllProperties() ?? const {};
      final type = props['codec_type'];
      if (type == 'audio') hasAudio = true;
      // Cover art in audio files shows up as an attached-picture stream.
      final attached = (props['disposition'] as Map?)?['attached_pic'] == 1;
      if (type == 'video' && !attached && width == null) {
        hasVideo = true;
        width = props['width'] as int?;
        height = props['height'] as int?;
        if (_rotation(props).abs() % 180 == 90) {
          (width, height) = (height, width);
        }
      }
    }
    return MediaInfo(
      durationUs: duration == null ? null : (duration * usPerSecond).round(),
      width: width,
      height: height,
      hasVideo: hasVideo,
      hasAudio: hasAudio,
    );
  }

  static int _rotation(Map<dynamic, dynamic> props) {
    final tags = props['tags'];
    if (tags is Map && tags['rotate'] != null) {
      return int.tryParse('${tags['rotate']}') ?? 0;
    }
    final sideData = props['side_data_list'];
    if (sideData is List) {
      for (final d in sideData) {
        if (d is Map && d['rotation'] != null) {
          return (d['rotation'] as num).round();
        }
      }
    }
    return 0;
  }

  /// Copies a picked file into the project's media folder. Audio that not
  /// every platform's player decodes is converted to AAC on the way.
  Future<ImportedMedia> import(String projectId, String sourcePath) async {
    final dir = store.mediaDir(projectId);
    await dir.create(recursive: true);
    final ext = _extension(sourcePath);
    final id = newId();
    final info = await probe(sourcePath);
    final isAudioOnly = !info.hasVideo && info.hasAudio;
    if (isAudioOnly && !nativeAudioExtensions.contains(ext)) {
      final name = '$id.m4a';
      await _run([
        '-y',
        '-i',
        sourcePath,
        '-vn',
        '-c:a',
        'aac',
        '-b:a',
        '256k',
        '${dir.path}/$name',
      ]);
      return ImportedMedia(
        fileName: name,
        info: await probe('${dir.path}/$name'),
      );
    }
    final name = '$id.$ext';
    await File(sourcePath).copy('${dir.path}/$name');
    return ImportedMedia(fileName: name, info: info);
  }

  /// Writes the sound of a video into a new AAC file in the project's media
  /// folder and returns its file name.
  Future<String> extractAudio(String projectId, String videoMedia) async {
    final name = '${newId()}.m4a';
    await _run([
      '-y',
      '-i',
      store.mediaPath(projectId, videoMedia),
      '-vn',
      '-c:a',
      'aac',
      '-b:a',
      '256k',
      store.mediaPath(projectId, name),
    ]);
    return name;
  }

  /// A small JPEG of the frame at [atUs], cached per media file and time.
  Future<File> thumbnail(String projectId, String media, {int atUs = 0}) async {
    final cache = store.cacheDir(projectId);
    await cache.create(recursive: true);
    final out = File('${cache.path}/$media.${atUs ~/ 100000}.jpg');
    if (await out.exists()) return out;
    await _run([
      '-y',
      '-ss',
      _seconds(atUs),
      '-i',
      store.mediaPath(projectId, media),
      '-frames:v',
      '1',
      '-vf',
      'scale=240:-2',
      '-q:v',
      '5',
      out.path,
    ]);
    return out;
  }

  /// Peak levels (0–1) of an audio or video file, [peaksPerSecond] per
  /// second, cached next to the media.
  Future<Float32List> waveform(String projectId, String media) async {
    final cache = store.cacheDir(projectId);
    await cache.create(recursive: true);
    final peaksFile = File('${cache.path}/$media.peaks');
    if (await peaksFile.exists()) {
      return _bytesToPeaks(await peaksFile.readAsBytes());
    }
    // 50 peaks/s from 8 kHz mono: 160 samples per peak.
    const rate = 8000, perPeak = rate ~/ peaksPerSecond;
    final pcm = File('${cache.path}/$media.pcm');
    await _run([
      '-y',
      '-i',
      store.mediaPath(projectId, media),
      '-vn',
      '-ac',
      '1',
      '-ar',
      '$rate',
      '-f',
      's16le',
      pcm.path,
    ]);
    final bytes = await pcm.readAsBytes();
    await pcm.delete();
    final samples = bytes.buffer.asInt16List(0, bytes.lengthInBytes ~/ 2);
    final count = (samples.length / perPeak).ceil();
    final peaks = Uint8List(count);
    for (var i = 0; i < count; i++) {
      var max = 0;
      final end = ((i + 1) * perPeak).clamp(0, samples.length);
      for (var j = i * perPeak; j < end; j++) {
        final v = samples[j].abs();
        if (v > max) max = v;
      }
      peaks[i] = (max * 255 ~/ 32768).clamp(0, 255);
    }
    await peaksFile.writeAsBytes(peaks);
    return _bytesToPeaks(peaks);
  }

  static Float32List _bytesToPeaks(Uint8List bytes) =>
      Float32List.fromList([for (final b in bytes) b / 255]);

  static String _extension(String path) {
    final dot = path.lastIndexOf('.');
    return dot < 0 ? 'bin' : path.substring(dot + 1).toLowerCase();
  }

  static String _seconds(int us) => (us / usPerSecond).toStringAsFixed(3);

  static Future<void> _run(List<String> args) async {
    final session = await FFmpegKit.executeWithArguments(args);
    if (!ReturnCode.isSuccess(await session.getReturnCode())) {
      final logs = await session.getAllLogsAsString();
      final tail = logs == null || logs.length < 600
          ? logs
          : logs.substring(logs.length - 600);
      throw MediaException('FFmpeg failed: $tail');
    }
  }
}
