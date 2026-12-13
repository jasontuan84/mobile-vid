import 'dart:io';

import 'package:file_picker/file_picker.dart';

import '../data/project_store.dart';
import '../domain/presets.dart';
import '../domain/project.dart';
import 'media_service.dart';

enum PickKind { visual, video, photo, audio }

/// Picks files with the system picker. Returns their paths, or an empty
/// list if the user cancels.
///
/// On Android every kind opens the document browser, which shows all
/// folders (Downloads, SD card, cloud drives) and needs no storage
/// permission. The image and video types would open the Photo Picker
/// instead, which lists only the gallery. iOS keeps the Photos library for
/// pictures and videos.
Future<List<String>> pickMedia(PickKind kind, {bool multiple = true}) async {
  final FileType type;
  final List<String>? extensions;
  if (kind == PickKind.audio || Platform.isAndroid) {
    type = FileType.custom;
    extensions = switch (kind) {
      PickKind.visual => [...importVideoExtensions, ...importImageExtensions],
      PickKind.video => importVideoExtensions,
      PickKind.photo => importImageExtensions,
      PickKind.audio => importAudioExtensions,
    };
  } else {
    type = switch (kind) {
      PickKind.visual => FileType.media,
      PickKind.video => FileType.video,
      PickKind.photo || PickKind.audio => FileType.image,
    };
    extensions = null;
  }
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
  return importImageExtensions.any((e) => p.endsWith('.$e'));
}
