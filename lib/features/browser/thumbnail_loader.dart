import 'dart:async';
import 'dart:io';

import '../../media/media_library.dart';
import '../../media/media_service.dart';

/// Makes small JPEG frames of videos for the browser grid.
///
/// FFmpeg is slow next to scrolling, so at most [_parallel] run at once and
/// the newest request goes first: the tiles on screen now beat the ones
/// scrolled past. A tile that leaves the screen before its turn cancels
/// its request. Frames are kept on disk, keyed by path, size and date, so
/// a folder opens instantly the second time.
class ThumbnailLoader {
  ThumbnailLoader(this.media, this.cacheDir);

  final MediaService media;
  final Directory cacheDir;

  static const _parallel = 2;

  // Keyed like the files on disk, by [cacheKey], so a file replaced under
  // the same name gets a new frame and not the old one's.
  final _done = <String, File?>{};
  final _waiting = <_Job>[];
  final _running = <String, Future<File?>>{};
  var _active = 0;
  var _disposed = false;

  /// A finished frame, without waiting. Null if not made yet or failed.
  File? cached(MediaEntry e) => _done[cacheKey(e)];

  /// The frame of [e], or null if it could not be made or was cancelled.
  Future<File?> load(MediaEntry e) {
    final key = cacheKey(e);
    if (_done.containsKey(key)) return Future.value(_done[key]);
    final running = _running[key];
    if (running != null) return running;
    for (final j in _waiting) {
      if (cacheKey(j.entry) == key) return j.completer.future;
    }
    final job = _Job(e);
    _waiting.add(job);
    _pump();
    return job.completer.future;
  }

  /// Drops [e]'s request if it has not started.
  void cancel(MediaEntry e) {
    final key = cacheKey(e);
    final i = _waiting.indexWhere((j) => cacheKey(j.entry) == key);
    if (i < 0) return;
    _waiting.removeAt(i).completer.complete(null);
  }

  void dispose() {
    _disposed = true;
    for (final j in _waiting) {
      j.completer.complete(null);
    }
    _waiting.clear();
  }

  void _pump() {
    while (!_disposed && _active < _parallel && _waiting.isNotEmpty) {
      final job = _waiting.removeLast(); // Newest first.
      _active++;
      final key = cacheKey(job.entry);
      final future = _make(job.entry);
      _running[key] = future;
      future.then((file) {
        _active--;
        _running.remove(key);
        _done[key] = file;
        job.completer.complete(file);
        _pump();
      });
    }
  }

  Future<File?> _make(MediaEntry e) async {
    final out = File('${cacheDir.path}/${cacheKey(e)}.jpg');
    try {
      if (await out.exists()) return out;
      await cacheDir.create(recursive: true);
      // Half a second in skips the black first frame of many clips; very
      // short clips fall back to the start.
      for (final at in const [500000, 0]) {
        try {
          await media.grabFrame(e.path, at, out.path, width: 256, quality: 6);
          if (await out.exists() && await out.length() > 0) return out;
        } on MediaException {
          // Try the next time.
        }
      }
    } on FileSystemException {
      // No frame.
    }
    return null;
  }
}

class _Job {
  _Job(this.entry);

  final MediaEntry entry;
  final completer = Completer<File?>();
}

/// A name for [e]'s cached frame that changes when the file does. FNV-1a,
/// as String.hashCode differs between runs.
String cacheKey(MediaEntry e) {
  var h = 0x811c9dc5;
  for (final c
      in '${e.path}|${e.size}|${e.modified.millisecondsSinceEpoch}'.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xffffffff;
  }
  return h.toRadixString(16).padLeft(8, '0');
}
