import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import '../domain/project.dart';
import '../domain/tags.dart';

/// Makes short random ids for projects, tracks and clips.
String newId() {
  final r = math.Random();
  final t = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final n = List.generate(4, (_) => r.nextInt(36).toRadixString(36)).join();
  return '$t$n';
}

/// A project as listed on the home screen.
class ProjectSummary {
  const ProjectSummary({required this.project, required this.thumbnail});

  final Project project;

  /// Thumbnail file, or null if none has been made yet.
  final File? thumbnail;
}

/// Keeps each project in its own folder:
///
/// ```
/// <root>/<id>/project.json
/// <root>/<id>/thumb.jpg
/// <root>/<id>/media/...      imported files, extracted audio, text images
/// <root>/<id>/cache/...      thumbnails and waveforms of media
/// <root>/index.json          each project's last edit, name and tags
/// ```
///
/// The home list reads [ids], which come from the index alone (also when
/// searching), and then loads only the projects it shows, a page at a time
/// with [summaries].
class ProjectStore {
  ProjectStore(this.root);

  final Directory root;

  /// What the home list needs of each project, by id. Kept in memory once
  /// read.
  Map<String, _Entry>? _index;
  File get _indexFile => File('${root.path}/index.json');

  Directory dir(String id) => Directory('${root.path}/$id');
  Directory mediaDir(String id) => Directory('${dir(id).path}/media');
  Directory cacheDir(String id) => Directory('${dir(id).path}/cache');
  File thumbnailFile(String id) => File('${dir(id).path}/thumb.jpg');
  File _jsonFile(String id) => File('${dir(id).path}/project.json');

  /// Absolute path of a media file name stored in a clip.
  String mediaPath(String projectId, String media) =>
      '${mediaDir(projectId).path}/$media';

  /// The ids of the projects that match [query] (words in the name or
  /// tags, see [matchesQuery]) and carry [tag], last edited first. Reads
  /// only the index, plus the project files it does not know yet (made by
  /// an older version or copied in), and forgets projects whose folder is
  /// gone.
  Future<List<String>> ids({String query = '', String? tag}) async {
    final index = await _syncIndex();
    final out = [
      for (final e in index.entries)
        if ((tag == null || e.value.tags.any((t) => sameTag(t, tag))) &&
            matchesQuery(e.value.name, e.value.tags, query))
          e.key,
    ];
    return out
      ..sort((a, b) => index[b]!.updatedAt.compareTo(index[a]!.updatedAt));
  }

  /// Every tag in use with how many projects carry it, most used first.
  Future<List<({String tag, int count})>> allTags() async {
    final index = await _syncIndex();
    final counts = <String, ({String tag, int count})>{};
    for (final e in index.values) {
      for (final t in e.tags) {
        final key = foldText(t);
        final had = counts[key];
        counts[key] = (tag: had?.tag ?? t, count: (had?.count ?? 0) + 1);
      }
    }
    return counts.values.toList()..sort(
      (a, b) => a.count != b.count
          ? b.count.compareTo(a.count)
          : foldText(a.tag).compareTo(foldText(b.tag)),
    );
  }

  Future<Map<String, _Entry>> _syncIndex() async {
    final index = await _readIndex();
    if (!await root.exists()) return index;
    final found = <String>{};
    var changed = false;
    await for (final entry in root.list()) {
      if (entry is! Directory) continue;
      final id = entry.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (index.containsKey(id)) {
        found.add(id);
        continue;
      }
      try {
        index[id] = _Entry.of(await load(id));
        found.add(id);
        changed = true;
      } on Object {
        // A folder without a readable project.json is skipped.
      }
    }
    final before = index.length;
    index.removeWhere((id, _) => !found.contains(id));
    if (changed || index.length != before) await _writeIndex();
    return index;
  }

  /// The projects with these [ids], in that order. One that cannot be read
  /// is left out.
  Future<List<ProjectSummary>> summaries(Iterable<String> ids) async {
    final out = <ProjectSummary>[];
    for (final id in ids) {
      try {
        final project = await load(id);
        final thumb = thumbnailFile(id);
        out.add(
          ProjectSummary(
            project: project,
            // A cover left over from clips that were since deleted is
            // not shown.
            thumbnail: _hasVisual(project) && await thumb.exists()
                ? thumb
                : null,
          ),
        );
      } on Object {
        // Deleted or broken since the ids were read.
      }
    }
    return out;
  }

  Future<Map<String, _Entry>> _readIndex() async {
    if (_index != null) return _index!;
    final index = <String, _Entry>{};
    try {
      final json =
          jsonDecode(await _indexFile.readAsString()) as Map<String, Object?>;
      for (final e in json.entries) {
        final entry = _Entry.fromJson(e.value);
        // Entries of an older layout are read again from their project.
        if (entry != null) index[e.key] = entry;
      }
    } on Object {
      // Missing or broken: rebuilt from the project files by [ids].
    }
    return _index = index;
  }

  /// Index writes run one after another, so two never share the temp file.
  Future<void> _writing = Future.value();

  Future<void> _writeIndex() =>
      _writing = _writing.then((_) => _doWriteIndex(), onError: (_) {});

  Future<void> _doWriteIndex() async {
    final index = _index;
    if (index == null) return;
    await root.create(recursive: true);
    final tmp = File('${_indexFile.path}.tmp');
    await tmp.writeAsString(
      jsonEncode({for (final e in index.entries) e.key: e.value.toJson()}),
      flush: true,
    );
    await tmp.rename(_indexFile.path);
  }

  /// Records a project in the index, writing it only on a change.
  Future<void> _touch(Project p) async {
    final index = await _readIndex();
    final entry = _Entry.of(p);
    if (index[p.id] == entry) return;
    index[p.id] = entry;
    await _writeIndex();
  }

  Future<Project> load(String id) async {
    final text = await _jsonFile(id).readAsString();
    return Project.fromJson(jsonDecode(text) as Map<String, Object?>);
  }

  /// Writes atomically: a crash mid-write never leaves a broken file.
  Future<void> save(Project project) async {
    await mediaDir(project.id).create(recursive: true);
    final file = _jsonFile(project.id);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(project.toJson()), flush: true);
    await tmp.rename(file.path);
    await _touch(project);
  }

  Future<Project> create(String name) async {
    final now = DateTime.now();
    final project = Project(
      id: newId(),
      name: name,
      createdAt: now,
      updatedAt: now,
    );
    await save(project);
    return project;
  }

  Future<void> rename(String id, String name) async {
    final p = await load(id);
    await save(p.copyWith(name: name, updatedAt: DateTime.now()));
  }

  Future<Project> duplicate(String id, String copyName) async {
    final source = await load(id);
    final now = DateTime.now();
    final copy = Project.fromJson({
      ...source.toJson(),
      'id': newId(),
      'name': copyName,
      'createdAt': now.toIso8601String(),
      'updatedAt': now.toIso8601String(),
    });
    await _copyDir(dir(id), dir(copy.id));
    await save(copy);
    return copy;
  }

  Future<void> delete(String id) async {
    final d = dir(id);
    if (await d.exists()) await d.delete(recursive: true);
    final index = await _readIndex();
    if (index.remove(id) != null) await _writeIndex();
  }

  static Future<void> _copyDir(Directory from, Directory to) async {
    await to.create(recursive: true);
    await for (final entry in from.list(recursive: false)) {
      final name = entry.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (entry is Directory) {
        await _copyDir(entry, Directory('${to.path}/$name'));
      } else if (entry is File) {
        await entry.copy('${to.path}/$name');
      }
    }
  }
}

bool _hasVisual(Project p) => p.tracks.any(
  (t) =>
      (t.kind == ClipKind.video || t.kind == ClipKind.image) &&
      t.clips.any((c) => c.media != null),
);

/// A project as the index keeps it.
class _Entry {
  const _Entry(this.updatedAt, this.name, this.tags);

  _Entry.of(Project p) : this(p.updatedAt, p.name, p.tags);

  final DateTime updatedAt;
  final String name;
  final List<String> tags;

  static _Entry? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final t = DateTime.tryParse(json['u'] as String? ?? '');
    final name = json['n'];
    if (t == null || name is! String) return null;
    return _Entry(t, name, [
      for (final tag in json['t'] as List<Object?>? ?? const [])
        if (tag is String) tag,
    ]);
  }

  Map<String, Object?> toJson() => {
    'u': updatedAt.toIso8601String(),
    'n': name,
    if (tags.isNotEmpty) 't': tags,
  };

  @override
  bool operator ==(Object other) =>
      other is _Entry &&
      other.updatedAt == updatedAt &&
      other.name == name &&
      other.tags.length == tags.length &&
      Iterable.generate(tags.length).every((i) => other.tags[i] == tags[i]);

  @override
  int get hashCode => Object.hash(updatedAt, name, Object.hashAll(tags));
}
