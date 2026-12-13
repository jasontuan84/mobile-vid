import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/domain/chroma_key.dart';
import 'package:mobilevid/domain/clip_transform.dart';
import 'package:mobilevid/domain/color_effect.dart';
import 'package:mobilevid/domain/presets.dart';
import 'package:mobilevid/domain/project.dart';
import 'package:mobilevid/domain/visual_effect.dart';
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

/// [richProject] with an old film effect channel on top, from 1 s to 4 s.
Project withOldFilm(FitMode fit) {
  final p = richProject(fit);
  return p.copyWith(
    tracks: [
      const Track(
        id: 'fx',
        kind: ClipKind.effect,
        clips: [
          Clip(
            id: 'film',
            kind: ClipKind.effect,
            startUs: 1 * s,
            durationUs: 3 * s,
            visualEffect: VisualEffect.oldFilm,
            effectIntensity: 0.8,
          ),
        ],
      ),
      ...p.tracks,
    ],
  );
}

/// The filter names in a filter graph.
Set<String> filterNames(String graph) {
  // Quoted expressions may hold commas and semicolons.
  final plain = graph.replaceAll(RegExp(r"'[^']*'"), "''");
  final names = <String>{};
  for (final part in plain.split(RegExp('[,;]'))) {
    final t = part.replaceAll(RegExp(r'\[[^\]]*\]'), '').trim();
    final m = RegExp(r'^([a-z0-9_]+)').firstMatch(t);
    if (m != null) names.add(m.group(1)!);
  }
  return names;
}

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

  test('an effect channel applies while its clip lasts', () {
    final plan = buildExport(
      withOldFilm(FitMode.blur),
      const ExportOptions(
        resolution: ExportResolution.p720,
        videoEncoder: 'libopenh264',
        outputPath: 'out.mp4',
      ),
      mediaPath: (m) => '/media/$m',
      textImages: const {'txt': '/tmp/txt.png'},
    );
    final graph = plan.args[plan.args.indexOf('-filter_complex') + 1];
    // Cut at 1 s and 4 s (frames 30 and 120 at 30 fps) and joined again.
    expect(graph, contains('trim=start_frame=0:end_frame=30'));
    expect(graph, contains('trim=start_frame=30:end_frame=120'));
    expect(graph, contains('trim=start_frame=120:end_frame=210'));
    expect(graph, contains('concat=n=3'));
    expect(graph, contains('noise=c0s=22:c0f=t'));
    expect(graph, contains('vignette=angle=0.56000'));
    // Effect clips without particles need no input file.
    final plain = buildExport(
      richProject(FitMode.blur),
      const ExportOptions(
        resolution: ExportResolution.p720,
        videoEncoder: 'libopenh264',
        outputPath: 'out.mp4',
      ),
      mediaPath: (m) => '/media/$m',
      textImages: const {'txt': '/tmp/txt.png'},
    );
    int inputs(ExportPlan p) => p.args.where((a) => a == '-i').length;
    expect(inputs(plan), inputs(plain));
  });

  test('every effect uses only filters the app\'s FFmpeg has', () {
    final have = File('test/media/device_ffmpeg_filters.txt')
        .readAsLinesSync()
        .toSet();
    final film = filterNames(
      effectGraph(
        VisualEffect.oldFilm.spec,
        w: 720,
        h: 1280,
        fps: 30,
        startUs: 0,
        endUs: s,
      ),
    );
    expect(film, containsAll(['colorchannelmixer', 'hue', 'noise', 'trim']));
    for (final e in VisualEffect.values) {
      final graph = effectGraph(
        e.spec,
        w: 720,
        h: 1280,
        fps: 30,
        startUs: 0,
        endUs: s,
      );
      for (final name in filterNames(graph)) {
        expect(have, contains(name), reason: '${e.name} uses $name');
      }
    }
  });

  test('effect clips survive saving', () {
    final p = withOldFilm(FitMode.fit);
    final back = Project.fromJson(
      jsonDecode(jsonEncode(p.toJson())) as Map<String, Object?>,
    );
    final c = back.find('film')!.clip;
    expect(c.kind, ClipKind.effect);
    expect(c.visualEffect, VisualEffect.oldFilm);
    expect(c.effectIntensity, 0.8);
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

    test('every filter gives in FFmpeg what the preview computes', () async {
      const colors = [(200, 100, 50), (30, 140, 220), (128, 128, 128)];
      for (final e in ColorEffect.values) {
        if (e == ColorEffect.none) continue;
        for (final (r, g, b) in colors) {
          final hex = [
            r,
            g,
            b,
          ].map((v) => v.toRadixString(16).padLeft(2, '0')).join();
          final clip = Clip(
            id: 'x',
            kind: ClipKind.image,
            startUs: 0,
            durationUs: s,
            effect: e,
          );
          final run = await Process.run(ffmpeg!, [
            '-loglevel', 'error', //
            '-f', 'lavfi', '-i', 'color=c=0x$hex:s=8x8,format=rgb24',
            '-vf', clipEffectFilter(clip)!,
            '-frames:v', '1', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-',
          ], stdoutEncoding: null);
          expect(run.exitCode, 0, reason: run.stderr.toString());
          final px = run.stdout as List<int>;
          final want = e.matrix.apply(r.toDouble(), g.toDouble(), b.toDouble());
          for (var i = 0; i < 3; i++) {
            expect(
              px[i],
              closeTo(want[i], 2.5),
              reason: '${e.name} on #$hex, channel $i',
            );
          }
        }
      }
    });

    for (final (fit, film) in [
      for (final f in FitMode.values) (f, false),
      (FitMode.blur, true),
    ]) {
      test('encodes a playable file of the right length · ${fit.name}'
          '${film ? ' · old film' : ''}', () async {
        final out = '${dir.path}/out_${fit.name}_$film.mp4';
        final plan = buildExport(
          film ? withOldFilm(fit) : richProject(fit),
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
          ['-v', 'error', '-show_streams', '-show_format', '-of', 'json', out],
        );
        final info = jsonDecode(probe.stdout as String) as Map<String, dynamic>;
        final streams = (info['streams'] as List).cast<Map<String, dynamic>>();
        final v = streams.firstWhere((s) => s['codec_type'] == 'video');
        final a = streams.firstWhere((s) => s['codec_type'] == 'audio');
        expect(v['width'], 720);
        expect(v['height'], 1280);
        expect(a['sample_rate'], '48000');
        final duration = double.parse(info['format']['duration'] as String);
        expect(duration, closeTo(7, 0.15));
      }, timeout: const Timeout(Duration(minutes: 2)));
    }

    for (final fit in FitMode.values) {
      test('places a moved, turned and flipped photo where the preview does'
          ' · ${fit.name}', () async {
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
      }, timeout: const Timeout(Duration(minutes: 2)));
    }

    test('chroma key filters give what the preview shader computes', () async {
      // Even patches, so FFmpeg's 3x3 averaging changes nothing at their
      // centers: screen, dark screen, skin, spilled skin, a near green and
      // blue.
      const colors = [
        0x00B140,
        0x006E28,
        0xE6B496,
        0x96C88C,
        0x5AAA64,
        0x283CC8,
      ];
      const key = ChromaKey(similarity: 0.1, blend: 0.05, despill: 0.5);
      final patches = '${dir.path}/patches.png';
      final make = await Process.run(ffmpeg!, [
        '-y', '-loglevel', 'error', //
        for (final c in colors) ...[
          '-f', 'lavfi', '-i', //
          'color=c=0x${c.toRadixString(16).padLeft(6, '0')}:s=40x40',
        ],
        '-filter_complex', 'hstack=inputs=${colors.length}',
        '-frames:v', '1', patches,
      ]);
      expect(make.exitCode, 0, reason: make.stderr.toString());
      final run = await Process.run(ffmpeg, [
        '-loglevel', 'error', '-i', patches, //
        '-vf', chromaKeyFilters(key).join(','),
        '-frames:v', '1', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-',
      ], stdoutEncoding: null);
      expect(run.exitCode, 0, reason: run.stderr.toString());
      final px = run.stdout as List<int>;
      final width = 40 * colors.length;
      for (var i = 0; i < colors.length; i++) {
        final c = colors[i];
        final r = c >> 16, g = (c >> 8) & 0xFF, b = c & 0xFF;
        final o = (20 * width + i * 40 + 20) * 4;
        final alpha = keyAlpha(chromaDistance(r, g, b, key), key);
        expect(px[o + 3] / 255, closeTo(alpha, 0.05), reason: 'alpha of $i');
        if (alpha < 0.5) continue;
        final (dr, dg, db) = despillPixel(r / 255, g / 255, b / 255, key);
        expect(px[o], closeTo(dr * 255, 4), reason: 'red of $i');
        expect(px[o + 1], closeTo(dg * 255, 4), reason: 'green of $i');
        expect(px[o + 2], closeTo(db * 255, 4), reason: 'blue of $i');
      }
    });

    for (final fit in FitMode.values) {
      test('a keyed photo shows the channel below; on the bottom, black'
          ' · ${fit.name}', () async {
        // 200x100: green screen left, skin right.
        final photo = '${dir.path}/screen.png';
        final make = await Process.run(ffmpeg!, [
          '-y', '-loglevel', 'error', //
          '-f', 'lavfi', '-i', 'color=c=0x00B140:s=100x100',
          '-f', 'lavfi', '-i', 'color=c=0xE6B496:s=100x100',
          '-filter_complex', '[0][1]hstack', '-frames:v', '1', photo,
        ]);
        expect(make.exitCode, 0, reason: make.stderr.toString());
        final red = '${dir.path}/red.png';
        await Process.run(ffmpeg, [
          '-y', '-loglevel', 'error', '-f', 'lavfi', //
          '-i', 'color=c=red:s=720x1280', '-frames:v', '1', red,
        ]);

        Clip keyed(String id) => Clip(
          id: id,
          kind: ClipKind.image,
          startUs: 0,
          durationUs: 2 * s,
          media: 'screen.png',
          mediaWidth: 200,
          mediaHeight: 100,
          chromaKey: const ChromaKey(),
        );
        Future<List<int>> render(List<Track> tracks, String name) async {
          final out = '${dir.path}/$name.mp4';
          final plan = buildExport(
            Project(
              id: 'p',
              name: name,
              createdAt: DateTime.utc(2026),
              updatedAt: DateTime.utc(2026),
              fitMode: fit,
              tracks: tracks,
            ),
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
          return frame.stdout as List<int>;
        }

        List<int> at(List<int> px, int x, int y) {
          final i = (y * 720 + x) * 3;
          return px.sublist(i, i + 3);
        }

        // Over a red photo: the screen half shows red, the skin stays.
        final over = await render([
          Track(id: 'top', kind: ClipKind.image, clips: [keyed('k')]),
          const Track(
            id: 'bottom',
            kind: ClipKind.image,
            clips: [
              Clip(
                id: 'red',
                kind: ClipKind.image,
                startUs: 0,
                durationUs: 2 * s,
                media: 'red.png',
                mediaWidth: 720,
                mediaHeight: 1280,
              ),
            ],
          ),
        ], 'keyed_over_${fit.name}');
        final shown = at(over, 180, 640);
        expect(shown[0], greaterThan(200), reason: '$shown');
        expect(shown[1], lessThan(60), reason: '$shown');
        final skin = at(over, 540, 640);
        expect(skin[0], closeTo(0xE6, 12), reason: '$skin');
        expect(skin[1], closeTo(0xB4, 12), reason: '$skin');

        // Alone on the bottom channel: black through the screen.
        final alone = await render([
          Track(id: 'only', kind: ClipKind.image, clips: [keyed('k')]),
        ], 'keyed_alone_${fit.name}');
        final black = at(alone, fit == FitMode.fill ? 100 : 180, 640);
        expect(black.every((v) => v < 30), isTrue, reason: '$black');
      }, timeout: const Timeout(Duration(minutes: 2)));
    }
  }, skip: ffmpeg == null ? 'FFmpeg is not installed on this machine' : false);
}
