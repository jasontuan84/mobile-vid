/// A project's cover: the picture platforms show before a video plays.
///
/// It is drawn from a frame of the project or from a photo, graded with a
/// color filter and topped with a title. It has no place in time: the
/// timeline shows it in its own channel above the others.
library;

import 'dart:math' as math;

import 'color_effect.dart';
import 'project.dart';

enum CoverSource { frame, image }

class ProjectCover {
  const ProjectCover({
    this.source = CoverSource.frame,
    this.atUs = 0,
    this.media,
    this.mediaWidth,
    this.mediaHeight,
    this.zoom = 1,
    this.cx = 0.5,
    this.cy = 0.5,
    this.effect = ColorEffect.none,
    this.effectIntensity = 1,
    this.title = '',
    this.titleStyle = defaultTitleStyle,
    this.firstFrame = true,
    this.embed = true,
  });

  /// Big, bold and high on the frame, clear of the platforms' buttons.
  static const defaultTitleStyle = TextStyleSpec(
    sizeFraction: 0.07,
    y: 0.3,
    background: 0x00000000,
  );

  final CoverSource source;

  /// The project frame, for [CoverSource.frame].
  final int atUs;

  /// The photo, a file in the project's media folder, for
  /// [CoverSource.image].
  final String? media;
  final int? mediaWidth;
  final int? mediaHeight;

  /// How the photo covers the frame: [zoom] times the size that just
  /// covers it, centered at ([cx], [cy]) as fractions of the frame.
  final double zoom;
  final double cx;
  final double cy;

  final ColorEffect effect;
  final double effectIntensity;

  /// Text drawn over the picture, styled like a text clip.
  final String title;
  final TextStyleSpec titleStyle;

  /// On export: show the cover as the video's first frame, which most
  /// platforms use as the default cover.
  final bool firstFrame;

  /// On export: store the cover in the MP4 as its picture.
  final bool embed;

  /// The title as a text clip, for the shared text painter.
  Clip get titleClip => Clip(
    id: 'cover-title',
    kind: ClipKind.text,
    startUs: 0,
    durationUs: 1,
    text: title,
    textStyle: titleStyle,
  );

  ProjectCover copyWith({
    CoverSource? source,
    int? atUs,
    String? media,
    int? mediaWidth,
    int? mediaHeight,
    double? zoom,
    double? cx,
    double? cy,
    ColorEffect? effect,
    double? effectIntensity,
    String? title,
    TextStyleSpec? titleStyle,
    bool? firstFrame,
    bool? embed,
  }) => ProjectCover(
    source: source ?? this.source,
    atUs: atUs ?? this.atUs,
    media: media ?? this.media,
    mediaWidth: mediaWidth ?? this.mediaWidth,
    mediaHeight: mediaHeight ?? this.mediaHeight,
    zoom: zoom ?? this.zoom,
    cx: cx ?? this.cx,
    cy: cy ?? this.cy,
    effect: effect ?? this.effect,
    effectIntensity: effectIntensity ?? this.effectIntensity,
    title: title ?? this.title,
    titleStyle: titleStyle ?? this.titleStyle,
    firstFrame: firstFrame ?? this.firstFrame,
    embed: embed ?? this.embed,
  );

  Map<String, Object?> toJson() => {
    'source': source.name,
    'atUs': atUs,
    'media': ?media,
    'mediaWidth': ?mediaWidth,
    'mediaHeight': ?mediaHeight,
    'zoom': zoom,
    'cx': cx,
    'cy': cy,
    'effect': effect.name,
    'effectIntensity': effectIntensity,
    'title': title,
    'titleStyle': titleStyle.toJson(),
    'firstFrame': firstFrame,
    'embed': embed,
  };

  static ProjectCover fromJson(Map<String, Object?> json) => ProjectCover(
    source: CoverSource.values.byName(json['source'] as String? ?? 'frame'),
    atUs: json['atUs'] as int? ?? 0,
    media: json['media'] as String?,
    mediaWidth: json['mediaWidth'] as int?,
    mediaHeight: json['mediaHeight'] as int?,
    zoom: (json['zoom'] as num?)?.toDouble() ?? 1,
    cx: (json['cx'] as num?)?.toDouble() ?? 0.5,
    cy: (json['cy'] as num?)?.toDouble() ?? 0.5,
    effect: ColorEffect.values.byName(json['effect'] as String? ?? 'none'),
    effectIntensity: (json['effectIntensity'] as num?)?.toDouble() ?? 1,
    title: json['title'] as String? ?? '',
    titleStyle: json['titleStyle'] == null
        ? defaultTitleStyle
        : TextStyleSpec.fromJson(json['titleStyle']! as Map<String, Object?>),
    firstFrame: json['firstFrame'] as bool? ?? true,
    embed: json['embed'] as bool? ?? true,
  );

  @override
  bool operator ==(Object other) =>
      other is ProjectCover &&
      other.source == source &&
      other.atUs == atUs &&
      other.media == media &&
      other.mediaWidth == mediaWidth &&
      other.mediaHeight == mediaHeight &&
      other.zoom == zoom &&
      other.cx == cx &&
      other.cy == cy &&
      other.effect == effect &&
      other.effectIntensity == effectIntensity &&
      other.title == title &&
      other.titleStyle == titleStyle &&
      other.firstFrame == firstFrame &&
      other.embed == embed;

  @override
  int get hashCode => Object.hash(
    source,
    atUs,
    media,
    zoom,
    cx,
    cy,
    effect,
    effectIntensity,
    title,
    titleStyle,
    firstFrame,
    embed,
  );
}

/// Where a photo of [imageW]×[imageH] goes in a frame of
/// [frameW]×[frameH]: covering it, [zoom] times larger, centered at
/// ([cx], [cy]) but never leaving a gap at an edge.
({double left, double top, double width, double height}) coverImageRect({
  required double imageW,
  required double imageH,
  required double frameW,
  required double frameH,
  double zoom = 1,
  double cx = 0.5,
  double cy = 0.5,
}) {
  final fill = math.max(frameW / imageW, frameH / imageH) * math.max(1, zoom);
  final w = imageW * fill, h = imageH * fill;
  final clampedX = (cx * frameW).clamp(frameW - w / 2, w / 2);
  final clampedY = (cy * frameH).clamp(frameH - h / 2, h / 2);
  return (left: clampedX - w / 2, top: clampedY - h / 2, width: w, height: h);
}

/// The center that [coverImageRect] actually uses, as fractions of the
/// frame: what a drag should store so the photo stays put at an edge.
({double cx, double cy}) clampCoverCenter({
  required double imageW,
  required double imageH,
  required double frameW,
  required double frameH,
  required double zoom,
  required double cx,
  required double cy,
}) {
  final r = coverImageRect(
    imageW: imageW,
    imageH: imageH,
    frameW: frameW,
    frameH: frameH,
    zoom: zoom,
    cx: cx,
    cy: cy,
  );
  return (
    cx: (r.left + r.width / 2) / frameW,
    cy: (r.top + r.height / 2) / frameH,
  );
}

/// Regions of a 9:16 frame that TikTok and Reels cover with their own
/// buttons and captions, as fractions of the frame: keep titles out.
const coverSafeZones = [
  // Top bar: tabs and search.
  (left: 0.0, top: 0.0, width: 1.0, height: 0.08),
  // Right column: like, comment, share.
  (left: 0.84, top: 0.38, width: 0.16, height: 0.5),
  // Bottom: name, caption and music.
  (left: 0.0, top: 0.8, width: 1.0, height: 0.2),
];
