/// The project data model: a project holds channels (tracks), a track holds
/// clips. Every class is immutable; edits produce a new [Project], which is
/// what makes undo/redo a simple stack of snapshots.
///
/// Times are integer microseconds (`...Us`) to avoid floating point drift.
library;

import 'dart:math' as math;

import 'chroma_key.dart';
import 'clip_transform.dart';
import 'color_effect.dart';
import 'cover.dart';
import 'presets.dart';
import 'visual_effect.dart';

const usPerSecond = 1000000;
const minClipUs = 100000; // 0.1 s
const defaultImageUs = 3 * usPerSecond;
const defaultTextUs = 3 * usPerSecond;
const defaultEffectUs = 3 * usPerSecond;
const defaultTransitionUs = 500000;
const minTransitionUs = 200000;
const maxTransitionUs = 2 * usPerSecond;

enum ClipKind { video, image, audio, text, effect }

extension ClipKindX on ClipKind {
  bool get isVisual => this != ClipKind.audio;

  /// Whether clips of this kind draw a picture of their own; effect
  /// clips only change the picture below them.
  bool get drawsPicture => isVisual && this != ClipKind.effect;

  /// Whether clips of this kind can carry sound.
  bool get hasSound => this == ClipKind.video || this == ClipKind.audio;

  /// Whether clips of this kind are cut from a longer source, so trimming
  /// is limited by the source length.
  bool get hasSourceLength => this == ClipKind.video || this == ClipKind.audio;
}

class TransitionSpec {
  const TransitionSpec({
    required this.type,
    this.durationUs = defaultTransitionUs,
  });

  final TransitionType type;
  final int durationUs;

  TransitionSpec copyWith({TransitionType? type, int? durationUs}) =>
      TransitionSpec(
        type: type ?? this.type,
        durationUs: durationUs ?? this.durationUs,
      );

  Map<String, Object?> toJson() => {
    'type': type.name,
    'durationUs': durationUs,
  };

  static TransitionSpec fromJson(Map<String, Object?> json) => TransitionSpec(
    type: TransitionType.values.byName(json['type']! as String),
    durationUs: json['durationUs']! as int,
  );

  @override
  bool operator ==(Object other) =>
      other is TransitionSpec &&
      other.type == type &&
      other.durationUs == durationUs;

  @override
  int get hashCode => Object.hash(type, durationUs);
}

/// Look of a text clip. Position is the text's center as a fraction of the
/// frame; size is a fraction of the frame height, so it scales with export
/// resolution.
class TextStyleSpec {
  const TextStyleSpec({
    this.sizeFraction = 0.06,
    this.color = 0xFFFFFFFF,
    this.background = 0x00000000,
    this.bold = true,
    this.x = 0.5,
    this.y = 0.8,
  });

  final double sizeFraction;
  final int color;
  final int background;
  final bool bold;
  final double x;
  final double y;

  TextStyleSpec copyWith({
    double? sizeFraction,
    int? color,
    int? background,
    bool? bold,
    double? x,
    double? y,
  }) => TextStyleSpec(
    sizeFraction: sizeFraction ?? this.sizeFraction,
    color: color ?? this.color,
    background: background ?? this.background,
    bold: bold ?? this.bold,
    x: x ?? this.x,
    y: y ?? this.y,
  );

  Map<String, Object?> toJson() => {
    'sizeFraction': sizeFraction,
    'color': color,
    'background': background,
    'bold': bold,
    'x': x,
    'y': y,
  };

  static TextStyleSpec fromJson(Map<String, Object?> json) => TextStyleSpec(
    sizeFraction: (json['sizeFraction']! as num).toDouble(),
    color: json['color']! as int,
    background: json['background']! as int,
    bold: json['bold']! as bool,
    x: (json['x']! as num).toDouble(),
    y: (json['y']! as num).toDouble(),
  );

  @override
  bool operator ==(Object other) =>
      other is TextStyleSpec &&
      other.sizeFraction == sizeFraction &&
      other.color == color &&
      other.background == background &&
      other.bold == bold &&
      other.x == x &&
      other.y == y;

  @override
  int get hashCode => Object.hash(sizeFraction, color, background, bold, x, y);
}

class Clip {
  const Clip({
    required this.id,
    required this.kind,
    required this.startUs,
    required this.durationUs,
    this.media,
    this.sourceDurationUs,
    this.sourceInUs = 0,
    this.mediaWidth,
    this.mediaHeight,
    this.hasAudio = false,
    this.speed = 1,
    this.volume = 1,
    this.muted = false,
    this.fadeInUs = 0,
    this.fadeOutUs = 0,
    this.effect = ColorEffect.none,
    this.effectIntensity = 1,
    this.text,
    this.textStyle = const TextStyleSpec(),
    this.transitionOut,
    this.transform = ClipTransform.identity,
    this.chromaKey,
    this.visualEffect,
  });

  final String id;
  final ClipKind kind;

  /// Position on the timeline.
  final int startUs;

  /// Length on the timeline (source length divided by [speed]).
  final int durationUs;

  /// File name of the media inside the project's media folder.
  final String? media;

  /// Full length of the source media, for video and audio.
  final int? sourceDurationUs;

  /// Where in the source this clip starts.
  final int sourceInUs;

  final int? mediaWidth;
  final int? mediaHeight;

  /// Whether a video file has an audio stream.
  final bool hasAudio;

  final double speed;

  /// 0–2, where 1 is the original level.
  final double volume;
  final bool muted;
  final int fadeInUs;
  final int fadeOutUs;
  final ColorEffect effect;
  final double effectIntensity;
  final String? text;
  final TextStyleSpec textStyle;

  /// Transition into the next clip on the same track, which must start
  /// exactly where this one ends.
  final TransitionSpec? transitionOut;

  /// Position, size and turn in the frame, for photo and video clips.
  final ClipTransform transform;

  /// Green or blue screen removal for photo and video clips; null is off.
  final ChromaKey? chromaKey;

  /// What an effect clip does; its strength is [effectIntensity].
  final VisualEffect? visualEffect;

  int get endUs => startUs + durationUs;

  /// Source time consumed by this clip.
  int get sourceSpanUs => (durationUs * speed).round();

  /// Whether this clip produces sound in the mix.
  bool get audible =>
      !muted &&
      volume > 0 &&
      (kind == ClipKind.audio || (kind == ClipKind.video && hasAudio));

  bool containsUs(int t) => t >= startUs && t < endUs;

  /// Source position shown at timeline time [t], clamped into the clip.
  int sourceAt(int t) =>
      sourceInUs + ((t.clamp(startUs, endUs) - startUs) * speed).round();

  /// Longest this clip may be, given its source and [sourceInUs].
  int? get maxDurationUs => sourceDurationUs == null
      ? null
      : ((sourceDurationUs! - sourceInUs) / speed).floor();

  Clip copyWith({
    String? id,
    int? startUs,
    int? durationUs,
    int? sourceInUs,
    double? speed,
    double? volume,
    bool? muted,
    int? fadeInUs,
    int? fadeOutUs,
    ColorEffect? effect,
    double? effectIntensity,
    String? text,
    TextStyleSpec? textStyle,
    TransitionSpec? transitionOut,
    bool clearTransition = false,
    ClipTransform? transform,
    ChromaKey? chromaKey,
    bool clearChromaKey = false,
    VisualEffect? visualEffect,
  }) => Clip(
    id: id ?? this.id,
    kind: kind,
    startUs: startUs ?? this.startUs,
    durationUs: durationUs ?? this.durationUs,
    media: media,
    sourceDurationUs: sourceDurationUs,
    sourceInUs: sourceInUs ?? this.sourceInUs,
    mediaWidth: mediaWidth,
    mediaHeight: mediaHeight,
    hasAudio: hasAudio,
    speed: speed ?? this.speed,
    volume: volume ?? this.volume,
    muted: muted ?? this.muted,
    fadeInUs: fadeInUs ?? this.fadeInUs,
    fadeOutUs: fadeOutUs ?? this.fadeOutUs,
    effect: effect ?? this.effect,
    effectIntensity: effectIntensity ?? this.effectIntensity,
    text: text ?? this.text,
    textStyle: textStyle ?? this.textStyle,
    transitionOut: clearTransition
        ? null
        : (transitionOut ?? this.transitionOut),
    transform: transform ?? this.transform,
    chromaKey: clearChromaKey ? null : (chromaKey ?? this.chromaKey),
    visualEffect: visualEffect ?? this.visualEffect,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'startUs': startUs,
    'durationUs': durationUs,
    'media': media,
    'sourceDurationUs': sourceDurationUs,
    'sourceInUs': sourceInUs,
    'mediaWidth': mediaWidth,
    'mediaHeight': mediaHeight,
    'hasAudio': hasAudio,
    'speed': speed,
    'volume': volume,
    'muted': muted,
    'fadeInUs': fadeInUs,
    'fadeOutUs': fadeOutUs,
    'effect': effect.name,
    'effectIntensity': effectIntensity,
    'text': text,
    'textStyle': textStyle.toJson(),
    'transitionOut': transitionOut?.toJson(),
    if (!transform.isIdentity) 'transform': transform.toJson(),
    if (chromaKey != null) 'chromaKey': chromaKey!.toJson(),
    if (visualEffect != null) 'visualEffect': visualEffect!.name,
  };

  static Clip fromJson(Map<String, Object?> json) => Clip(
    id: json['id']! as String,
    kind: ClipKind.values.byName(json['kind']! as String),
    startUs: json['startUs']! as int,
    durationUs: json['durationUs']! as int,
    media: json['media'] as String?,
    sourceDurationUs: json['sourceDurationUs'] as int?,
    sourceInUs: json['sourceInUs'] as int? ?? 0,
    mediaWidth: json['mediaWidth'] as int?,
    mediaHeight: json['mediaHeight'] as int?,
    hasAudio: json['hasAudio'] as bool? ?? false,
    speed: (json['speed'] as num? ?? 1).toDouble(),
    volume: (json['volume'] as num? ?? 1).toDouble(),
    muted: json['muted'] as bool? ?? false,
    fadeInUs: json['fadeInUs'] as int? ?? 0,
    fadeOutUs: json['fadeOutUs'] as int? ?? 0,
    effect: ColorEffect.values.byName(json['effect'] as String? ?? 'none'),
    effectIntensity: (json['effectIntensity'] as num? ?? 1).toDouble(),
    text: json['text'] as String?,
    textStyle: json['textStyle'] == null
        ? const TextStyleSpec()
        : TextStyleSpec.fromJson(json['textStyle']! as Map<String, Object?>),
    transitionOut: json['transitionOut'] == null
        ? null
        : TransitionSpec.fromJson(
            json['transitionOut']! as Map<String, Object?>,
          ),
    transform: json['transform'] == null
        ? ClipTransform.identity
        : ClipTransform.fromJson(json['transform']! as Map<String, Object?>),
    chromaKey: json['chromaKey'] == null
        ? null
        : ChromaKey.fromJson(json['chromaKey']! as Map<String, Object?>),
    visualEffect: switch (json['visualEffect']) {
      final String name => VisualEffect.values.asNameMap()[name],
      _ => null,
    },
  );
}

/// A channel: clips of one kind that never overlap, sorted by start.
class Track {
  const Track({
    required this.id,
    required this.kind,
    this.clips = const [],
    this.hidden = false,
    this.muted = false,
  });

  final String id;
  final ClipKind kind;
  final List<Clip> clips;

  /// Visual channels: not drawn in the preview or export.
  final bool hidden;

  /// Channels with sound: silent in the preview and export.
  final bool muted;

  Track copyWith({List<Clip>? clips, bool? hidden, bool? muted}) => Track(
    id: id,
    kind: kind,
    clips: clips ?? this.clips,
    hidden: hidden ?? this.hidden,
    muted: muted ?? this.muted,
  );

  Clip? clipAt(int t) {
    for (final c in clips) {
      if (c.containsUs(t)) return c;
    }
    return null;
  }

  int get endUs => clips.fold(0, (m, c) => math.max(m, c.endUs));

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'hidden': hidden,
    'muted': muted,
    'clips': [for (final c in clips) c.toJson()],
  };

  static Track fromJson(Map<String, Object?> json) => Track(
    id: json['id']! as String,
    kind: ClipKind.values.byName(json['kind']! as String),
    hidden: json['hidden'] as bool? ?? false,
    muted: json['muted'] as bool? ?? false,
    clips: [
      for (final c in json['clips']! as List<Object?>)
        Clip.fromJson(c! as Map<String, Object?>),
    ],
  );
}

class Project {
  const Project({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.aspect = AspectPreset.portrait9x16,
    this.fitMode = FitMode.blur,
    this.audioBitrateKbps = 192,
    this.fps = 30,
    this.tags = const [],
    this.tracks = const [],
    this.cover,
  });

  static const version = 1;

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final AspectPreset aspect;
  final FitMode fitMode;
  final int audioBitrateKbps;
  final int fps;

  /// Labels for finding the project on the home screen, in the order added.
  final List<String> tags;

  /// Top to bottom as shown in the timeline. The first visual track is
  /// drawn on top.
  final List<Track> tracks;

  /// The picture shown before the video plays, if one was made.
  final ProjectCover? cover;

  int get durationUs => tracks.fold(0, (m, t) => math.max(m, t.endUs));

  Track? track(String id) {
    for (final t in tracks) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// The clip with [id] and the track that holds it.
  ({Track track, Clip clip})? find(String id) {
    for (final t in tracks) {
      for (final c in t.clips) {
        if (c.id == id) return (track: t, clip: c);
      }
    }
    return null;
  }

  Iterable<Clip> get allClips => tracks.expand((t) => t.clips);

  Project copyWith({
    String? name,
    DateTime? updatedAt,
    AspectPreset? aspect,
    FitMode? fitMode,
    int? audioBitrateKbps,
    int? fps,
    List<String>? tags,
    List<Track>? tracks,
    ProjectCover? cover,
    bool clearCover = false,
  }) => Project(
    id: id,
    name: name ?? this.name,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    aspect: aspect ?? this.aspect,
    fitMode: fitMode ?? this.fitMode,
    audioBitrateKbps: audioBitrateKbps ?? this.audioBitrateKbps,
    fps: fps ?? this.fps,
    tags: tags ?? this.tags,
    tracks: tracks ?? this.tracks,
    cover: clearCover ? null : cover ?? this.cover,
  );

  Map<String, Object?> toJson() => {
    'version': version,
    'id': id,
    'name': name,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'aspect': aspect.name,
    'fitMode': fitMode.name,
    'audioBitrateKbps': audioBitrateKbps,
    'fps': fps,
    if (tags.isNotEmpty) 'tags': tags,
    'tracks': [for (final t in tracks) t.toJson()],
    if (cover != null) 'cover': cover!.toJson(),
  };

  static Project fromJson(Map<String, Object?> json) => Project(
    id: json['id']! as String,
    name: json['name']! as String,
    createdAt: DateTime.parse(json['createdAt']! as String),
    updatedAt: DateTime.parse(json['updatedAt']! as String),
    aspect: AspectPreset.values.byName(json['aspect']! as String),
    fitMode: FitMode.values.byName(json['fitMode'] as String? ?? 'blur'),
    audioBitrateKbps: json['audioBitrateKbps'] as int? ?? 192,
    fps: json['fps'] as int? ?? 30,
    tags: [
      for (final t in json['tags'] as List<Object?>? ?? const []) t! as String,
    ],
    tracks: [
      for (final t in json['tracks']! as List<Object?>)
        Track.fromJson(t! as Map<String, Object?>),
    ],
    cover: json['cover'] == null
        ? null
        : ProjectCover.fromJson(json['cover']! as Map<String, Object?>),
  );
}
