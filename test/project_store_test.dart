import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/data/project_store.dart';

void main() {
  late Directory dir;
  late ProjectStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('store');
    store = ProjectStore(dir);
  });
  tearDown(() => dir.delete(recursive: true));

  Future<String> make(String name, DateTime at) async {
    final p = await store.create(name);
    await store.save(p.copyWith(updatedAt: at));
    return p.id;
  }

  test('lists ids last edited first, and loads a page of them', () async {
    final a = await make('a', DateTime(2026, 1, 1));
    final b = await make('b', DateTime(2026, 3, 1));
    final c = await make('c', DateTime(2026, 2, 1));
    final ids = await store.ids();
    expect(ids, [b, c, a]);
    final page = await store.summaries(ids.skip(1).take(2));
    expect(page.map((s) => s.project.name), ['c', 'a']);
  });

  test('a fresh store reads the index, not every project', () async {
    final a = await make('a', DateTime(2026, 1, 1));
    final b = await make('b', DateTime(2026, 2, 1));
    // Break a's file: listing ids must not need it.
    await File('${dir.path}/$a/project.json').writeAsString('{');
    expect(await ProjectStore(dir).ids(), [b, a]);
  });

  test('rebuilds a missing index and forgets deleted projects', () async {
    final a = await make('a', DateTime(2026, 1, 1));
    final b = await make('b', DateTime(2026, 2, 1));
    await File('${dir.path}/index.json').delete();
    final fresh = ProjectStore(dir);
    expect(await fresh.ids(), [b, a]);
    expect(File('${dir.path}/index.json').existsSync(), isTrue);

    await Directory('${dir.path}/$b').delete(recursive: true);
    expect(await fresh.ids(), [a]);
    final saved =
        jsonDecode(File('${dir.path}/index.json').readAsStringSync()) as Map;
    expect(saved.keys, [a]);
  });

  test('rename, duplicate and delete keep the order right', () async {
    final a = await make('a', DateTime(2026, 1, 1));
    final b = await make('b', DateTime(2026, 2, 1));
    await store.rename(a, 'a2');
    expect(await store.ids(), [a, b]);
    final copy = await store.duplicate(b, 'b copy');
    expect(await store.ids(), [copy.id, a, b]);
    await store.delete(a);
    expect(await store.ids(), [copy.id, b]);
  });

  test('search and tag filter read the index, and count tags', () async {
    final a = await make('Chuyến đi Đà Lạt', DateTime(2026, 1, 1));
    final b = await make('Sinh nhật', DateTime(2026, 2, 1));
    final c = await make('Họp lớp', DateTime(2026, 3, 1));
    await store.save((await store.load(a)).copyWith(tags: ['Du lịch']));
    await store.save(
      (await store.load(b)).copyWith(tags: ['Gia đình', 'du lich']),
    );
    expect(await store.ids(query: 'da lat'), [a]);
    expect(await store.ids(query: 'du lich'), [b, a]);
    expect(await store.ids(tag: 'Gia đình'), [b]);
    expect(await store.ids(query: 'hop', tag: 'Du lịch'), isEmpty);
    expect(await store.ids(), [c, b, a]);
    // A fresh store gets names and tags from the index file.
    await File('${dir.path}/$a/project.json').writeAsString('{');
    final fresh = ProjectStore(dir);
    expect(await fresh.ids(query: 'lat'), [a]);
    expect(await fresh.allTags(), [
      (tag: 'Du lịch', count: 2),
      (tag: 'Gia đình', count: 1),
    ]);
  });
}
