/// Timeline zoom limits and ruler steps, in pixels per second.
///
/// The playhead stays at the middle of the timeline and zoom pivots on it,
/// so the frame in the preview never changes while zooming.
library;

import 'dart:math' as math;

import '../../domain/project.dart';

/// Zoom when a project opens.
const defaultPps = 80.0;

/// Width of one frame at the closest zoom.
const framePixels = 24.0;

/// Gap kept between the project's ends and the timeline's edges at "fit".
const _fitMargin = 16.0;

/// Each zoom button press scales by this.
const zoomStep = 1.5;

/// Room on each side of the playhead.
double _half(double width) => math.max(1, width / 2 - _fitMargin);

/// Closest and farthest zoom for a timeline [width] pixels wide.
///
/// Farthest: the whole project fits in one half, so it all shows even with
/// the playhead at an end; never farther out than [defaultPps] needs.
/// Closest: one frame is [framePixels] wide.
({double min, double max}) zoomRange({
  required double width,
  required int durationUs,
  required int fps,
}) {
  final seconds = durationUs / usPerSecond;
  final whole = seconds > 0 ? _half(width) / seconds : defaultPps;
  return (
    min: math.min(whole, defaultPps),
    max: math.max(fps * framePixels, defaultPps),
  );
}

/// The zoom that shows the whole project around the playhead where it
/// is: the longer side of it just fits its half of the timeline.
double fitPps({
  required double width,
  required int durationUs,
  required int playheadUs,
  required int fps,
}) {
  final range = zoomRange(width: width, durationUs: durationUs, fps: fps);
  final t = playheadUs.clamp(0, math.max(0, durationUs));
  final side = math.max(t, durationUs - t) / usPerSecond;
  if (side <= 0) return defaultPps;
  return (_half(width) / side).clamp(range.min, range.max);
}

/// Ruler steps in frames: single frames up to half a second, then seconds
/// and minutes.
List<int> rulerSteps(int fps) => [
  for (final f in [1, 2, 5, 10, 15])
    if (f < fps) f,
  for (final s in [1, 2, 5, 10, 15, 30, 60, 120, 300, 600]) s * fps,
];

/// The smallest step, in frames, whose labels sit at least [minGap]
/// pixels apart.
int rulerStep(double pps, int fps, {double minGap = 70}) {
  final steps = rulerSteps(fps);
  return steps.firstWhere(
    (f) => f / fps * pps >= minGap,
    orElse: () => steps.last,
  );
}

/// Ruler label for frame [frame]: the clock on whole seconds, else the
/// frame within its second, like "15f".
String rulerLabel(int frame, int fps, String Function(int us) clock) =>
    frame % fps == 0 ? clock(frame ~/ fps * usPerSecond) : '${frame % fps}f';
