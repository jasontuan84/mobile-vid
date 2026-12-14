import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/media/file_ops.dart';

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('file_ops_test');
  });

  tearDown(() => root.delete(recursive: true));

  File write(String rel, String body) => File('${root.path}/$rel')
    ..createSync(recursive: true)
    ..writeAsStringSync(body);

  test('copies under the same name and keeps the original', () async {
    final src = write('a/clip.mp4', 'x');
    final out = await copyOrMoveInto(
      src.path,
      Directory('${root.path}/b'),
      move: false,
    );
    expect(out, '${root.path}/b/clip.mp4');
    expect(File(out).readAsStringSync(), 'x');
    expect(src.existsSync(), isTrue);
  });

  test('never overwrites: picks a free name', () async {
    final src = write('a/clip.mp4', 'new');
    write('b/clip.mp4', 'old');
    write('b/clip (2).mp4', 'old');
    final out = await copyOrMoveInto(
      src.path,
      Directory('${root.path}/b'),
      move: true,
    );
    expect(out, '${root.path}/b/clip (3).mp4');
    expect(File(out).readAsStringSync(), 'new');
    expect(File('${root.path}/b/clip.mp4').readAsStringSync(), 'old');
    expect(src.existsSync(), isFalse);
  });

  test('moving into its own folder leaves the file alone', () async {
    final src = write('a/clip.mp4', 'x');
    final out = await copyOrMoveInto(
      src.path,
      Directory('${root.path}/a/'),
      move: true,
    );
    expect(out, src.path);
    expect(src.existsSync(), isTrue);
    expect(Directory('${root.path}/a').listSync(), hasLength(1));
  });

  test('copying into its own folder makes a numbered copy', () async {
    final src = write('a/song.m4a', 'x');
    final out = await copyOrMoveInto(
      src.path,
      Directory('${root.path}/a'),
      move: false,
    );
    expect(out, '${root.path}/a/song (2).m4a');
  });
}
