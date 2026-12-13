/// Free transform of a photo or video clip: where it sits in the frame, how
/// big it is and how it is turned.
///
/// A clip first gets its home box: the media fitted into the frame (or
/// covering it, for the bottom channel in fill mode), centered. The
/// transform then moves, stretches, turns and flips that box. The preview
/// and the export both start from [homeSize], so they agree.
///
/// Angles turn clockwise on screen (y points down), as in Flutter's
/// Matrix4.rotationZ and FFmpeg's rotate filter.
library;

import 'dart:math' as math;

class ClipTransform {
  const ClipTransform({
    this.x = 0.5,
    this.y = 0.5,
    this.scaleX = 1,
    this.scaleY = 1,
    this.rotation = 0,
    this.flipX = false,
    this.flipY = false,
  });

  static const identity = ClipTransform();

  /// Center of the box as a fraction of the frame width and height.
  final double x;
  final double y;

  /// Box size as a multiple of the home box. Always positive: [flipX] and
  /// [flipY] mirror the picture.
  final double scaleX;
  final double scaleY;

  /// Degrees, clockwise.
  final double rotation;
  final bool flipX;
  final bool flipY;

  bool get isIdentity => this == identity;

  double get radians => rotation * math.pi / 180;

  ClipTransform copyWith({
    double? x,
    double? y,
    double? scaleX,
    double? scaleY,
    double? rotation,
    bool? flipX,
    bool? flipY,
  }) => ClipTransform(
    x: x ?? this.x,
    y: y ?? this.y,
    scaleX: scaleX ?? this.scaleX,
    scaleY: scaleY ?? this.scaleY,
    rotation: rotation ?? this.rotation,
    flipX: flipX ?? this.flipX,
    flipY: flipY ?? this.flipY,
  );

  Map<String, Object?> toJson() => {
    'x': x,
    'y': y,
    'scaleX': scaleX,
    'scaleY': scaleY,
    'rotation': rotation,
    'flipX': flipX,
    'flipY': flipY,
  };

  static ClipTransform fromJson(Map<String, Object?> json) => ClipTransform(
    x: (json['x'] as num? ?? 0.5).toDouble(),
    y: (json['y'] as num? ?? 0.5).toDouble(),
    scaleX: (json['scaleX'] as num? ?? 1).toDouble(),
    scaleY: (json['scaleY'] as num? ?? 1).toDouble(),
    rotation: (json['rotation'] as num? ?? 0).toDouble(),
    flipX: json['flipX'] as bool? ?? false,
    flipY: json['flipY'] as bool? ?? false,
  );

  @override
  bool operator ==(Object other) =>
      other is ClipTransform &&
      other.x == x &&
      other.y == y &&
      other.scaleX == scaleX &&
      other.scaleY == scaleY &&
      other.rotation == rotation &&
      other.flipX == flipX &&
      other.flipY == flipY;

  @override
  int get hashCode => Object.hash(x, y, scaleX, scaleY, rotation, flipX, flipY);
}

/// A size in frame pixels.
typedef BoxSize = ({double w, double h});

/// The media's untransformed box: fitted inside the frame, or covering it
/// when [cover] is set. [mediaAspect] is width over height.
BoxSize homeSize(
  double mediaAspect,
  double frameW,
  double frameH, {
  bool cover = false,
}) {
  final wider = mediaAspect > frameW / frameH;
  return wider != cover
      ? (w: frameW, h: frameW / mediaAspect)
      : (w: frameH * mediaAspect, h: frameH);
}

/// Width over height of a clip's media, or 1 when unknown.
double mediaAspectOf(int? width, int? height) =>
    width == null || height == null || width <= 0 || height <= 0
    ? 1
    : width / height;
