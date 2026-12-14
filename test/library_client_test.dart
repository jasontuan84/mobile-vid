import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/data/library_client.dart';

void main() {
  late HttpServer server;
  late Directory tmp;
  final body = List<int>.generate(1000, (i) => i % 251);
  var lastRange = '';

  Map<String, Object?> itemJson() => {
    'id': 'abc',
    'kind': 'video',
    'title': 'Cảnh đẹp',
    'fileName': 'Cảnh đẹp.MP4',
    'size': body.length,
    'sha256': 'ab' * 32,
    'durationMs': 1500,
    'tags': [
      {'id': 1, 'name': 'Intro', 'slug': 'intro', 'color': '#f07a68'},
    ],
    'coverUrl': '/api/v1/media/abc/cover?v=1',
    'coverSmallUrl': null,
    'previewUrl': '/api/v1/media/abc/preview',
    'downloadUrl': '/api/v1/media/abc/download',
    'waveform': null,
    'downloads': 3,
  };

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('library_test');
    server = await HttpServer.bind('127.0.0.1', 0);
    server.listen((req) async {
      final res = req.response;
      switch (req.uri.path) {
        case '/api/v1/media':
          res.headers.contentType = ContentType.json;
          res.write(
            jsonEncode({
              'items': [itemJson()],
              'nextCursor': null,
              'total': 1,
              'echo': req.uri.queryParameters,
            }),
          );
        case '/api/v1/media/abc/download':
          lastRange = req.headers.value('range') ?? '';
          final m = RegExp(r'bytes=(\d+)-').firstMatch(lastRange);
          final from = m == null ? 0 : int.parse(m.group(1)!);
          if (from > 0) res.statusCode = 206;
          res.add(body.sublist(from));
        default:
          res.statusCode = 404;
      }
      await res.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    await tmp.delete(recursive: true);
  });

  LibraryClient client() => LibraryClient('http://127.0.0.1:${server.port}');

  test('lists items with URLs made absolute and the extension known', () async {
    final page = await client().list(query: 'canh', kind: LibraryKind.video);
    final item = page.items.single;
    expect(item.title, 'Cảnh đẹp');
    expect(item.extension, 'mp4');
    expect(item.tags.single.slug, 'intro');
    expect(
      item.coverUrl.toString(),
      'http://127.0.0.1:${server.port}/api/v1/media/abc/cover?v=1',
    );
    expect(page.nextCursor, isNull);
  });

  test('downloads, then resumes a part left behind', () async {
    final c = client();
    final item = (await c.list()).items.single;
    final part = File('${LibraryClient.cachedFile(tmp, item).path}.part')
      ..writeAsBytesSync(body.sublist(0, 400));
    final progress = <double>[];
    final file = await c.download(
      item,
      tmp,
      task: LibraryDownload(),
      onProgress: progress.add,
    );
    expect(lastRange, 'bytes=400-');
    expect(file.readAsBytesSync(), body);
    expect(part.existsSync(), isFalse);
    expect(progress.last, 1.0);

    // A second time it comes from the cache, without a request.
    lastRange = 'none';
    await c.download(item, tmp, task: LibraryDownload());
    expect(lastRange, 'none');
  });

  test('refuses an item whose hash could leave the cache folder', () {
    expect(
      () => LibraryItem.fromJson({
        ...itemJson(),
        'sha256': '../../shared_prefs/x',
      }, Uri.parse('http://x/')),
      throwsFormatException,
    );
  });

  test('a dead address is reported as offline', () async {
    final dead = LibraryClient('http://127.0.0.1:1');
    expect(
      dead.list(),
      throwsA(
        isA<LibraryException>().having((e) => e.offline, 'offline', true),
      ),
    );
    expect(await dead.ping(), isFalse);
  });
}
