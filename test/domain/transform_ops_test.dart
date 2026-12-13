import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/domain/clip_transform.dart';
import 'package:mobilevid/domain/project.dart';
import 'package:mobilevid/domain/transform_ops.dart';

void main() {
  // A 1080x1920 frame holding a 16:9 video: home box 1080 x 607.5.
  const frameW = 1080.0, frameH = 1920.0;
  final home = homeSize(16 / 9, frameW, frameH);
  TransformBox box(ClipTransform t) => TransformBox(t, home, frameW, frameH);

  void near(Vec a, Vec b) {
    expect(a.x, closeTo(b.x, 1e-6));
    expect(a.y, closeTo(b.y, 1e-6));
  }

  test('the home box fits the media inside the frame, or covers it', () {
    expect(home.w, 1080);
    expect(home.h, closeTo(607.5, 1e-9));
    final cover = homeSize(16 / 9, frameW, frameH, cover: true);
    expect(cover.h, 1920);
    expect(cover.w, closeTo(3413.33, 0.01));
  });

  test('a corner drag keeps proportions and the opposite corner', () {
    const t = ClipTransform(rotation: 30);
    final b = box(t);
    final anchor = b.at(cornerSigns[0]);
    // Drag the bottom right corner out along the diagonal to double size.
    final target = anchor + (b.at(cornerSigns[2]) - anchor) * 2;
    final next = dragCorner(b, 2, target);
    expect(next.scaleX, closeTo(2, 1e-9));
    expect(next.scaleY, closeTo(2, 1e-9));
    expect(next.rotation, 30);
    near(box(next).at(cornerSigns[0]), anchor);
  });

  test('an edge drag stretches one axis and keeps the opposite edge', () {
    final b = box(const ClipTransform(rotation: 90));
    final left = b.at(edgeSigns[3]);
    // Turned a quarter, the right edge points down; pull it 200 px further.
    final next = dragEdge(b, 1, b.at(edgeSigns[1]) + const Vec(0, 200));
    expect(next.scaleX, closeTo((1080 + 200) / 1080, 1e-9));
    expect(next.scaleY, 1);
    near(box(next).at(edgeSigns[3]), left);
  });

  test('a box never shrinks below the smallest side', () {
    final b = box(ClipTransform.identity);
    final next = dragCorner(b, 2, b.at(cornerSigns[0]));
    expect(box(next).height, closeTo(minBoxSide, 1e-9));
    final thin = dragEdge(b, 1, b.at(edgeSigns[3]) - const Vec(50, 0));
    expect(box(thin).width, minBoxSide);
  });

  test('the rotate handle turns by the angle swept around the center', () {
    final b = box(ClipTransform.identity);
    final c = b.center;
    final next = dragRotate(b, c + const Vec(100, 0), c + const Vec(0, 100));
    expect(next.rotation, closeTo(90, 1e-9));
    expect(next.x, 0.5);
  });

  test('a pinch scales and turns around the fingers, evenly', () {
    const t = ClipTransform(scaleX: 1.5, scaleY: 0.5);
    final b = box(t);
    final focal = b.center + const Vec(100, 0);
    final next = pinch(b, focal, focal, 2, 0);
    expect(next.scaleX, closeTo(3, 1e-9));
    expect(next.scaleY, closeTo(1, 1e-9));
    // The point under the fingers stays put: the center moved away from it.
    near(box(next).center, b.center - const Vec(100, 0));
  });

  test('one finger moves the box', () {
    final b = box(ClipTransform.identity);
    final next = pinch(b, const Vec(10, 10), const Vec(118, 202), 1, 0);
    expect(next.x, closeTo(0.5 + 108 / frameW, 1e-9));
    expect(next.y, closeTo(0.5 + 192 / frameH, 1e-9));
  });

  test('rotation snaps to quarter and eighth turns', () {
    expect(snapRotation(87), (90.0, true));
    expect(snapRotation(46.5), (45.0, true));
    expect(snapRotation(40), (40.0, false));
    expect(snapRotation(-178), (180.0, true));
  });

  test('the center snaps to the middle lines', () {
    final b = box(const ClipTransform(x: 0.503, y: 0.7));
    final s = snapCenter(b, 6);
    expect(s.t.x, 0.5);
    expect(s.vertical, isTrue);
    expect(s.horizontal, isFalse);
  });

  test('a clip keeps its transform through JSON, and old clips have none', () {
    const t = ClipTransform(
      x: 0.3,
      y: 0.6,
      scaleX: 1.2,
      scaleY: 0.8,
      rotation: -15,
      flipX: true,
    );
    const clip = Clip(
      id: 'a',
      kind: ClipKind.image,
      startUs: 0,
      durationUs: usPerSecond,
      transform: t,
    );
    expect(Clip.fromJson(clip.toJson()).transform, t);
    final plain = clip.copyWith(transform: ClipTransform.identity).toJson();
    expect(plain.containsKey('transform'), isFalse);
    expect(Clip.fromJson(plain).transform.isIdentity, isTrue);
  });
}
