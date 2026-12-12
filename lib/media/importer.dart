import 'package:file_picker/file_picker.dart';

import '../data/project_store.dart';
import '../domain/presets.dart';
import '../domain/project.dart';
import 'media_service.dart';

enum PickKind { visual, video, photo, audio }

/// Picks files with the system picker. Returns their paths, or an empty
/// list if the user cancels.
Future<List<String>> pickMedia(PickKind kind, {bool multiple = true}) async {
  final type = switch (kind) {
    PickKind.visual => FileType.media,
    PickKind.video => FileType.video,
    PickKind.photo => FileType.image,
    PickKind.audio => FileType.custom,
  };
  final extensions = kind == PickKind.audio ? importAudioExtensions : null;
  final files = multiple
      ? await FilePicker.pickFiles(type: type, allowedExtensions: extensions)
      : [?await FilePicker.pickFile(type: type, allowedExtensions: extensions)];
  return [
    for (final f in files)
      if (f.path != null) f.path!,
  ];
}

/// Imports a picked file into a project and makes a clip of it starting at
/// [startUs]. The clip's kind follows what the file holds.
Future<Clip> importAsClip(
  MediaService media,
  String projectId,
  String path, {
  int startUs = 0,
}) async {
  final imported = await media.import(projectId, path);
  final info = imported.info;
  final isVideo =
      info.hasVideo && (info.durationUs ?? 0) > 0 && !_isStill(path);
  if (isVideo) {
    return Clip(
      id: newId(),
      kind: ClipKind.video,
      startUs: startUs,
      durationUs: info.durationUs!,
      media: imported.fileName,
      sourceDurationUs: info.durationUs,
      mediaWidth: info.width,
      mediaHeight: info.height,
      hasAudio: info.hasAudio,
    );
  }
  if (info.hasVideo) {
    return Clip(
      id: newId(),
      kind: ClipKind.image,
      startUs: startUs,
      durationUs: defaultImageUs,
      media: imported.fileName,
      mediaWidth: info.width,
      mediaHeight: info.height,
    );
  }
  if (info.hasAudio && (info.durationUs ?? 0) > 0) {
    return Clip(
      id: newId(),
      kind: ClipKind.audio,
      startUs: startUs,
      durationUs: info.durationUs!,
      media: imported.fileName,
      sourceDurationUs: info.durationUs,
    );
  }
  throw MediaException('Unsupported file: $path');
}

/// Image files can report a tiny duration through FFprobe; treat them as
/// photos by their extension.
bool _isStill(String path) {
  final p = path.toLowerCase();
  return [
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.heic',
    '.heif',
    '.gif',
    '.bmp',
  ].any(p.endsWith);
}
