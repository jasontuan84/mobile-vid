import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/domain/project.dart';
import 'package:mobilevid/features/editor/timeline_zoom.dart';

void main() {
  const s = usPerSecond;

  test('a long project can zoom out until it fits one half', () {
    final r = zoomRange(width: 832, durationUs: 600 * s, fps: 30);
    expect(r.min, closeTo((416 - 16) / 600, 1e-9));
    expect(r.max, 30 * framePixels);
  });

  test('a short project can still zoom out to the default', () {
    final r = zoomRange(width: 832, durationUs: 2 * s, fps: 30);
    expect(r.min, defaultPps);
  });

  test('fit shows the longer side of the project around the playhead', () {
    // Playhead at 3 s of 10 s: the 7 s after it must fit 400 px.
    final pps = fitPps(
      width: 832,
      durationUs: 10 * s,
      playheadUs: 3 * s,
      fps: 30,
    );
    expect(pps, closeTo(400 / 7, 1e-9));
    // A very short project is capped at the closest zoom.
    expect(
      fitPps(width: 832, durationUs: s ~/ 10, playheadUs: 0, fps: 30),
      30 * framePixels,
    );
  });

  test('ruler steps go from frames to minutes', () {
    expect(rulerStep(30 * framePixels, 30), 5);
    expect(rulerStep(80, 30), 30);
    expect(rulerStep(20, 30), 5 * 30);
    // 300 s at 0.5 px/s is 150 px apart.
    expect(rulerStep(0.5, 30), 300 * 30);
    // Frame steps stop below one second.
    expect(rulerSteps(10).take(4), [1, 2, 5, 10]);
  });

  test('labels show the clock on whole seconds and frames between', () {
    String clock(int us) => '${us ~/ s}s';
    expect(rulerLabel(60, 30, clock), '2s');
    expect(rulerLabel(65, 30, clock), '5f');
  });
}
