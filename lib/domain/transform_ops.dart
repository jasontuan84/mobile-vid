/// The math behind free transform handles and gestures, in frame pixels.
///
/// Each operation takes the transform as it was when the drag began and
/// where the finger is now, and returns the new transform, so rounding
/// never builds up over a drag.
library;

import 'dart:math' as math;

import 'clip_transform.dart';

/// A point or vector in frame pixels.
class Vec {
  const Vec(this.x, this.y);

  static const zero = Vec(0, 0);

  final double x;
  final double y;

  Vec operator +(Vec o) => Vec(x + o.x, y + o.y);
  Vec operator -(Vec o) => Vec(x - o.x, y - o.y);
  Vec operator *(double k) => Vec(x * k, y * k);
  double dot(Vec o) => x * o.x + y * o.y;
  double get length => math.sqrt(x * x + y * y);
  double get angle => math.atan2(y, x);

  /// Turned clockwise on screen by [a] radians.
  Vec rotated(double a) {
    final c = math.cos(a), s = math.sin(a);
    return Vec(x * c - y * s, x * s + y * c);
  }

  @override
  String toString() => 'Vec(${x.toStringAsFixed(2)}, ${y.toStringAsFixed(2)})';
}

/// Smallest side a box may shrink to, in frame pixels.
const minBoxSide = 24.0;

/// Largest scale over the home box.
const maxScale = 10.0;

/// Directions of the four corners, clockwise from top left.
const cornerSigns = [Vec(-1, -1), Vec(1, -1), Vec(1, 1), Vec(-1, 1)];

/// Directions of the four edge middles: top, right, bottom, left.
const edgeSigns = [Vec(0, -1), Vec(1, 0), Vec(0, 1), Vec(-1, 0)];

/// A transformed box placed in a frame.
class TransformBox {
  const TransformBox(this.t, this.home, this.frameW, this.frameH);

  final ClipTransform t;
  final BoxSize home;
  final double frameW;
  final double frameH;

  Vec get center => Vec(t.x * frameW, t.y * frameH);
  double get width => home.w * t.scaleX;
  double get height => home.h * t.scaleY;

  /// A point given in the box's own axes, from its center, in the frame.
  Vec toFrame(Vec local) => center + local.rotated(t.radians);

  /// A frame point in the box's own axes, from its center.
  Vec toLocal(Vec p) => (p - center).rotated(-t.radians);

  /// Point at sign (-1, 0 or 1 per axis) of the box.
  Vec at(Vec sign) => toFrame(Vec(sign.x * width / 2, sign.y * height / 2));

  bool contains(Vec p) {
    final l = toLocal(p);
    return l.x.abs() <= width / 2 && l.y.abs() <= height / 2;
  }

  ClipTransform _withCenter(ClipTransform t, Vec c) =>
      t.copyWith(x: c.x / frameW, y: c.y / frameH);
}

/// Drags corner [i] to [p], keeping the opposite corner in place and the
/// box's proportions.
ClipTransform dragCorner(TransformBox b, int i, Vec p) {
  final sign = cornerSigns[i];
  final anchor = b.at(sign * -1);
  final diagonal = Vec(sign.x * b.width, sign.y * b.height);
  final d = (p - anchor).rotated(-b.t.radians);
  var k = d.dot(diagonal) / diagonal.dot(diagonal);
  k = _clampFactor(k, b.width, b.height, b.t.scaleX, b.t.scaleY);
  final t = b.t.copyWith(scaleX: b.t.scaleX * k, scaleY: b.t.scaleY * k);
  return b._withCenter(t, anchor + (diagonal * (k / 2)).rotated(b.t.radians));
}

/// Drags the middle of edge [i] to [p], stretching the box along one axis
/// while the opposite edge stays in place.
ClipTransform dragEdge(TransformBox b, int i, Vec p) {
  final n = edgeSigns[i];
  final horizontal = n.x != 0;
  final anchor = b.at(n * -1);
  final along = (p - anchor).rotated(-b.t.radians).dot(n);
  final home = horizontal ? b.home.w : b.home.h;
  final length = along.clamp(minBoxSide, home * maxScale);
  final t = horizontal
      ? b.t.copyWith(scaleX: length / home)
      : b.t.copyWith(scaleY: length / home);
  return b._withCenter(t, anchor + (n * (length / 2)).rotated(b.t.radians));
}

/// Turns the box around its center by how far the finger went around it
/// since [from].
ClipTransform dragRotate(TransformBox b, Vec from, Vec p) {
  final c = b.center;
  final turned = (p - c).angle - (from - c).angle;
  return b.t.copyWith(rotation: _normalize(b.t.rotation + _deg(turned)));
}

/// Two fingers: the box follows the focal point, grows by [scale] and
/// turns by [rotation] radians around it. Proportions are always kept.
/// With one finger this is a plain move.
ClipTransform pinch(
  TransformBox b,
  Vec focalStart,
  Vec focal,
  double scale,
  double rotation,
) {
  final k = _clampFactor(scale, b.width, b.height, b.t.scaleX, b.t.scaleY);
  final c = focal + ((b.center - focalStart) * k).rotated(rotation);
  final t = b.t.copyWith(
    scaleX: b.t.scaleX * k,
    scaleY: b.t.scaleY * k,
    rotation: _normalize(b.t.rotation + _deg(rotation)),
  );
  return b._withCenter(t, c);
}

/// Keeps a uniform factor within the smallest and largest box.
double _clampFactor(double k, double w, double h, double sx, double sy) {
  final lo = math.max(minBoxSide / w, minBoxSide / h);
  final hi = math.min(maxScale / sx, maxScale / sy);
  return k.clamp(lo, math.max(lo, hi));
}

double _deg(double rad) => rad * 180 / math.pi;

/// Into -180 to 180.
double _normalize(double deg) {
  var d = deg % 360;
  if (d > 180) d -= 360;
  if (d <= -180) d += 360;
  return d;
}

/// Snaps to the nearest quarter turn within [quarter] degrees, or to the
/// nearest eighth within [eighth]. Returns whether it snapped.
(double, bool) snapRotation(
  double deg, {
  double quarter = 4,
  double eighth = 2,
}) {
  for (final (step, within) in [(90.0, quarter), (45.0, eighth)]) {
    final near = (deg / step).round() * step;
    if ((deg - near).abs() <= within) return (_normalize(near), true);
  }
  return (deg, false);
}

/// Which frame lines the box center snapped to.
typedef CenterSnap = ({ClipTransform t, bool vertical, bool horizontal});

/// Pulls the box center onto the frame's middle lines when it is within
/// [within] frame pixels of them.
CenterSnap snapCenter(TransformBox b, double within) {
  var t = b.t;
  final c = b.center;
  final v = (c.x - b.frameW / 2).abs() <= within;
  final h = (c.y - b.frameH / 2).abs() <= within;
  if (v) t = t.copyWith(x: 0.5);
  if (h) t = t.copyWith(y: 0.5);
  return (t: t, vertical: v, horizontal: h);
}

/// Snaps an evenly scaled box back to its home size when within [within].
ClipTransform snapScale(ClipTransform t, {double within = 0.03}) {
  if ((t.scaleX - t.scaleY).abs() > 1e-6) return t;
  if ((t.scaleX - 1).abs() > within) return t;
  return t.copyWith(scaleX: 1, scaleY: 1);
}

/// Scale over the home box that covers the whole frame without gaps when
/// the box is not turned.
double fillScale(BoxSize home, double frameW, double frameH) =>
    math.max(frameW / home.w, frameH / home.h);
