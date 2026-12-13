import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/services.dart';
import '../../data/project_store.dart';
import '../../domain/cover.dart';
import '../../domain/presets.dart';
import '../../domain/project.dart';
import '../../domain/timeline_ops.dart';
import '../../domain/visual_effect.dart';
import '../../media/importer.dart';

/// Editing state of one open project: the project itself, the selection,
/// the playhead, the timeline zoom and undo/redo. Saves itself shortly
/// after every change.
class EditorController extends ChangeNotifier {
  EditorController(this.services, Project project) : _project = project {
    if (project.cover != null) unawaited(refreshCover());
  }

  final AppServices services;
  final _history = UndoStack();
  Project _project;

  /// The project before the gesture in progress, if any.
  Project? _gestureBase;
  Timer? _saveTimer;
  var _disposed = false;

  Project get project => _project;
  String? selectedClipId;

  /// The photo or video clip being transformed on the preview, if any.
  String? transformClipId;

  /// The clip whose chroma key color is being picked on the preview.
  String? pickingKeyFor;

  /// Where a drag snapped, for drawing the guide line.
  int? snapGuideUs;

  /// Timeline zoom.
  double pixelsPerSecond = 80;

  bool get canUndo => _history.canUndo;
  bool get canRedo => _history.canRedo;

  ({Track track, Clip clip})? get selection =>
      selectedClipId == null ? null : _project.find(selectedClipId!);

  String mediaPath(String media) =>
      services.store.mediaPath(_project.id, media);

  /// Replaces the project as one undoable step.
  void commit(Project next) {
    if (identical(next, _project)) return;
    _history.record(_gestureBase ?? _project);
    _gestureBase = null;
    _set(next);
  }

  void _set(Project next) {
    _project = next.copyWith(updatedAt: DateTime.now());
    if (selectedClipId != null && _project.find(selectedClipId!) == null) {
      selectedClipId = null;
    }
    if (transformClipId != selectedClipId) transformClipId = null;
    notifyListeners();
    _scheduleSave();
  }

  /// Starts a drag that changes the project many times but undoes as one.
  void beginGesture() => _gestureBase ??= _project;

  /// The project as it was when the gesture began.
  Project get gestureBase => _gestureBase ?? _project;

  /// Shows an intermediate state of the current gesture.
  void updateGesture(Project next) {
    _project = next;
    notifyListeners();
  }

  void endGesture() {
    final base = _gestureBase;
    snapGuideUs = null;
    if (base == null) return;
    _gestureBase = null;
    if (identical(base, _project)) {
      notifyListeners();
      return;
    }
    // The live project already holds the result; record where the gesture
    // began so it undoes as one step, then save. commit() would skip it as
    // unchanged.
    _history.record(base);
    _set(_project);
  }

  void undo() {
    final p = _history.undo(_project);
    if (p != null) _set(p);
  }

  void redo() {
    final p = _history.redo(_project);
    if (p != null) _set(p);
  }

  void select(String? clipId) {
    if (selectedClipId == clipId) return;
    selectedClipId = clipId;
    transformClipId = null;
    notifyListeners();
  }

  /// Shows handles on the preview for the selected photo or video clip.
  void startTransform(String clipId) {
    selectedClipId = clipId;
    transformClipId = clipId;
    notifyListeners();
  }

  void startPickingKey(String clipId) {
    pickingKeyFor = clipId;
    transformClipId = null;
    notifyListeners();
  }

  void endPickingKey() {
    if (pickingKeyFor == null) return;
    pickingKeyFor = null;
    notifyListeners();
  }

  void endTransform() {
    if (transformClipId == null) return;
    transformClipId = null;
    notifyListeners();
  }

  void setZoom(double pps) {
    // The timeline keeps it within limits that depend on its width.
    pixelsPerSecond = pps.clamp(0.01, 10000);
    notifyListeners();
  }

  void setSnapGuide(int? us) {
    if (snapGuideUs == us) return;
    snapGuideUs = us;
    notifyListeners();
  }

  // Edits --------------------------------------------------------------

  void update(String clipId, Clip Function(Clip) change) =>
      commit(updateClip(_project, clipId, change));

  /// Splits the selected clip, or every clip under [atUs] when none is
  /// selected. Returns false if nothing could be split.
  bool split(int atUs) {
    final sel = selection;
    final next = sel != null
        ? splitClip(_project, sel.clip.id, atUs, newId())
        : splitAllAt(_project, atUs, newId);
    if (next == null || identical(next, _project)) return false;
    commit(next);
    return true;
  }

  void deleteSelected() {
    final id = selectedClipId;
    if (id == null) return;
    commit(deleteClip(_project, id));
    selectedClipId = null;
  }

  void duplicateSelected() {
    final id = selectedClipId;
    if (id == null) return;
    final r = duplicateClip(_project, id, newId());
    if (r == null) return;
    commit(r.project);
    select(r.clipId);
  }

  void setClipSpeed(String clipId, double speed) =>
      commit(setSpeed(_project, clipId, speed));

  void setTransitionAfter(String leftClipId, TransitionSpec? spec) =>
      commit(setTransition(_project, leftClipId, spec));

  void setTransitionEverywhere(TransitionSpec spec) =>
      commit(setAllTransitions(_project, spec));

  void toggleTrackHidden(String trackId) {
    final t = _project.track(trackId);
    if (t != null) commit(setTrackHidden(_project, trackId, !t.hidden));
  }

  void toggleTrackMuted(String trackId) {
    final t = _project.track(trackId);
    if (t != null) commit(setTrackMuted(_project, trackId, !t.muted));
  }

  void addChannel(ClipKind kind) => commit(addTrack(_project, kind, newId()));

  void moveChannel(String trackId, int toIndex) =>
      commit(moveTrack(_project, trackId, toIndex));

  void deleteChannel(String trackId) => commit(removeTrack(_project, trackId));

  void updateSettings(Project Function(Project) change) =>
      commit(change(_project));

  /// Adds a text clip at [atUs] and selects it.
  void addText(String text, int atUs) {
    final clip = Clip(
      id: newId(),
      kind: ClipKind.text,
      startUs: atUs,
      durationUs: defaultTextUs,
      text: text,
    );
    commit(addClip(_project, clip, newTrackId: newId()).project);
    select(clip.id);
  }

  /// Adds an effect clip at [atUs] and selects it.
  void addEffect(VisualEffect effect, int atUs) {
    final clip = Clip(
      id: newId(),
      kind: ClipKind.effect,
      startUs: atUs,
      durationUs: defaultEffectUs,
      visualEffect: effect,
    );
    commit(addClip(_project, clip, newTrackId: newId()).project);
    select(clip.id);
  }

  /// Imports picked files and places them at [atUs]. Visual media goes to
  /// a video channel when [kind] is video or photo, music to audio.
  Future<int> importAt(List<String> paths, int atUs) async {
    var p = _project;
    // A blank project takes the shape of the first photo or video added.
    var adoptAspect =
        p.allClips.isEmpty && p.aspect == AspectPreset.portrait9x16;
    var at = atUs;
    var failed = 0;
    String? lastId;
    for (final path in paths) {
      try {
        final clip = await importAsClip(
          services.media,
          p.id,
          path,
          startUs: at,
        );
        if (adoptAspect && clip.mediaWidth != null) {
          p = p.copyWith(
            aspect: AspectPreset.closestTo(clip.mediaWidth!, clip.mediaHeight!),
          );
          adoptAspect = false;
        }
        final added = addClip(p, clip, newTrackId: newId());
        p = added.project;
        lastId = clip.id;
        if (clip.kind != ClipKind.audio) at = clip.endUs;
      } on Object {
        failed++;
      }
    }
    if (_disposed) return failed;
    commit(p);
    if (lastId != null) select(lastId);
    return failed;
  }

  /// Moves a video clip's sound to an audio channel.
  Future<bool> extractAudioOf(String clipId) async {
    final hit = _project.find(clipId);
    if (hit == null || !hit.clip.hasAudio || hit.clip.media == null) {
      return false;
    }
    final file = await services.media.extractAudio(
      _project.id,
      hit.clip.media!,
    );
    if (_disposed) return false;
    final r = extractAudio(
      _project,
      clipId,
      audioMedia: file,
      newClipId: newId(),
      newTrackId: newId(),
    );
    if (r == null) return false;
    commit(r.project);
    select(r.clipId);
    return true;
  }

  /// Imports a video only for its sound and adds that at [atUs].
  Future<bool> extractAudioFromFile(String path, int atUs) async {
    final imported = await services.media.import(_project.id, path);
    if (!imported.info.hasAudio) return false;
    final audio = await services.media.extractAudio(
      _project.id,
      imported.fileName,
    );
    await File(mediaPath(imported.fileName)).delete();
    final duration = imported.info.durationUs ?? 0;
    if (_disposed || duration <= 0) return false;
    final clip = Clip(
      id: newId(),
      kind: ClipKind.audio,
      startUs: atUs,
      durationUs: duration,
      media: audio,
      sourceDurationUs: duration,
    );
    commit(addClip(_project, clip, newTrackId: newId()).project);
    select(clip.id);
    return true;
  }

  /// Splits the sound of a clip into vocal and music stems and adds the
  /// ones in [keep] on audio channels. Throws [NotStereoException] for
  /// mono sound.
  Future<void> separate(
    String clipId,
    StemChoice keep, {
    void Function(double progress)? onProgress,
  }) async {
    final media = _project.find(clipId)?.clip.media;
    if (media == null) return;
    final stems = await services.media.separateStems(
      _project.id,
      media,
      onProgress: onProgress,
    );
    // Drop the stem nobody asked for.
    final unused = switch (keep) {
      StemChoice.vocals => stems.music,
      StemChoice.music => stems.vocals,
      StemChoice.both => null,
    };
    if (unused != null) await File(mediaPath(unused)).delete();
    if (_disposed) return;
    final r = separateStems(
      _project,
      clipId,
      keep: keep,
      vocalsMedia: stems.vocals,
      musicMedia: stems.music,
      newId: newId,
    );
    if (r == null) return;
    commit(r.project);
    select(r.clipId);
  }

  // Media caches --------------------------------------------------------

  final _thumbs = <String, Future<File?>>{};
  final _waves = <String, Future<Float32List?>>{};

  Future<File?> thumbnailOf(Clip c) {
    final media = c.media;
    if (media == null) return Future.value(null);
    if (c.kind == ClipKind.image) return Future.value(File(mediaPath(media)));
    return _thumbs.putIfAbsent(
      '$media@${c.sourceInUs ~/ usPerSecond}',
      () => services.media
          .thumbnail(_project.id, media, atUs: c.sourceInUs)
          .then<File?>((f) => f)
          .catchError((Object _) => null),
    );
  }

  Future<Float32List?> waveformOf(Clip c) {
    final media = c.media;
    if (media == null) return Future.value(null);
    return _waves.putIfAbsent(
      media,
      () => services.media
          .waveform(_project.id, media)
          .then<Float32List?>((w) => w)
          .catchError((Object _) => null),
    );
  }

  // Cover ----------------------------------------------------------------

  /// The cover, small, as PNG bytes: null while there is none or it is
  /// being drawn for the first time.
  final coverPreview = ValueNotifier<Uint8List?>(null);
  String? _coverKey;
  var _coverBusy = false;
  var _coverAgain = false;

  /// Sets or, with null, removes the cover as one undoable step, and
  /// redraws its preview and the project's picture on the home screen.
  Future<void> setCover(ProjectCover? cover) {
    commit(
      cover == null
          ? _project.copyWith(clearCover: true)
          : _project.copyWith(cover: cover),
    );
    return save();
  }

  /// Redraws [coverPreview] and the home screen picture when the cover,
  /// or for a frame cover the project, changed since the last time.
  Future<void> refreshCover() async {
    final cover = _project.cover;
    if (cover == null) {
      _coverKey = null;
      coverPreview.value = null;
      return;
    }
    final key = jsonEncode([
      cover.toJson(),
      _project.aspect.name,
      _project.fitMode.name,
      if (cover.source == CoverSource.frame)
        [for (final t in _project.tracks) t.toJson()],
    ]);
    if (key == _coverKey) return;
    if (_coverBusy) {
      _coverAgain = true;
      return;
    }
    _coverBusy = true;
    _coverKey = key;
    try {
      final size = _project.aspect.frameSize(360);
      final png = await services.covers.renderPng(
        _project,
        size.width,
        size.height,
      );
      if (_disposed) return;
      coverPreview.value = png;
      await services.store.thumbnailFile(_project.id).writeAsBytes(png);
    } on Object catch (e) {
      debugPrint('Cover preview failed: $e');
    } finally {
      _coverBusy = false;
      if (_coverAgain && !_disposed) {
        _coverAgain = false;
        await refreshCover();
      }
    }
  }

  // Saving ---------------------------------------------------------------

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 600), save);
  }

  Future<void> save() async {
    _saveTimer?.cancel();
    await services.store.save(_project);
    await _writeThumbnail();
  }

  String? _thumbKey;

  /// The project thumbnail is the cover, or else the first frame of the
  /// first visual clip.
  Future<void> _writeThumbnail() async {
    if (_project.cover != null) {
      _thumbKey = null;
      return refreshCover();
    }
    if (coverPreview.value != null) {
      // The cover was just removed.
      _coverKey = null;
      coverPreview.value = null;
    }
    final first = _project.tracks
        .where((t) => t.kind == ClipKind.video || t.kind == ClipKind.image)
        .expand((t) => t.clips)
        .where((c) => c.media != null)
        .fold<Clip?>(
          null,
          (a, c) => a == null || c.startUs < a.startUs ? c : a,
        );
    if (first == null) {
      // Nothing left to show: drop the old cover so Home shows the
      // placeholder instead of a clip that is no longer in the project.
      _thumbKey = null;
      final thumb = services.store.thumbnailFile(_project.id);
      try {
        if (await thumb.exists()) await thumb.delete();
      } on Object {
        // A stale cover is only cosmetic.
      }
      return;
    }
    final key = '${first.media}@${first.sourceInUs}';
    if (key == _thumbKey) return;
    _thumbKey = key;
    try {
      final f = await thumbnailOf(first);
      if (f != null) {
        await f.copy(services.store.thumbnailFile(_project.id).path);
      }
    } on Object {
      // A missing thumbnail only shows a placeholder on the home screen.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _saveTimer?.cancel();
    coverPreview.dispose();
    super.dispose();
  }
}

/// Clip colors and labels shared by the timeline and toolbar.
extension ClipKindStyle on ClipKind {
  IconData get icon => switch (this) {
    ClipKind.video => Icons.videocam_outlined,
    ClipKind.image => Icons.image_outlined,
    ClipKind.audio => Icons.music_note_outlined,
    ClipKind.text => Icons.title,
    ClipKind.effect => Icons.movie_filter_outlined,
  };
}

/// Aspect presets as shown in settings.
extension AspectPresetStyle on AspectPreset {
  Size get iconSize {
    const max = 40.0;
    return ratio >= 1 ? Size(max, max / ratio) : Size(max * ratio, max);
  }
}
