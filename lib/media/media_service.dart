import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/return_code.dart';

import '../data/project_store.dart';
import '../domain/presets.dart';
import '../domain/project.dart';
import 'center_separator.dart';

/// What FFprobe reports about a media file.
class MediaInfo {
  const MediaInfo({
    required this.durationUs,
    required this.width,
    required this.height,
    required this.hasVideo,
    required this.hasAudio,
    this.audioChannels,
  });

  final int? durationUs;

  /// Display size, with phone rotation metadata already applied.
  final int? width;
  final int? height;
  final bool hasVideo;
  final bool hasAudio;

  /// Channels of the first audio stream.
  final int? audioChannels;
}

/// Thrown when vocals cannot be told apart because the sound is mono.
class NotStereoException implements Exception {}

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
    int? channels;
    for (final stream in info.getStreams()) {
      final props = stream.getAllProperties() ?? const {};
      final type = props['codec_type'];
      if (type == 'audio' && !hasAudio) {
        hasAudio = true;
        channels = props['channels'] as int?;
      }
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
      audioChannels: channels,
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
    await extractAudioTo(
      store.mediaPath(projectId, videoMedia),
      store.mediaPath(projectId, name),
    );
    return name;
  }

  /// Writes the sound of the file at [source] to [out] as AAC.
  Future<void> extractAudioTo(String source, String out) =>
      _run(['-y', '-i', source, '-vn', '-c:a', 'aac', '-b:a', '256k', out]);

  /// Writes the frame of the video at [path] shown at [atUs] as a JPEG.
  /// Full size unless [width] is given.
  Future<void> grabFrame(
    String path,
    int atUs,
    String outPath, {
    int? width,
    int quality = 2,
  }) => _run([
    '-y',
    '-ss',
    _seconds(atUs),
    '-i',
    path,
    '-frames:v',
    '1',
    if (width != null) ...['-vf', 'scale=$width:-2'],
    '-q:v',
    '$quality',
    outPath,
  ]);

  /// Times in microseconds where the shot of the video at [path] changes,
  /// the opening shot first, at most [max] of them. [threshold] (0–1) is
  /// how different two frames must be to count as a new shot. Reads the
  /// whole video, on small frames to keep it quick.
  Future<List<int>> sceneTimes(
    String path, {
    double threshold = 0.3,
    int max = 48,
  }) async {
    final session = await FFmpegKit.executeWithArguments([
      '-hide_banner',
      '-i',
      path,
      '-an',
      '-vf',
      "scale=160:-2,select='gt(scene,$threshold)',showinfo",
      '-f',
      'null',
      '-',
    ]);
    final logs = await session.getAllLogsAsString() ?? '';
    if (!ReturnCode.isSuccess(await session.getReturnCode())) {
      throw MediaException('Scene detection failed');
    }
    return sceneTimesFromLog(logs, max: max);
  }

  /// Splits the sound of [media] into a vocal and a music stem, each a new
  /// AAC file in the project's media folder, as long as the original.
  /// Throws [NotStereoException] for mono sound.
  Future<({String vocals, String music})> separateStems(
    String projectId,
    String media, {
    void Function(double progress)? onProgress,
  }) async {
    final vocals = '${newId()}.m4a', music = '${newId()}.m4a';
    await separateFile(
      store.mediaPath(projectId, media),
      workDir: Directory('${store.cacheDir(projectId).path}/stems'),
      vocalsOut: store.mediaPath(projectId, vocals),
      musicOut: store.mediaPath(projectId, music),
      onProgress: onProgress,
    );
    return (vocals: vocals, music: music);
  }

  /// Splits the sound of the file at [source] into a vocal and a music
  /// stem, written as AAC to [vocalsOut] and [musicOut]. [workDir] holds
  /// the raw sound meanwhile and is deleted after. Throws
  /// [NotStereoException] for mono sound.
  Future<void> separateFile(
    String source, {
    required Directory workDir,
    required String vocalsOut,
    required String musicOut,
    void Function(double progress)? onProgress,
  }) async {
    final info = await probe(source);
    if (!info.hasAudio) throw MediaException('No sound in $source');
    if ((info.audioChannels ?? 1) < 2) throw NotStereoException();

    await workDir.create(recursive: true);
    final raw = '${workDir.path}/in.f32';
    final rawVocals = '${workDir.path}/vocals.f32';
    final rawMusic = '${workDir.path}/music.f32';
    try {
      onProgress?.call(0);
      await _run([
        '-y', '-i', source, '-vn', '-ac', '2', '-ar', '44100', //
        '-f', 'f32le', raw,
      ]);
      onProgress?.call(0.15);
      await _inIsolate(
        raw,
        rawVocals,
        rawMusic,
        (p) => onProgress?.call(0.15 + p * 0.7),
      );
      for (final (input, out) in [
        (rawVocals, vocalsOut),
        (rawMusic, musicOut),
      ]) {
        await _run([
          '-y', '-f', 'f32le', '-ar', '44100', '-ac', '2', '-i', input, //
          '-c:a', 'aac', '-b:a', '256k', out,
        ]);
      }
      onProgress?.call(1);
    } finally {
      await workDir.delete(recursive: true);
    }
  }

  static Future<void> _inIsolate(
    String input,
    String vocals,
    String music,
    void Function(double) onProgress,
  ) async {
    final messages = ReceivePort();
    final done = Completer<void>();
    final sub = messages.listen((m) {
      if (m is double) {
        onProgress(m);
      } else if (m == null) {
        if (!done.isCompleted) done.complete();
      } else if (m is List && !done.isCompleted) {
        done.completeError(MediaException('Separation failed: ${m.first}'));
      }
    });
    try {
      await Isolate.spawn(
        _separateEntry,
        (messages.sendPort, input, vocals, music),
        onError: messages.sendPort,
        onExit: messages.sendPort,
      );
      await done.future;
    } finally {
      await sub.cancel();
      messages.close();
    }
  }

  static Future<void> _separateEntry(
    (SendPort, String, String, String) args,
  ) async {
    final (send, input, vocals, music) = args;
    await separateRawFiles(
      input: input,
      vocalsOut: vocals,
      musicOut: music,
      onProgress: send.send,
    );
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
  Future<Float32List> waveform(String projectId, String media) => waveformOf(
    store.mediaPath(projectId, media),
    cacheDir: store.cacheDir(projectId),
    key: media,
  );

  /// [waveform] of any file at [source], cached in [cacheDir] under [key].
  Future<Float32List> waveformOf(
    String source, {
    required Directory cacheDir,
    required String key,
  }) async {
    await cacheDir.create(recursive: true);
    final peaksFile = File('${cacheDir.path}/$key.peaks');
    if (await peaksFile.exists()) {
      return _bytesToPeaks(await peaksFile.readAsBytes());
    }
    // 50 peaks/s from 8 kHz mono: 160 samples per peak.
    const rate = 8000, perPeak = rate ~/ peaksPerSecond;
    final pcm = File('${cacheDir.path}/$key.pcm');
    await _run([
      '-y',
      '-i',
      source,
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

/// The shot times in FFmpeg's showinfo [log], in microseconds: the start
/// of the video (half a second in, past the black first frame many clips
/// open with), then each scene change at least a second after the last,
/// at most [max] of them.
List<int> sceneTimesFromLog(String log, {int max = 48}) {
  final times = <int>[usPerSecond ~/ 2];
  for (final m in RegExp(r'pts_time:\s*([0-9.]+)').allMatches(log)) {
    if (times.length >= max) break;
    final us = ((double.tryParse(m.group(1)!) ?? 0) * usPerSecond).round();
    if (us - times.last >= usPerSecond) times.add(us);
  }
  return times;
}
