import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import '../domain/project.dart';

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
/// ```
class ProjectStore {
  ProjectStore(this.root);

  final Directory root;

  Directory dir(String id) => Directory('${root.path}/$id');
  Directory mediaDir(String id) => Directory('${dir(id).path}/media');
  Directory cacheDir(String id) => Directory('${dir(id).path}/cache');
  File thumbnailFile(String id) => File('${dir(id).path}/thumb.jpg');
  File _jsonFile(String id) => File('${dir(id).path}/project.json');

  /// Absolute path of a media file name stored in a clip.
  String mediaPath(String projectId, String media) =>
      '${mediaDir(projectId).path}/$media';

  Future<List<ProjectSummary>> list() async {
    if (!await root.exists()) return [];
    final out = <ProjectSummary>[];
    await for (final entry in root.list()) {
      if (entry is! Directory) continue;
      final id = entry.uri.pathSegments.where((s) => s.isNotEmpty).last;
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
        // A folder without a readable project.json is skipped.
      }
    }
    out.sort((a, b) => b.project.updatedAt.compareTo(a.project.updatedAt));
    return out;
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
