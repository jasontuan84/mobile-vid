/// Copying, moving and deleting media files for the file browser.
library;

import 'dart:io';

import 'media_library.dart';

/// Copies, or with [move] moves, the file at [source] into [dir] under a
/// free name, so nothing there is overwritten: "clip.mp4", then
/// "clip (2).mp4". Returns the new path. Moving a file into the folder it
/// is already in leaves it as it is.
Future<String> copyOrMoveInto(
  String source,
  Directory dir, {
  required bool move,
}) async {
  final slash = source.lastIndexOf('/');
  if (move && source.substring(0, slash) == _trim(dir.path)) return source;
  final name = source.substring(slash + 1);
  final dot = name.lastIndexOf('.');
  final stem = dot <= 0 ? name : name.substring(0, dot);
  final ext = dot <= 0 ? '' : name.substring(dot + 1);
  await dir.create(recursive: true);
  final target = ext.isEmpty
      ? _freeName(dir, stem)
      : freeFileName(dir, stem, ext);
  final file = File(source);
  if (move) {
    try {
      await file.rename(target);
      return target;
    } on FileSystemException {
      // Another volume: copy, then delete below.
    }
  }
  try {
    await file.copy(target);
  } on FileSystemException {
    // Leave no half-written copy behind.
    final partial = File(target);
    if (await partial.exists()) await partial.delete();
    rethrow;
  }
  if (move) await file.delete();
  return target;
}

String _trim(String path) => path.length > 1 && path.endsWith('/')
    ? path.substring(0, path.length - 1)
    : path;

String _freeName(Directory dir, String name) {
  var candidate = name;
  for (var i = 2; File('${dir.path}/$candidate').existsSync(); i++) {
    candidate = '$name ($i)';
  }
  return '${dir.path}/$candidate';
}
