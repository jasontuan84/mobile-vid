import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/media/media_library.dart';

void main() {
  group('mediaTypeOf', () {
    test('sorts files by extension, case ignored', () {
      expect(mediaTypeOf('/a/b/photo.JPG'), MediaType.image);
      expect(mediaTypeOf('/a/clip.mp4'), MediaType.video);
      expect(mediaTypeOf('/a/song.m4a'), MediaType.audio);
    });

    test('leaves out other files, dotfiles and names without extension', () {
      expect(mediaTypeOf('/a/notes.pdf'), isNull);
      expect(mediaTypeOf('/a/.mp4'), isNull);
      expect(mediaTypeOf('/a.b/README'), isNull);
    });
  });

  group('listFolderSync', () {
    late Directory dir;

    setUp(() => dir = Directory.systemTemp.createTempSync('library_test'));
    tearDown(() => dir.deleteSync(recursive: true));

    File write(String name, DateTime modified, {int bytes = 4}) {
      final f = File('${dir.path}/$name')
        ..writeAsBytesSync(List.filled(bytes, 1));
      f.setLastModifiedSync(modified);
      return f;
    }

    test('lists media newest first and folders by name', () {
      write('old.jpg', DateTime(2020));
      write('new.mp3', DateTime(2024));
      write('mid.mov', DateTime(2022));
      write('doc.pdf', DateTime(2025));
      write('.hidden.jpg', DateTime(2025));
      write('empty.mp4', DateTime(2025), bytes: 0);
      Directory('${dir.path}/beta').createSync();
      Directory('${dir.path}/Alpha').createSync();
      Directory('${dir.path}/.thumbnails').createSync();

      final listing = listFolderSync(dir.path);

      expect(listing.files.map((f) => f.name), [
        'new.mp3',
        'mid.mov',
        'old.jpg',
      ]);
      expect(listing.files.map((f) => f.type), [
        MediaType.audio,
        MediaType.video,
        MediaType.image,
      ]);
      expect(listing.folders.map((p) => p.split('/').last), ['Alpha', 'beta']);
      expect(listing.count(null), 3);
      expect(listing.count(MediaType.video), 1);
    });

    test('throws for a folder that does not exist', () {
      expect(
        () => listFolderSync('${dir.path}/missing'),
        throwsA(isA<FileSystemException>()),
      );
    });
  });

  test('freeFileName never overwrites', () {
    final dir = Directory.systemTemp.createTempSync('free_name_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    expect(freeFileName(dir, 'song', 'm4a'), '${dir.path}/song.m4a');
    File('${dir.path}/song.m4a').writeAsStringSync('x');
    File('${dir.path}/song (2).m4a').writeAsStringSync('x');
    expect(freeFileName(dir, 'song', 'm4a'), '${dir.path}/song (3).m4a');
  });

  test('MediaEntry names', () {
    final e = MediaEntry(
      path: '/storage/Download/my.song.mp3',
      type: MediaType.audio,
      size: 1,
      modified: DateTime(2024),
    );
    expect(e.name, 'my.song.mp3');
    expect(e.stem, 'my.song');
  });

  group('folderPathOf', () {
    const root = '/storage/emulated/0';
    Uri tree(String id) => Uri.parse(
      'content://com.android.externalstorage.documents/tree/'
      '${Uri.encodeComponent(id)}',
    );

    test('maps the phone storage to the storage root', () {
      expect(
        folderPathOf(tree('primary:Download/Sub'), root),
        '$root/Download/Sub',
      );
      expect(folderPathOf(tree('primary:'), root), root);
    });

    test('maps a memory card to its volume', () {
      expect(
        folderPathOf(tree('1A2B-3C4D:DCIM'), root),
        '/storage/1A2B-3C4D/DCIM',
      );
    });

    test('takes raw paths and file URIs as they are', () {
      final raw = Uri.parse(
        'content://com.android.providers.downloads.documents/tree/'
        '${Uri.encodeComponent('raw:/storage/emulated/0/Download')}',
      );
      expect(folderPathOf(raw, root), '/storage/emulated/0/Download');
      expect(folderPathOf(Uri.file('/data/x'), root), '/data/x');
    });

    test('gives up on folders without a path', () {
      final drive = Uri.parse(
        'content://com.google.android.apps.docs.storage/tree/acc%3D1%3Bdoc%3D2',
      );
      expect(folderPathOf(drive, root), isNull);
    });
  });
}
