import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/data/project_store.dart';
import 'package:mobilevid/domain/color_effect.dart';
import 'package:mobilevid/domain/cover.dart';
import 'package:mobilevid/domain/presets.dart';
import 'package:mobilevid/domain/project.dart';
import 'package:mobilevid/media/cover_renderer.dart';
import 'package:mobilevid/media/export_builder.dart';

const s = usPerSecond;

String? _which(String name) {
  for (final dir in ['/opt/homebrew/bin', '/usr/local/bin', '/usr/bin']) {
    final f = File('$dir/$name');
    if (f.existsSync()) return f.path;
  }
  return null;
}

final ffmpeg = _which('ffmpeg');

Future<void> _run(List<String> args) async {
  final r = await Process.run(ffmpeg!, ['-loglevel', 'error', ...args]);
  if (r.exitCode != 0) throw Exception(r.stderr);
}

/// Red for the first two seconds, then blue for two.
Project _project({ProjectCover? cover}) => Project(
  id: 'p',
  name: 'Cover test',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
  aspect: AspectPreset.portrait9x16,
  fps: 30,
  cover: cover,
  tracks: const [
    Track(
      id: 'v',
      kind: ClipKind.image,
      clips: [
        Clip(
          id: 'red',
          kind: ClipKind.image,
          startUs: 0,
          durationUs: 2 * s,
          media: 'red.png',
        ),
        Clip(
          id: 'blue',
          kind: ClipKind.image,
          startUs: 2 * s,
          durationUs: 2 * s,
          media: 'blue.png',
        ),
      ],
    ),
  ],
);

/// The RGBA pixel of a PNG at fractions ([fx], [fy]) of its size.
Future<List<int>> _pixel(List<int> png, double fx, double fy) async {
  final codec = await ui.instantiateImageCodec(
    png is Uint8List ? png : Uint8List.fromList(png),
  );
  final image = (await codec.getNextFrame()).image;
  final data = (await image.toByteData())!;
  final x = (image.width * fx).floor(), y = (image.height * fy).floor();
  final i = (y * image.width + x) * 4;
  return [
    data.getUint8(i),
    data.getUint8(i + 1),
    data.getUint8(i + 2),
    data.getUint8(i + 3),
  ];
}

void main() {
  group('cover model', () {
    test('round-trips through JSON with the project', () {
      const cover = ProjectCover(
        source: CoverSource.image,
        media: 'photo.jpg',
        zoom: 1.5,
        cx: 0.4,
        effect: ColorEffect.warm,
        effectIntensity: 0.5,
        title: 'Hello',
        firstFrame: false,
      );
      final p = _project(cover: cover);
      final back = Project.fromJson(
        jsonDecode(jsonEncode(p.toJson())) as Map<String, Object?>,
      );
      expect(back.cover, cover);
      expect(_project().toJson().containsKey('cover'), isFalse);
      expect(p.copyWith(clearCover: true).cover, isNull);
      expect(p.copyWith(name: 'x').cover, cover);
    });

    test('a photo always covers the frame', () {
      // A square photo in a 9:16 frame fills the height.
      var r = coverImageRect(imageW: 100, imageH: 100, frameW: 90, frameH: 160);
      expect(r.width, 160);
      expect(r.left, -35);
      expect(r.top, 0);
      // Dragged far right, its left edge stops at the frame's.
      r = coverImageRect(
        imageW: 100,
        imageH: 100,
        frameW: 90,
        frameH: 160,
        cx: 5,
      );
      expect(r.left, 0);
      // Zoomed out below 1 it still covers.
      r = coverImageRect(
        imageW: 100,
        imageH: 100,
        frameW: 90,
        frameH: 160,
        zoom: 0.5,
      );
      expect(r.height, 160);
      final c = clampCoverCenter(
        imageW: 100,
        imageH: 100,
        frameW: 90,
        frameH: 160,
        zoom: 1,
        cx: -3,
        cy: 0.5,
      );
      // Pushed far left, it stops with its right edge on the frame's.
      expect(c.cx * 90, closeTo(10, 1e-9));
    });

    test('framesNear keeps only clips around the time', () {
      final p = _project().copyWith(
        tracks: [
          Track(
            id: 'v',
            kind: ClipKind.image,
            clips: [
              for (var i = 0; i < 6; i++)
                Clip(
                  id: 'c$i',
                  kind: ClipKind.image,
                  startUs: i * 4 * s,
                  durationUs: 4 * s,
                  media: 'x.png',
                ),
            ],
          ),
        ],
      );
      final ids = framesNear(p, 10 * s).allClips.map((c) => c.id).toList();
      expect(ids, ['c1', 'c2', 'c3']);
    });
  });

  group(
    'real FFmpeg',
    skip: ffmpeg == null ? 'ffmpeg not installed' : null,
    () {
      late Directory dir;
      late ProjectStore store;

      setUpAll(() async {
        dir = await Directory.systemTemp.createTemp('cover_test');
        store = ProjectStore(dir);
        final media = File(store.mediaPath('p', 'x')).parent;
        await media.create(recursive: true);
        for (final (name, color) in [
          ('red.png', 'red'),
          ('blue.png', 'blue'),
          // Left half green, right half yellow, to see the crop.
          ('photo.png', 'green'),
        ]) {
          await _run([
            '-f',
            'lavfi',
            '-i',
            'color=c=$color:s=400x400',
            if (name == 'photo.png') ...[
              '-vf',
              'drawbox=x=200:y=0:w=200:h=400:color=yellow:t=fill',
            ],
            '-frames:v',
            '1',
            '${media.path}/$name',
          ]);
        }
      });

      tearDownAll(() => dir.delete(recursive: true));

      test('buildStill draws the frame at the time asked', () async {
        for (final (at, blue) in [(1 * s, false), (3 * s, true)]) {
          final out = '${dir.path}/still_$at.png';
          await _run(
            buildStill(
              _project(),
              atUs: at,
              width: 90,
              height: 160,
              outputPath: out,
              mediaPath: (m) => store.mediaPath('p', m),
              textImages: const {},
            ).args,
          );
          final px = await _pixel(await File(out).readAsBytes(), 0.5, 0.5);
          expect(px[2] > 200, blue, reason: '$at: $px');
          expect(px[0] > 200, !blue, reason: '$at: $px');
        }
      });

      testWidgets('renders a frame cover with its filter', (tester) async {
        await tester.runAsync(() async {
          final renderer = CoverRenderer(store, ffmpeg: _run);
          final png = await renderer.renderPng(
            _project(
              cover: const ProjectCover(atUs: 3 * s, effect: ColorEffect.mono),
            ),
            90,
            160,
          );
          final px = await _pixel(png, 0.5, 0.5);
          // Blue made gray.
          expect((px[0] - px[2]).abs(), lessThan(12), reason: '$px');
        });
      });

      testWidgets('renders a photo cover cropped where it was moved', (
        tester,
      ) async {
        await tester.runAsync(() async {
          final renderer = CoverRenderer(store, ffmpeg: _run);
          Future<List<int>> centerOf(double cx) async => _pixel(
            await renderer.renderPng(
              _project(
                cover: ProjectCover(
                  source: CoverSource.image,
                  media: 'photo.png',
                  cx: cx,
                ),
              ),
              90,
              160,
            ),
            0.5,
            0.5,
          );
          // Photo pushed right shows its left (green) half in the middle.
          final right = await centerOf(1);
          expect(right[0] < 100 && right[1] > 100, isTrue, reason: '$right');
          // Pushed left shows the yellow half.
          final left = await centerOf(0);
          expect(left[0] > 200 && left[1] > 200, isTrue, reason: '$left');
        });
      });

      test('export puts the cover first and stores it in the MP4', () async {
        final cover = '${dir.path}/cover.png';
        await _run([
          '-f',
          'lavfi',
          '-i',
          'color=c=lime:s=360x640',
          '-frames:v',
          '1',
          cover,
        ]);
        final jpg = '${dir.path}/cover.jpg';
        await _run(['-y', '-i', cover, jpg]);
        final out = '${dir.path}/out.mp4';
        final plan = buildExport(
          _project(),
          ExportOptions(
            resolution: ExportResolution.p720,
            videoEncoder: 'h264_videotoolbox',
            outputPath: out,
            coverFrame: cover,
            attachedCover: jpg,
          ),
          mediaPath: (m) => store.mediaPath('p', m),
          textImages: const {},
        );
        await _run(plan.args);

        final probe = await Process.run(
          ffmpeg!.replaceFirst('ffmpeg', 'ffprobe'),
          ['-v', 'error', '-show_streams', '-of', 'json', out],
        );
        final streams =
            ((jsonDecode(probe.stdout as String) as Map)['streams'] as List)
                .cast<Map<String, dynamic>>();
        final video = streams.where((s) => s['codec_type'] == 'video').toList();
        expect(video, hasLength(2));
        expect(video[0]['codec_name'], 'h264');
        expect(video[1]['disposition']['attached_pic'], 1);

        Future<List<int>> frame(String at) async {
          final png = '${dir.path}/f_$at.png';
          await _run([
            '-y',
            '-ss',
            at,
            '-i',
            out,
            '-map',
            '0:v:0',
            '-frames:v',
            '1',
            png,
          ]);
          return _pixel(await File(png).readAsBytes(), 0.5, 0.5);
        }

        // First frame is the cover (lime), the next ones the red clip.
        final first = await frame('0');
        expect(first[1] > 200 && first[0] < 80, isTrue, reason: '$first');
        final later = await frame('0.5');
        expect(later[0] > 200 && later[1] < 80, isTrue, reason: '$later');
      });
    },
  );
}
