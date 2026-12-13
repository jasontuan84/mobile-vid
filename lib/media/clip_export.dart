/// Saving one clip from a channel on its own: a photo, a video or a sound.
///
/// With edits, the clip comes out as it plays in the project: its part of
/// the source, speed, chroma key, filter, volume and fades. Its place and
/// size on the frame (transform) belong to the project and are left out.
/// Without edits, the source file comes out whole.
library;

import '../domain/chroma_key.dart';
import '../domain/project.dart';
import 'export_builder.dart';

/// What a clip is saved as.
enum ClipExportKind { video, image, audio }

/// The kinds a clip can be saved as: a video also gives its sound alone.
List<ClipExportKind> exportKindsOf(Clip c) => switch (c.kind) {
  ClipKind.video => [
    ClipExportKind.video,
    if (c.hasAudio) ClipExportKind.audio,
  ],
  ClipKind.image => [ClipExportKind.image],
  ClipKind.audio => [ClipExportKind.audio],
  ClipKind.text || ClipKind.effect => const [],
};

/// Whether saving without edits is a plain copy of the source file.
bool exportIsCopy(Clip c, ClipExportKind kind, {required bool edits}) =>
    !edits &&
    switch (kind) {
      ClipExportKind.video || ClipExportKind.image => true,
      ClipExportKind.audio => c.kind == ClipKind.audio,
    };

/// File extension of the saved clip. [sourceExtension] is the media
/// file's, kept for copies.
String exportExtension(
  Clip c,
  ClipExportKind kind, {
  required bool edits,
  required String sourceExtension,
}) {
  if (exportIsCopy(c, kind, edits: edits)) return sourceExtension;
  return switch (kind) {
    ClipExportKind.video => 'mp4',
    // A keyed photo keeps its cleared parts transparent.
    ClipExportKind.image => c.chromaKey != null ? 'png' : 'jpg',
    ClipExportKind.audio => 'm4a',
  };
}

/// The FFmpeg command that saves [c] as [kind] from [input] to [output].
/// Not for copies (see [exportIsCopy]).
ExportPlan buildClipExport(
  Clip c,
  ClipExportKind kind, {
  required String input,
  required String output,
  required bool edits,
  int audioKbps = 192,
  String videoEncoder = 'libopenh264',
}) {
  assert(!exportIsCopy(c, kind, edits: edits));
  final cut = [
    if (edits) ...['-ss', _s(c.sourceInUs), '-t', _s(c.sourceSpanUs)],
    '-i',
    input,
  ];
  final audio = ['-c:a', 'aac', '-b:a', '${audioKbps}k', '-ar', '48000'];
  switch (kind) {
    case ClipExportKind.image:
      return ExportPlan(
        durationUs: 0,
        args: [
          '-y',
          '-i',
          input,
          if (_imageFilters(c).isNotEmpty) ...['-vf', _imageFilters(c)],
          '-frames:v',
          '1',
          if (c.chromaKey == null) ...['-q:v', '2'],
          output,
        ],
      );
    case ClipExportKind.audio:
      return ExportPlan(
        durationUs: edits ? c.durationUs : 0,
        args: [
          '-y',
          ...cut,
          '-vn',
          if (edits) ...['-af', _audioFilters(c)],
          ...audio,
          if (edits) ...['-t', _s(c.durationUs)],
          output,
        ],
      );
    case ClipExportKind.video:
      final sound = c.hasAudio && !c.muted;
      return ExportPlan(
        durationUs: c.durationUs,
        args: [
          '-y',
          ...cut,
          '-vf',
          _videoFilters(c),
          if (sound) ...['-af', _audioFilters(c)] else '-an',
          '-map',
          '0:v:0',
          if (sound) ...['-map', '0:a:0?'],
          '-c:v',
          videoEncoder,
          '-b:v',
          '10000k',
          '-pix_fmt',
          'yuv420p',
          if (sound) ...audio,
          '-t',
          _s(c.durationUs),
          '-movflags',
          '+faststart',
          output,
        ],
      );
  }
}

String _s(int us) => (us / usPerSecond).toStringAsFixed(3);

/// Key and grade a photo; a keyed one stays transparent.
String _imageFilters(Clip c) => [
  if (c.chromaKey != null) ...chromaKeyFilters(c.chromaKey!),
  ?clipEffectFilter(c),
].join(',');

/// Speed, key and grade a video. A video has no transparency, so cleared
/// parts become black, as on the bottom channel.
String _videoFilters(Clip c) => [
  c.speed != 1 ? 'setpts=(PTS-STARTPTS)/${c.speed}' : 'setpts=PTS-STARTPTS',
  if (c.chromaKey != null) ...[
    ...chromaKeyFilters(c.chromaKey!),
    'premultiply=inplace=1',
  ],
  ?clipEffectFilter(c),
  // Encoders want even sizes.
  'scale=trunc(iw/2)*2:trunc(ih/2)*2',
  'format=yuv420p',
].join(',');

/// Speed, cut, level and fade the sound, as in the project's mix.
String _audioFilters(Clip c) => [
  'aformat=sample_rates=48000:channel_layouts=stereo',
  'asetpts=PTS-STARTPTS',
  ...atempoFilters(c.speed),
  'atrim=duration=${_s(c.durationUs)}',
  if (c.volume != 1) 'volume=${c.volume.toStringAsFixed(3)}',
  if (c.fadeInUs > 0) 'afade=t=in:st=0:d=${_s(c.fadeInUs)}',
  if (c.fadeOutUs > 0)
    'afade=t=out:st=${_s(c.durationUs - c.fadeOutUs)}:d=${_s(c.fadeOutUs)}',
].join(',');
