import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/domain/color_effect.dart';
import 'package:mobilevid/domain/presets.dart';
import 'package:mobilevid/domain/project.dart';
import 'package:mobilevid/media/export_builder.dart';

const s = usPerSecond;

/// A project that uses every export feature: two channels of video with a
/// transition, speed, effects, a photo overlay, text, two audio channels
/// with fades, a muted channel and a hidden channel.
Project richProject(FitMode fit) => Project(
  id: 'p',
  name: 'Export test',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
  aspect: AspectPreset.portrait9x16,
  fitMode: fit,
  fps: 30,
  tracks: [
    const Track(
      id: 't',
      kind: ClipKind.text,
      clips: [
        Clip(
          id: 'txt',
          kind: ClipKind.text,
          startUs: 1 * s,
          durationUs: 2 * s,
          text: 'Hello',
        ),
      ],
    ),
    const Track(
      id: 'img',
      kind: ClipKind.image,
      clips: [
        Clip(
          id: 'logo',
          kind: ClipKind.image,
          startUs: 2 * s,
          durationUs: 2 * s,
          media: 'logo.png',
        ),
      ],
    ),
    Track(
      id: 'v',
      kind: ClipKind.video,
      clips: [
        const Clip(
          id: 'a',
          kind: ClipKind.video,
          startUs: 0,
          durationUs: 3 * s,
          media: 'land.mp4',
          sourceDurationUs: 6 * s,
          sourceInUs: 1 * s,
          hasAudio: true,
          effect: ColorEffect.cinematic,
          transitionOut: TransitionSpec(type: TransitionType.circle),
        ),
        Clip(
          id: 'b',
          kind: ClipKind.video,
          startUs: 3 * s,
          durationUs: 2 * s,
          media: 'port.mp4',
          sourceDurationUs: 6 * s,
          hasAudio: true,
          speed: 1.5,
          effect: ColorEffect.noir,
          effectIntensity: 0.6,
          transitionOut: const TransitionSpec(type: TransitionType.slideLeft),
        ),
        const Clip(
          id: 'c',
          kind: ClipKind.image,
          startUs: 5 * s,
          durationUs: 2 * s,
          media: 'logo.png',
        ),
      ],
    ),
    const Track(
      id: 'hidden',
      kind: ClipKind.video,
      hidden: true,
      clips: [
        Clip(
          id: 'h',
          kind: ClipKind.video,
          startUs: 0,
          durationUs: 2 * s,
          media: 'land.mp4',
          sourceDurationUs: 6 * s,
          hasAudio: true,
        ),
      ],
    ),
    const Track(
      id: 'm',
      kind: ClipKind.audio,
      clips: [
        Clip(
          id: 'music',
          kind: ClipKind.audio,
          startUs: 500000,
          durationUs: 6 * s,
          media: 'music.mp3',
          sourceDurationUs: 8 * s,
          volume: 0.7,
          fadeInUs: 1 * s,
          fadeOutUs: 1 * s,
        ),
      ],
    ),
    const Track(
      id: 'muted',
      kind: ClipKind.audio,
      muted: true,
      clips: [
        Clip(
          id: 'vo',
          kind: ClipKind.audio,
          startUs: 0,
          durationUs: 2 * s,
          media: 'music.mp3',
          sourceDurationUs: 8 * s,
        ),
      ],
    ),
  ],
);

String? ffmpegPath() {
  for (final p in [
    '/opt/homebrew/bin/ffmpeg',
    '/usr/local/bin/ffmpeg',
    '/usr/bin/ffmpeg',
  ]) {
    if (File(p).existsSync()) return p;
  }
  return null;
}

void main() {
  test('graph wiring: transitions, mix and skipped channels', () {
    final plan = buildExport(
      richProject(FitMode.blur),
      const ExportOptions(
        resolution: ExportResolution.p720,
        videoEncoder: 'libopenh264',
        outputPath: 'out.mp4',
      ),
      mediaPath: (m) => '/media/$m',
      textImages: const {'txt': '/tmp/txt.png'},
    );
    final graph = plan.args[plan.args.indexOf('-filter_complex') + 1];
    expect(plan.durationUs, 7 * s);
    expect(graph, contains('xfade=transition=circleopen:duration=0.500'));
    expect(graph, contains('xfade=transition=slideleft'));
    expect(graph, contains('s=720x1280'));
    // Speed 1.5 on video and audio.
    expect(graph, contains('setpts=(PTS-STARTPTS)/1.5'));
    expect(graph, contains('atempo=1.5000'));
    // Music, two video clips with sound and the hidden channel's sound mix
    // over silence; the muted channel does not.
    expect(graph, contains('amix=inputs=5'));
    expect(graph, contains('adelay=500:all=1'));
  });

  final ffmpeg = ffmpegPath();
  group('real FFmpeg', () {
    late Directory dir;

    setUpAll(() async {
      dir = await Directory.systemTemp.createTemp('mobilevid_export');
      Future<void> make(List<String> args) async {
        final r = await Process.run(ffmpeg!, [
          '-y',
          '-loglevel',
          'error',
          ...args,
        ]);
        expect(r.exitCode, 0, reason: r.stderr.toString());
      }

      await make([
        '-f',
        'lavfi',
        '-i',
        'testsrc2=s=640x360:r=30:d=6',
        '-f',
        'lavfi',
        '-i',
        'sine=f=440:d=6',
        '-shortest',
        '-c:v',
        'h264_videotoolbox',
        '-c:a',
        'aac',
        '${dir.path}/land.mp4',
      ]);
      await make([
        '-f',
        'lavfi',
        '-i',
        'testsrc=s=360x640:r=24:d=6',
        '-f',
        'lavfi',
        '-i',
        'sine=f=660:d=6',
        '-shortest',
        '-c:v',
        'h264_videotoolbox',
        '-c:a',
        'aac',
        '${dir.path}/port.mp4',
      ]);
      await make([
        '-f',
        'lavfi',
        '-i',
        'color=c=orange@0.8:s=300x200,format=rgba',
        '-frames:v',
        '1',
        '${dir.path}/logo.png',
      ]);
      await make([
        '-f',
        'lavfi',
        '-i',
        'color=c=white@0:s=720x1280,format=rgba',
        '-frames:v',
        '1',
        '${dir.path}/txt.png',
      ]);
      await make([
        '-f',
        'lavfi',
        '-i',
        'sine=f=220:d=8',
        '-c:a',
        'libmp3lame',
        '${dir.path}/music.mp3',
      ]);
    });

    tearDownAll(() => dir.delete(recursive: true));

    for (final fit in FitMode.values) {
      test(
        'encodes a playable file of the right length · ${fit.name}',
        () async {
          final out = '${dir.path}/out_${fit.name}.mp4';
          final plan = buildExport(
            richProject(fit),
            ExportOptions(
              resolution: ExportResolution.p720,
              videoEncoder: 'h264_videotoolbox',
              outputPath: out,
            ),
            mediaPath: (m) => '${dir.path}/$m',
            textImages: {'txt': '${dir.path}/txt.png'},
          );
          final run = await Process.run(ffmpeg!, [
            '-loglevel',
            'error',
            ...plan.args,
          ]);
          expect(run.exitCode, 0, reason: run.stderr.toString());

          final probe = await Process.run(
            ffmpeg.replaceFirst('ffmpeg', 'ffprobe'),
            [
              '-v',
              'error',
              '-show_streams',
              '-show_format',
              '-of',
              'json',
              out,
            ],
          );
          final info =
              jsonDecode(probe.stdout as String) as Map<String, dynamic>;
          final streams = (info['streams'] as List)
              .cast<Map<String, dynamic>>();
          final v = streams.firstWhere((s) => s['codec_type'] == 'video');
          final a = streams.firstWhere((s) => s['codec_type'] == 'audio');
          expect(v['width'], 720);
          expect(v['height'], 1280);
          expect(a['sample_rate'], '48000');
          final duration = double.parse(info['format']['duration'] as String);
          expect(duration, closeTo(7, 0.15));
        },
        timeout: const Timeout(Duration(minutes: 2)),
      );
    }
  }, skip: ffmpeg == null ? 'FFmpeg is not installed on this machine' : false);
}
