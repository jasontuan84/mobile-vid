/// The MobileVID library service: a shared catalog of videos and sounds
/// to search and download into a project. See backend/ in this repository.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Where the library is when the settings name none: the live service.
/// To use a library on your own computer from the emulator, build with
/// --dart-define=LIBRARY_URL=http://10.0.2.2:8080 or set the address in
/// Settings.
const defaultLibraryUrl = String.fromEnvironment(
  'LIBRARY_URL',
  defaultValue: 'https://mobilevid.tuanquynh.com',
);

enum LibraryKind { video, audio }

enum LibrarySort { newest, popular, title, duration }

class LibraryTag {
  const LibraryTag({
    required this.name,
    required this.slug,
    this.color,
    this.count = 0,
  });

  factory LibraryTag.fromJson(Map<String, dynamic> j) => LibraryTag(
    name: j['name'] as String,
    slug: j['slug'] as String,
    color: j['color'] as String?,
    count: (j['count'] as int?) ?? 0,
  );

  final String name;
  final String slug;

  /// "#rrggbb", or null for the default.
  final String? color;

  /// Published items with this tag.
  final int count;
}

final _sha256 = RegExp(r'^[0-9a-f]{64}$');

class LibraryItem {
  const LibraryItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.fileName,
    required this.size,
    required this.sha256,
    required this.tags,
    required this.previewUrl,
    required this.downloadUrl,
    this.durationMs,
    this.width,
    this.height,
    this.coverUrl,
    this.coverSmallUrl,
    this.waveform,
    this.downloads = 0,
  });

  factory LibraryItem.fromJson(Map<String, dynamic> j, Uri base) {
    Uri? url(Object? p) => p is String ? base.resolve(p) : null;
    // Names the cached file, so it must be nothing but a hash: a server
    // could otherwise steer the download out of the cache folder.
    final sha256 = j['sha256'] as String;
    if (!_sha256.hasMatch(sha256)) {
      throw const FormatException('Bad sha256 in library item');
    }
    return LibraryItem(
      id: j['id'] as String,
      kind: j['kind'] == 'audio' ? LibraryKind.audio : LibraryKind.video,
      title: j['title'] as String,
      fileName: j['fileName'] as String? ?? j['title'] as String,
      size: j['size'] as int,
      sha256: sha256,
      durationMs: j['durationMs'] as int?,
      width: j['width'] as int?,
      height: j['height'] as int?,
      tags: [
        for (final t in (j['tags'] as List? ?? const []))
          LibraryTag.fromJson(t as Map<String, dynamic>),
      ],
      coverUrl: url(j['coverUrl']),
      coverSmallUrl: url(j['coverSmallUrl']),
      previewUrl: url(j['previewUrl'])!,
      downloadUrl: url(j['downloadUrl'])!,
      waveform: (j['waveform'] as List?)?.cast<int>(),
      downloads: (j['downloads'] as int?) ?? 0,
    );
  }

  final String id;
  final LibraryKind kind;
  final String title;
  final String fileName;
  final int size;
  final String sha256;
  final int? durationMs;
  final int? width;
  final int? height;
  final List<LibraryTag> tags;
  final Uri? coverUrl;
  final Uri? coverSmallUrl;
  final Uri previewUrl;
  final Uri downloadUrl;

  /// Peak levels 0-255 across the sound, for audio.
  final List<int>? waveform;
  final int downloads;

  /// The extension of the uploaded file, lower case, e.g. "mp4".
  String get extension {
    final dot = fileName.lastIndexOf('.');
    final ext = dot < 0 ? '' : fileName.substring(dot + 1).toLowerCase();
    return RegExp(r'^[a-z0-9]{1,5}$').hasMatch(ext)
        ? ext
        : (kind == LibraryKind.audio ? 'm4a' : 'mp4');
  }
}

class LibraryPage {
  const LibraryPage(this.items, this.nextCursor, this.total);

  final List<LibraryItem> items;

  /// Null on the last page.
  final String? nextCursor;
  final int total;
}

/// The library could not be reached, or answered with an error.
class LibraryException implements Exception {
  const LibraryException(this.message, {this.offline = false});

  final String message;

  /// No connection to the service at all.
  final bool offline;

  @override
  String toString() => 'LibraryException: $message';
}

/// A download that can be stopped.
class LibraryDownload {
  HttpClientRequest? _request;
  var _cancelled = false;

  bool get cancelled => _cancelled;

  void cancel() {
    _cancelled = true;
    _request?.abort();
  }
}

class LibraryClient {
  LibraryClient(String baseUrl) : base = Uri.parse(_withSlash(baseUrl));

  final Uri base;
  final _http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10)
    ..idleTimeout = const Duration(seconds: 15);

  static String _withSlash(String s) => s.endsWith('/') ? s : '$s/';

  void close() => _http.close(force: true);

  Future<Object?> _getJson(String path, [Map<String, String>? query]) async {
    final uri = base.resolve(path).replace(queryParameters: query);
    try {
      final req = await _http.getUrl(uri);
      final res = await req.close().timeout(const Duration(seconds: 20));
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) {
        throw LibraryException('HTTP ${res.statusCode}');
      }
      return jsonDecode(body);
    } on SocketException catch (e) {
      throw LibraryException(e.message, offline: true);
    } on TimeoutException {
      throw const LibraryException('Timed out', offline: true);
    } on HttpException catch (e) {
      throw LibraryException(e.message, offline: true);
    } on FormatException catch (e) {
      throw LibraryException(e.message);
    }
  }

  /// Published items matching [query], searched without diacritics; with
  /// [tags] (slugs), only items that have them all.
  Future<LibraryPage> list({
    String query = '',
    LibraryKind? kind,
    List<String> tags = const [],
    LibrarySort sort = LibrarySort.newest,
    String? cursor,
    int limit = 30,
  }) async {
    final json = await _getJson('api/v1/media', {
      if (query.trim().isNotEmpty) 'q': query.trim(),
      if (kind != null) 'kind': kind.name,
      if (tags.isNotEmpty) 'tags': tags.join(','),
      'sort': sort.name,
      'cursor': ?cursor,
      'limit': '$limit',
    }) as Map<String, dynamic>;
    return LibraryPage(
      [for (final i in json['items'] as List) ?_parse(i)],
      json['nextCursor'] as String?,
      json['total'] as int,
    );
  }

  /// An item, or null for one that does not parse, so a single bad
  /// entry does not hide the rest of the page.
  LibraryItem? _parse(Object? json) {
    try {
      return LibraryItem.fromJson(json! as Map<String, dynamic>, base);
    } on Object {
      return null;
    }
  }

  Future<List<LibraryTag>> tags() async => [
    for (final t in await _getJson('api/v1/tags') as List)
      LibraryTag.fromJson(t as Map<String, dynamic>),
  ];

  /// Whether the service answers at all.
  Future<bool> ping() async {
    try {
      await _getJson('api/v1/health');
      return true;
    } on LibraryException {
      return false;
    }
  }

  /// Where [item] is kept once downloaded: named by its content, so the
  /// same file is never fetched twice.
  static File cachedFile(Directory cacheDir, LibraryItem item) =>
      File('${cacheDir.path}/${item.sha256}.${item.extension}');

  /// Downloads [item] into [cacheDir], resuming a part left by an earlier
  /// try. Gives the finished file, or throws [LibraryException]; when
  /// [task] is cancelled the part stays for next time.
  Future<File> download(
    LibraryItem item,
    Directory cacheDir, {
    required LibraryDownload task,
    void Function(double progress)? onProgress,
  }) async {
    final done = cachedFile(cacheDir, item);
    if (await done.exists() && await done.length() == item.size) return done;
    await cacheDir.create(recursive: true);
    final part = File('${done.path}.part');
    var have = await part.exists() ? await part.length() : 0;
    if (have > item.size) {
      await part.delete();
      have = 0;
    }
    try {
      final req = await _http.getUrl(item.downloadUrl);
      task._request = req;
      if (task.cancelled) req.abort();
      if (have > 0) req.headers.set(HttpHeaders.rangeHeader, 'bytes=$have-');
      final res = await req.close();
      if (res.statusCode == 200) {
        have = 0; // The server sent it all again.
      } else if (res.statusCode != 206) {
        throw LibraryException('HTTP ${res.statusCode}');
      }
      final sink = part.openWrite(
        mode: have > 0 ? FileMode.append : FileMode.write,
      );
      var got = have;
      try {
        await for (final chunk in res) {
          sink.add(chunk);
          got += chunk.length;
          onProgress?.call(item.size == 0 ? 0 : got / item.size);
        }
      } finally {
        await sink.close();
      }
      if (got != item.size) throw const LibraryException('Incomplete');
      return await part.rename(done.path);
    } on SocketException catch (e) {
      throw LibraryException(e.message, offline: true);
    } on HttpException catch (e) {
      throw LibraryException(e.message, offline: !task.cancelled);
    }
  }
}
