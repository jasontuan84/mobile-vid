import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/domain/chroma_key.dart';
import 'package:mobilevid/domain/color_effect.dart';
import 'package:mobilevid/domain/project.dart';
import 'package:mobilevid/media/clip_export.dart';

import 'export_builder_test.dart' show ffmpegPath;

const s = usPerSecond;

void main() {
  test('what each clip can be saved as', () {
    const video = Clip(
      id: 'v',
      kind: ClipKind.video,
      startUs: 0,
      durationUs: s,
      hasAudio: true,
    );
    expect(exportKindsOf(video), [ClipExportKind.video, ClipExportKind.audio]);
    expect(
      exportKindsOf(
        const Clip(id: 'i', kind: ClipKind.image, startUs: 0, durationUs: s),
      ),
      [ClipExportKind.image],
    );
    // Without edits a video's sound is drawn out, not copied.
    expect(exportIsCopy(video, ClipExportKind.video, edits: false), isTrue);
    expect(exportIsCopy(video, ClipExportKind.audio, edits: false), isFalse);
    expect(
      exportExtension(
        video,
        ClipExportKind.audio,
        edits: true,
        sourceExtension: 'mov',
      ),
      'm4a',
    );
  });

  final ffmpeg = ffmpegPath();
  group('real FFmpeg', () {
    late Directory dir;
    late String movie, green;

    Future<void> run(List<String> args) async {
      final r = await Process.run(ffmpeg!, ['-loglevel', 'error', ...args]);
      expect(r.exitCode, 0, reason: r.stderr.toString());
    }

    Future<double> duration(String path) async {
      final r = await Process.run(ffmpeg!.replaceFirst('ffmpeg', 'ffprobe'), [
        '-v', 'error', '-show_entries', 'format=duration', //
        '-of', 'csv=p=0', path,
      ]);
      return double.parse(r.stdout.toString().trim());
    }

    setUpAll(() async {
      dir = await Directory.systemTemp.createTemp('clip_export');
      movie = '${dir.path}/movie.mp4';
      green = '${dir.path}/green.png';
      await run([
        '-y',
        '-f', 'lavfi', '-i', 'testsrc2=s=320x240:r=30:d=6', //
        '-f', 'lavfi', '-i', 'sine=f=440:d=6',
        '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-shortest',
        movie,
      ]);
      // A skin-toned box on a green screen.
      await run([
        '-y',
        '-f', 'lavfi', '-i', 'color=c=0x00B140:s=200x200', //
        '-vf', 'drawbox=x=60:y=60:w=80:h=80:color=0xE0B090:t=fill',
        '-frames:v', '1', green,
      ]);
    });
    tearDownAll(() => dir.delete(recursive: true));

    test('a video clip: its part, sped up, with its sound', () async {
      const clip = Clip(
        id: 'v',
        kind: ClipKind.video,
        startUs: 5 * s,
        durationUs: 2 * s,
        sourceInUs: s,
        speed: 1.5,
        hasAudio: true,
        volume: 0.5,
        fadeInUs: s ~/ 2,
        effect: ColorEffect.mono,
      );
      final out = '${dir.path}/v.mp4';
      final plan = buildClipExport(
        clip,
        ClipExportKind.video,
        input: movie,
        output: out,
        edits: true,
        videoEncoder: 'h264_videotoolbox',
      );
      await run(plan.args);
      expect(await duration(out), closeTo(2, 0.1));
      final streams = await Process.run(
        ffmpeg!.replaceFirst('ffmpeg', 'ffprobe'),
        [
          '-v',
          'error',
          '-show_entries',
          'stream=codec_type',
          '-of',
          'csv=p=0',
          out,
        ],
      );
      expect(streams.stdout.toString().trim().split('\n'), ['video', 'audio']);
    });

    test('its sound alone, and the whole source sound without edits', () async {
      const clip = Clip(
        id: 'v',
        kind: ClipKind.video,
        startUs: 0,
        durationUs: 2 * s,
        sourceInUs: s,
        hasAudio: true,
      );
      final cut = '${dir.path}/a.m4a';
      await run(
        buildClipExport(
          clip,
          ClipExportKind.audio,
          input: movie,
          output: cut,
          edits: true,
        ).args,
      );
      expect(await duration(cut), closeTo(2, 0.1));
      final whole = '${dir.path}/whole.m4a';
      await run(
        buildClipExport(
          clip,
          ClipExportKind.audio,
          input: movie,
          output: whole,
          edits: false,
        ).args,
      );
      expect(await duration(whole), closeTo(6, 0.1));
    });

    test('a keyed photo is a PNG with the screen cleared', () async {
      const clip = Clip(
        id: 'i',
        kind: ClipKind.image,
        startUs: 0,
        durationUs: s,
        chromaKey: ChromaKey(color: 0x00B140),
      );
      final ext = exportExtension(
        clip,
        ClipExportKind.image,
        edits: true,
        sourceExtension: 'png',
      );
      expect(ext, 'png');
      final out = '${dir.path}/i.$ext';
      await run(
        buildClipExport(
          clip,
          ClipExportKind.image,
          input: green,
          output: out,
          edits: true,
        ).args,
      );
      // Alpha of a corner pixel and of the box's center.
      Future<int> alphaAt(int x, int y) async {
        final r = await Process.run(ffmpeg!, [
          '-loglevel', 'error', '-i', out, //
          '-vf', 'crop=1:1:$x:$y,format=rgba', '-f', 'rawvideo', '-',
        ], stdoutEncoding: null);
        return (r.stdout as List<int>)[3];
      }

      expect(await alphaAt(5, 5), lessThan(10));
      expect(await alphaAt(100, 100), 255);
    });

    test('a keyed video turns the screen black', () async {
      final screen = '${dir.path}/screen.mp4';
      await run([
        '-y', '-loop', '1', '-i', green, '-t', '1', //
        '-c:v', 'libx264', '-pix_fmt', 'yuv420p', screen,
      ]);
      const clip = Clip(
        id: 'v',
        kind: ClipKind.video,
        startUs: 0,
        durationUs: s,
        chromaKey: ChromaKey(color: 0x00B140),
      );
      final out = '${dir.path}/keyed.mp4';
      await run(
        buildClipExport(
          clip,
          ClipExportKind.video,
          input: screen,
          output: out,
          edits: true,
          videoEncoder: 'h264_videotoolbox',
        ).args,
      );
      final r = await Process.run(ffmpeg!, [
        '-loglevel', 'error', '-i', out, '-frames:v', '1', //
        '-vf', 'crop=1:1:5:5,format=rgb24', '-f', 'rawvideo', '-',
      ], stdoutEncoding: null);
      final px = r.stdout as List<int>;
      expect(px.every((v) => v < 24), isTrue, reason: '$px');
    });
  }, skip: ffmpeg == null ? 'FFmpeg is not installed' : false);
}
