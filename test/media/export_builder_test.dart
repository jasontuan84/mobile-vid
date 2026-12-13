import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/domain/clip_transform.dart';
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

    for (final fit in FitMode.values) {
      test(
        'places a moved, turned and flipped photo where the preview does'
        ' · ${fit.name}',
        () async {
          // 200x100: red left half, green right half.
          final photo = '${dir.path}/halves.png';
          final make = await Process.run(ffmpeg!, [
            '-y', '-loglevel', 'error', //
            '-f', 'lavfi', '-i', 'color=c=red:s=100x100',
            '-f', 'lavfi', '-i', 'color=c=lime:s=100x100',
            '-filter_complex', '[0][1]hstack', '-frames:v', '1', photo,
          ]);
          expect(make.exitCode, 0, reason: make.stderr.toString());

          // Home box in 720x1280 is 720x360; at half size and a quarter
          // turn the photo stands 180 wide and 360 tall around (180, 320).
          // Turned clockwise, its left half would be on top; flipped first,
          // the green half is.
          const t = ClipTransform(
            x: 0.25,
            y: 0.25,
            scaleX: 0.5,
            scaleY: 0.5,
            rotation: 90,
            flipX: true,
          );
          final project = Project(
            id: 'p',
            name: 'Transform',
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
            fitMode: fit,
            tracks: [
              const Track(
                id: 'top',
                kind: ClipKind.image,
                clips: [
                  Clip(
                    id: 'photo',
                    kind: ClipKind.image,
                    startUs: 0,
                    durationUs: 2 * s,
                    media: 'halves.png',
                    mediaWidth: 200,
                    mediaHeight: 100,
                    transform: t,
                  ),
                ],
              ),
              const Track(
                id: 'bottom',
                kind: ClipKind.video,
                clips: [
                  Clip(
                    id: 'v',
                    kind: ClipKind.video,
                    startUs: 0,
                    durationUs: 2 * s,
                    media: 'land.mp4',
                    sourceDurationUs: 6 * s,
                    mediaWidth: 640,
                    mediaHeight: 360,
                    hasAudio: true,
                    transform: ClipTransform(x: 0.5, y: 0.8, rotation: 10),
                  ),
                ],
              ),
            ],
          );
          final out = '${dir.path}/transform_${fit.name}.mp4';
          final plan = buildExport(
            project,
            ExportOptions(
              resolution: ExportResolution.p720,
              videoEncoder: 'h264_videotoolbox',
              outputPath: out,
            ),
            mediaPath: (m) => '${dir.path}/$m',
            textImages: const {},
          );
          final run = await Process.run(ffmpeg, [
            '-loglevel',
            'error',
            ...plan.args,
          ]);
          expect(run.exitCode, 0, reason: run.stderr.toString());

          final frame = await Process.run(ffmpeg, [
            '-loglevel', 'error', '-ss', '1', '-i', out, //
            '-frames:v', '1', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-',
          ], stdoutEncoding: null);
          final px = frame.stdout as List<int>;
          expect(px.length, 720 * 1280 * 3);
          List<int> at(int x, int y) {
            final i = (y * 720 + x) * 3;
            return px.sublist(i, i + 3);
          }

          bool isGreen(List<int> c) => c[1] > 180 && c[0] < 90;
          bool isRed(List<int> c) => c[0] > 180 && c[1] < 90;
          expect(isGreen(at(180, 220)), isTrue, reason: '${at(180, 220)}');
          expect(isRed(at(180, 420)), isTrue, reason: '${at(180, 420)}');
          // Outside the turned box: neither.
          for (final p in [(300, 320), (180, 520), (60, 320)]) {
            final c = at(p.$1, p.$2);
            expect(isRed(c) || isGreen(c), isFalse, reason: '$p $c');
          }
        },
        timeout: const Timeout(Duration(minutes: 2)),
      );
    }
  }, skip: ffmpeg == null ? 'FFmpeg is not installed on this machine' : false);
}
