/// Pure editing operations on a [Project]. Each returns a new project and
/// leaves the input untouched; an operation that cannot apply returns the
/// input unchanged (or null where the caller needs to know).
library;

import 'dart:math' as math;

import 'project.dart';

/// Two clips closer than this are treated as touching.
const adjacencyToleranceUs = 1000;

/// Whether a track of [track] kind may hold a clip of [clip] kind. Video
/// tracks also take photos so a slideshow can mix both with transitions.
bool trackAccepts(ClipKind track, ClipKind clip) =>
    track == clip || (track == ClipKind.video && clip == ClipKind.image);

/// Whether transitions are offered between clips on this kind of track.
bool supportsTransitions(ClipKind track) =>
    track == ClipKind.video || track == ClipKind.image;

/// Sorts clips, drops transitions whose clips no longer touch and keeps
/// fades and transitions within their clips' lengths.
Project normalize(Project p) =>
    p.copyWith(tracks: [for (final t in p.tracks) _normalizeTrack(t)]);

Track _normalizeTrack(Track t) {
  final sorted = [...t.clips]..sort((a, b) => a.startUs.compareTo(b.startUs));
  final out = <Clip>[];
  for (var i = 0; i < sorted.length; i++) {
    var c = sorted[i];
    final fadeIn = math.min(c.fadeInUs, c.durationUs);
    final fadeOut = math.min(c.fadeOutUs, c.durationUs - fadeIn);
    if (fadeIn != c.fadeInUs || fadeOut != c.fadeOutUs) {
      c = c.copyWith(fadeInUs: fadeIn, fadeOutUs: fadeOut);
    }
    final tr = c.transitionOut;
    if (tr != null) {
      final next = i + 1 < sorted.length ? sorted[i + 1] : null;
      if (!supportsTransitions(t.kind) ||
          next == null ||
          (next.startUs - c.endUs).abs() > adjacencyToleranceUs) {
        c = c.copyWith(clearTransition: true);
      } else {
        final maxUs = math.min(
          maxTransitionUs,
          math.min(c.durationUs, next.durationUs),
        );
        final int d = tr.durationUs.clamp(
          math.min(minTransitionUs, maxUs),
          maxUs,
        );
        if (d != tr.durationUs) {
          c = c.copyWith(transitionOut: tr.copyWith(durationUs: d));
        }
      }
    }
    out.add(c);
  }
  return t.copyWith(clips: out);
}

Project _replaceTrack(Project p, Track track) => p.copyWith(
  tracks: [for (final t in p.tracks) t.id == track.id ? track : t],
);

/// Applies [change] to the clip with [clipId].
Project updateClip(Project p, String clipId, Clip Function(Clip) change) {
  final hit = p.find(clipId);
  if (hit == null) return p;
  final track = hit.track.copyWith(
    clips: [for (final c in hit.track.clips) c.id == clipId ? change(c) : c],
  );
  return normalize(_replaceTrack(p, track));
}

/// The clip that starts where [clip] ends on the same track, if any.
Clip? adjacentNext(Track track, Clip clip) {
  for (final c in track.clips) {
    if (c.id != clip.id &&
        (c.startUs - clip.endUs).abs() <= adjacencyToleranceUs) {
      return c;
    }
  }
  return null;
}

/// The start nearest [desiredUs] where a clip of [durationUs] fits on
/// [track] without overlapping, ignoring the clip [excludeId].
int nearestFreeStart(
  Track track,
  int durationUs,
  int desiredUs, {
  String? excludeId,
}) {
  final others = [
    for (final c in track.clips)
      if (c.id != excludeId) c,
  ]..sort((a, b) => a.startUs.compareTo(b.startUs));
  final desired = math.max(0, desiredUs);
  int? best;
  var gapStart = 0;
  for (var i = 0; i <= others.length; i++) {
    final gapEnd = i < others.length ? others[i].startUs : null;
    if (gapEnd == null || gapEnd - gapStart >= durationUs) {
      final hi = gapEnd == null
          ? math.max(desired, gapStart)
          : gapEnd - durationUs;
      final candidate = desired.clamp(gapStart, hi);
      if (best == null ||
          (candidate - desired).abs() < (best - desired).abs()) {
        best = candidate;
      }
    }
    if (i < others.length) gapStart = math.max(gapStart, others[i].endUs);
  }
  return best!;
}

bool _fitsAt(Track track, int startUs, int durationUs, {String? excludeId}) =>
    track.clips.every(
      (c) =>
          c.id == excludeId ||
          c.endUs <= startUs ||
          c.startUs >= startUs + durationUs,
    );

/// Display order of channel kinds when a new channel is created.
const _kindOrder = [
  ClipKind.effect,
  ClipKind.text,
  ClipKind.image,
  ClipKind.video,
  ClipKind.audio,
];

/// Adds an empty channel of [kind] below the last channel of that kind.
Project addTrack(Project p, ClipKind kind, String trackId) {
  final track = Track(id: trackId, kind: kind);
  final tracks = [...p.tracks];
  var index = tracks.lastIndexWhere((t) => t.kind == kind);
  if (index >= 0) {
    tracks.insert(index + 1, track);
  } else {
    final rank = _kindOrder.indexOf(kind);
    index = tracks.indexWhere((t) => _kindOrder.indexOf(t.kind) > rank);
    tracks.insert(index < 0 ? tracks.length : index, track);
  }
  return p.copyWith(tracks: tracks);
}

/// Moves a channel to [toIndex] in the list, top first. Channels higher in
/// the list draw over the ones below.
Project moveTrack(Project p, String trackId, int toIndex) {
  final from = p.tracks.indexWhere((t) => t.id == trackId);
  if (from < 0) return p;
  final to = toIndex.clamp(0, p.tracks.length - 1);
  if (to == from) return p;
  final tracks = [...p.tracks];
  final track = tracks.removeAt(from);
  tracks.insert(to, track);
  return p.copyWith(tracks: tracks);
}

Project removeTrack(Project p, String trackId) => p.copyWith(
  tracks: [
    for (final t in p.tracks)
      if (t.id != trackId) t,
  ],
);

Project setTrackHidden(Project p, String trackId, bool hidden) {
  final t = p.track(trackId);
  return t == null ? p : _replaceTrack(p, t.copyWith(hidden: hidden));
}

Project setTrackMuted(Project p, String trackId, bool muted) {
  final t = p.track(trackId);
  return t == null ? p : _replaceTrack(p, t.copyWith(muted: muted));
}

/// Adds [clip] at its `startUs`, on [trackId] if given and free there,
/// else on the first channel of a fitting kind that is free there, else on
/// a new channel created with [newTrackId].
({Project project, String trackId}) addClip(
  Project p,
  Clip clip, {
  String? trackId,
  required String newTrackId,
}) {
  Track? target;
  final preferred = trackId == null ? null : p.track(trackId);
  if (preferred != null &&
      trackAccepts(preferred.kind, clip.kind) &&
      _fitsAt(preferred, clip.startUs, clip.durationUs)) {
    target = preferred;
  } else {
    for (final t in p.tracks) {
      if (t.kind == _homeKind(clip.kind) &&
          _fitsAt(t, clip.startUs, clip.durationUs)) {
        target = t;
        break;
      }
    }
  }
  var project = p;
  if (target == null) {
    project = addTrack(project, _homeKind(clip.kind), newTrackId);
    target = project.track(newTrackId)!;
  }
  project = _replaceTrack(
    project,
    target.copyWith(clips: [...target.clips, clip]),
  );
  return (project: normalize(project), trackId: target.id);
}

/// The channel kind a clip goes to by default.
ClipKind _homeKind(ClipKind clip) => clip;

/// Appends clips one after another at the end of the first video channel,
/// creating it if needed. Used when a project starts from picked media.
Project appendToMainTrack(Project p, List<Clip> clips, String newTrackId) {
  var project = p;
  var main = project.tracks.where((t) => t.kind == ClipKind.video).firstOrNull;
  if (main == null) {
    project = addTrack(project, ClipKind.video, newTrackId);
    main = project.track(newTrackId)!;
  }
  var at = main.endUs;
  final added = <Clip>[];
  for (final c in clips) {
    added.add(c.copyWith(startUs: at));
    at += c.durationUs;
  }
  return normalize(
    _replaceTrack(project, main.copyWith(clips: [...main.clips, ...added])),
  );
}

Project deleteClip(Project p, String clipId) {
  final hit = p.find(clipId);
  if (hit == null) return p;
  return normalize(
    _replaceTrack(
      p,
      hit.track.copyWith(
        clips: [
          for (final c in hit.track.clips)
            if (c.id != clipId) c,
        ],
      ),
    ),
  );
}

/// Splits the clip at timeline time [atUs]. Null if [atUs] is not at least
/// [minClipUs] inside the clip.
Project? splitClip(Project p, String clipId, int atUs, String newId) {
  final hit = p.find(clipId);
  if (hit == null) return null;
  final c = hit.clip;
  if (atUs - c.startUs < minClipUs || c.endUs - atUs < minClipUs) return null;
  final left = c.copyWith(
    durationUs: atUs - c.startUs,
    fadeOutUs: 0,
    clearTransition: true,
  );
  final right = c.copyWith(
    id: newId,
    startUs: atUs,
    durationUs: c.endUs - atUs,
    sourceInUs: c.sourceAt(atUs),
    fadeInUs: 0,
  );
  final clips = [
    for (final x in hit.track.clips)
      if (x.id == clipId) ...[left, right] else x,
  ];
  return normalize(_replaceTrack(p, hit.track.copyWith(clips: clips)));
}

/// Splits every clip under [atUs], on every channel.
Project splitAllAt(Project p, int atUs, String Function() newId) {
  var project = p;
  for (final c in p.allClips.where((c) => c.containsUs(atUs)).toList()) {
    project = splitClip(project, c.id, atUs, newId()) ?? project;
  }
  return project;
}

/// Moves the clip's start edge to [newStartUs] as far as allowed, keeping
/// its end in place. Limits: previous clip, time 0, start of the source,
/// and [minClipUs].
Project trimStart(Project p, String clipId, int newStartUs) {
  final hit = p.find(clipId);
  if (hit == null) return p;
  final c = hit.clip;
  var lo = 0;
  for (final o in hit.track.clips) {
    if (o.id != c.id && o.endUs <= c.startUs) lo = math.max(lo, o.endUs);
  }
  if (c.kind.hasSourceLength) {
    lo = math.max(lo, c.startUs - (c.sourceInUs / c.speed).floor());
  }
  final start = newStartUs.clamp(lo, c.endUs - minClipUs);
  final delta = start - c.startUs;
  return updateClip(
    p,
    clipId,
    (c) => c.copyWith(
      startUs: start,
      durationUs: c.durationUs - delta,
      sourceInUs: c.kind.hasSourceLength
          ? math.max(0, c.sourceInUs + (delta * c.speed).round())
          : c.sourceInUs,
    ),
  );
}

/// Moves the clip's end edge to [newEndUs] as far as allowed. Limits: next
/// clip, end of the source, and [minClipUs].
Project trimEnd(Project p, String clipId, int newEndUs) {
  final hit = p.find(clipId);
  if (hit == null) return p;
  final c = hit.clip;
  var hi = 1 << 50;
  for (final o in hit.track.clips) {
    if (o.id != c.id && o.startUs >= c.endUs) hi = math.min(hi, o.startUs);
  }
  final maxDur = c.maxDurationUs;
  if (maxDur != null) hi = math.min(hi, c.startUs + maxDur);
  final end = newEndUs.clamp(c.startUs + minClipUs, hi);
  return updateClip(p, clipId, (c) => c.copyWith(durationUs: end - c.startUs));
}

/// Moves a clip to [toTrackId] near [desiredStartUs], at the nearest place
/// where it does not overlap another clip. Unchanged if the channel does
/// not take this kind of clip.
Project moveClip(
  Project p,
  String clipId,
  String toTrackId,
  int desiredStartUs,
) {
  final hit = p.find(clipId);
  final target = p.track(toTrackId);
  if (hit == null ||
      target == null ||
      !trackAccepts(target.kind, hit.clip.kind)) {
    return p;
  }
  final clip = hit.clip;
  final start = nearestFreeStart(
    target,
    clip.durationUs,
    desiredStartUs,
    excludeId: clip.id,
  );
  final moved = clip.copyWith(startUs: start);
  final tracks = [
    for (final t in p.tracks)
      if (t.id == hit.track.id && t.id == target.id)
        t.copyWith(clips: [for (final c in t.clips) c.id == clipId ? moved : c])
      else if (t.id == hit.track.id)
        t.copyWith(
          clips: [
            for (final c in t.clips)
              if (c.id != clipId) c,
          ],
        )
      else if (t.id == target.id)
        t.copyWith(clips: [...t.clips, moved])
      else
        t,
  ];
  return normalize(p.copyWith(tracks: tracks));
}

/// Places a copy right after the clip, or at the nearest free place.
({Project project, String clipId})? duplicateClip(
  Project p,
  String clipId,
  String newId,
) {
  final hit = p.find(clipId);
  if (hit == null) return null;
  final c = hit.clip;
  final start = nearestFreeStart(hit.track, c.durationUs, c.endUs);
  final copy = c.copyWith(id: newId, startUs: start, clearTransition: true);
  final project = normalize(
    _replaceTrack(p, hit.track.copyWith(clips: [...hit.track.clips, copy])),
  );
  return (project: project, clipId: newId);
}

/// Sets or clears the transition from [leftClipId] into the clip that
/// starts where it ends. Unchanged if there is no such clip.
Project setTransition(Project p, String leftClipId, TransitionSpec? spec) {
  final hit = p.find(leftClipId);
  if (hit == null || !supportsTransitions(hit.track.kind)) return p;
  if (adjacentNext(hit.track, hit.clip) == null) return p;
  return updateClip(
    p,
    leftClipId,
    (c) => spec == null
        ? c.copyWith(clearTransition: true)
        : c.copyWith(transitionOut: spec),
  );
}

/// Applies [spec] to every junction on every channel that supports
/// transitions.
Project setAllTransitions(Project p, TransitionSpec spec) {
  var project = p;
  for (final t in p.tracks.where((t) => supportsTransitions(t.kind))) {
    for (final c in t.clips) {
      if (adjacentNext(t, c) != null) {
        project = setTransition(project, c.id, spec);
      }
    }
  }
  return project;
}

/// Changes playback speed, keeping the clip's start and source in point.
/// The new length is limited by the next clip on the channel.
Project setSpeed(Project p, String clipId, double speed) {
  final hit = p.find(clipId);
  if (hit == null) return p;
  final c = hit.clip;
  var duration = (c.sourceSpanUs / speed).round();
  for (final o in hit.track.clips) {
    if (o.id != c.id && o.startUs >= c.endUs) {
      duration = math.min(duration, o.startUs - c.startUs);
    }
  }
  return updateClip(
    p,
    clipId,
    (c) => c.copyWith(speed: speed, durationUs: math.max(minClipUs, duration)),
  );
}

/// Puts the sound of a video clip on an audio channel as its own clip from
/// the extracted file [audioMedia], and mutes the video clip.
({Project project, String clipId})? extractAudio(
  Project p,
  String videoClipId, {
  required String audioMedia,
  required String newClipId,
  required String newTrackId,
}) {
  final hit = p.find(videoClipId);
  if (hit == null || hit.clip.kind != ClipKind.video || !hit.clip.hasAudio) {
    return null;
  }
  final v = hit.clip;
  final audio = Clip(
    id: newClipId,
    kind: ClipKind.audio,
    startUs: v.startUs,
    durationUs: v.durationUs,
    media: audioMedia,
    sourceDurationUs: v.sourceDurationUs,
    sourceInUs: v.sourceInUs,
    speed: v.speed,
    volume: v.volume,
    fadeInUs: v.fadeInUs,
    fadeOutUs: v.fadeOutUs,
  );
  var project = updateClip(p, videoClipId, (c) => c.copyWith(muted: true));
  final added = addClip(project, audio, newTrackId: newTrackId);
  project = added.project;
  return (project: project, clipId: newClipId);
}

/// Which stems of a separated clip to keep.
enum StemChoice { vocals, music, both }

/// Puts the separated stems of a clip with sound ([vocalsMedia] and
/// [musicMedia], each the same length as the clip's source) on audio
/// channels in step with it, and mutes the clip. Returns the first new
/// clip's id.
({Project project, String clipId})? separateStems(
  Project p,
  String clipId, {
  required StemChoice keep,
  required String vocalsMedia,
  required String musicMedia,
  required String Function() newId,
}) {
  final hit = p.find(clipId);
  if (hit == null || !hit.clip.kind.hasSound) return null;
  if (hit.clip.kind == ClipKind.video && !hit.clip.hasAudio) return null;
  final src = hit.clip;
  Clip stem(String media) => Clip(
    id: newId(),
    kind: ClipKind.audio,
    startUs: src.startUs,
    durationUs: src.durationUs,
    media: media,
    sourceDurationUs: src.sourceDurationUs,
    sourceInUs: src.sourceInUs,
    speed: src.speed,
    volume: src.volume,
    fadeInUs: src.fadeInUs,
    fadeOutUs: src.fadeOutUs,
  );
  final stems = [
    if (keep != StemChoice.music) stem(vocalsMedia),
    if (keep != StemChoice.vocals) stem(musicMedia),
  ];
  var project = updateClip(p, clipId, (c) => c.copyWith(muted: true));
  for (final c in stems) {
    // Overlapping in time, the stems land on separate audio channels.
    project = addClip(project, c, newTrackId: newId()).project;
  }
  return (project: project, clipId: stems.first.id);
}

/// A snapped value and, when it snapped, where to draw the guide line.
class SnapResult {
  const SnapResult(this.valueUs, [this.guideUs]);

  final int valueUs;
  final int? guideUs;

  bool get snapped => guideUs != null;
}

/// Times a moving edge can snap to: 0, the playhead and every clip edge on
/// every channel except the clip being edited.
List<int> snapTargets(Project p, {String? excludeClipId, int? playheadUs}) => {
  0,
  ?playheadUs,
  for (final c in p.allClips)
    if (c.id != excludeClipId) ...[c.startUs, c.endUs],
}.toList();

/// Snaps a single edge at [t] to the nearest target within [thresholdUs].
SnapResult snapEdge(int t, List<int> targets, int thresholdUs) {
  int? best;
  for (final target in targets) {
    final d = (target - t).abs();
    if (d <= thresholdUs && (best == null || d < (best - t).abs())) {
      best = target;
    }
  }
  return best == null ? SnapResult(t) : SnapResult(best, best);
}

/// Snaps a moving clip by whichever of its two edges is nearer a target.
SnapResult snapMove(
  int startUs,
  int durationUs,
  List<int> targets,
  int thresholdUs,
) {
  final byStart = snapEdge(startUs, targets, thresholdUs);
  final byEnd = snapEdge(startUs + durationUs, targets, thresholdUs);
  if (!byStart.snapped && !byEnd.snapped) return SnapResult(startUs);
  final startDist = byStart.snapped
      ? (byStart.valueUs - startUs).abs()
      : 1 << 50;
  final endDist = byEnd.snapped
      ? (byEnd.valueUs - (startUs + durationUs)).abs()
      : 1 << 50;
  return startDist <= endDist
      ? SnapResult(byStart.valueUs, byStart.guideUs)
      : SnapResult(byEnd.valueUs - durationUs, byEnd.guideUs);
}

/// Undo/redo over project snapshots.
class UndoStack {
  UndoStack({this.limit = 100});

  final int limit;
  final _undo = <Project>[];
  final _redo = <Project>[];

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Records [before], the state an edit is about to replace.
  void record(Project before) {
    _undo.add(before);
    if (_undo.length > limit) _undo.removeAt(0);
    _redo.clear();
  }

  Project? undo(Project current) {
    if (_undo.isEmpty) return null;
    _redo.add(current);
    return _undo.removeLast();
  }

  Project? redo(Project current) {
    if (_redo.isEmpty) return null;
    _undo.add(current);
    return _redo.removeLast();
  }
}
