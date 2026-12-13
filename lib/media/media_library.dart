/// Lists the photos, videos and sounds in a folder for the file browser.
///
/// A folder can hold thousands of files, so the listing runs in a
/// background isolate and only reads names and file stats: no decoding.
/// The page then shows it a screenful at a time.
library;

import 'dart:io';
import 'dart:isolate';

import '../domain/presets.dart';

/// What a file holds, judged by its extension.
enum MediaType { image, video, audio }

final _byExtension = <String, MediaType>{
  for (final e in importImageExtensions) e: MediaType.image,
  for (final e in importVideoExtensions) e: MediaType.video,
  for (final e in importAudioExtensions) e: MediaType.audio,
};

/// The media type of [path], or null for any other file.
MediaType? mediaTypeOf(String path) {
  final slash = path.lastIndexOf(Platform.pathSeparator);
  final dot = path.lastIndexOf('.');
  if (dot <= slash + 1) return null; // No extension, or a dotfile.
  return _byExtension[path.substring(dot + 1).toLowerCase()];
}

/// One media file in a folder.
class MediaEntry {
  const MediaEntry({
    required this.path,
    required this.type,
    required this.size,
    required this.modified,
  });

  final String path;
  final MediaType type;
  final int size;
  final DateTime modified;

  String get name => path.substring(path.lastIndexOf('/') + 1);

  /// File name without its extension.
  String get stem {
    final n = name;
    final dot = n.lastIndexOf('.');
    return dot <= 0 ? n : n.substring(0, dot);
  }
}

/// A folder's media, newest first, and the folders inside it by name.
class FolderListing {
  const FolderListing({required this.files, required this.folders});

  final List<MediaEntry> files;
  final List<String> folders;

  int count(MediaType? type) =>
      type == null ? files.length : files.where((f) => f.type == type).length;
}

/// Lists [dir] in a background isolate. Hidden files and folders are left
/// out. Throws a [FileSystemException] when the folder cannot be read.
Future<FolderListing> listFolder(String dir) =>
    Isolate.run(() => listFolderSync(dir));

/// [listFolder] on the calling isolate.
FolderListing listFolderSync(String dir) {
  final files = <MediaEntry>[];
  final folders = <String>[];
  for (final e in Directory(dir).listSync(followLinks: false)) {
    final name = e.path.substring(e.path.lastIndexOf('/') + 1);
    if (name.startsWith('.')) continue;
    if (e is Directory) {
      folders.add(e.path);
      continue;
    }
    if (e is! File) continue;
    final type = mediaTypeOf(e.path);
    if (type == null) continue;
    final FileStat stat;
    try {
      stat = e.statSync();
    } on FileSystemException {
      continue; // Gone or unreadable since the listing.
    }
    if (stat.size == 0) continue; // Still downloading, or broken.
    files.add(
      MediaEntry(
        path: e.path,
        type: type,
        size: stat.size,
        modified: stat.modified,
      ),
    );
  }
  files.sort((a, b) => b.modified.compareTo(a.modified));
  folders.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return FolderListing(files: files, folders: folders);
}

/// A free file name in [dir] for [stem] and [ext]: "song_vocals.m4a",
/// then "song_vocals (2).m4a" and so on, so nothing is overwritten.
String freeFileName(Directory dir, String stem, String ext) {
  var name = '$stem.$ext';
  for (var i = 2; File('${dir.path}/$name').existsSync(); i++) {
    name = '$stem ($i).$ext';
  }
  return '${dir.path}/$name';
}

/// The file path of a folder picked in Android's folder picker, from its
/// tree URI, e.g. content://com.android.externalstorage.documents/tree/
/// primary%3ADownload%2FSub to [root]/Download/Sub. [root] is the top of
/// shared storage. Null for folders that have no file path, such as cloud
/// drives.
String? folderPathOf(Uri uri, String root) {
  if (uri.scheme == 'file') return uri.toFilePath();
  if (uri.scheme != 'content') return null;
  final segments = uri.pathSegments;
  final i = segments.indexOf('tree');
  if (i < 0 || i + 1 >= segments.length) return null;
  final id = segments[i + 1];
  if (id.startsWith('raw:')) return id.substring(4);
  if (uri.authority != 'com.android.externalstorage.documents') return null;
  final colon = id.indexOf(':');
  if (colon < 0) return null;
  final volume = id.substring(0, colon);
  final rel = id.substring(colon + 1);
  final base = volume == 'primary' ? root : '/storage/$volume';
  return rel.isEmpty ? base : '$base/$rel';
}
