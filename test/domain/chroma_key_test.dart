import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/domain/chroma_key.dart';
import 'package:mobilevid/domain/project.dart';

void main() {
  const key = ChromaKey(color: 0x00B140, similarity: 0.1, blend: 0.05);

  test('the backdrop color clears and a face stays', () {
    expect(keyAlpha(chromaDistance(0, 177, 64, key), key), 0);
    // A darker shade of the same screen differs mostly in brightness,
    // which the chroma distance ignores.
    expect(keyAlpha(chromaDistance(0, 110, 40, key), key), 0);
    expect(keyAlpha(chromaDistance(230, 180, 150, key), key), 1);
  });

  test('without a soft edge the cut is hard', () {
    const hard = ChromaKey(color: 0x00B140, similarity: 0.1, blend: 0);
    final d = chromaDistance(90, 170, 100, hard);
    expect(keyAlpha(d, hard), d > 0.1 ? 1 : 0);
  });

  test('despill pulls green down to the mean of red and blue', () {
    final (r, g, b) = despillPixel(0.6, 0.9, 0.4, key);
    expect(r, 0.6);
    expect(b, 0.4);
    // Spill 0.9 - 0.5 = 0.4, half of it removed.
    expect(g, closeTo(0.7, 1e-9));
    // Colors without spill are left alone.
    expect(despillPixel(0.9, 0.7, 0.6, key), (0.9, 0.7, 0.6));
  });

  test('a blue screen despills blue, other colors nothing', () {
    const blue = ChromaKey(color: 0x0047BB, despill: 1);
    expect(blue.spill, SpillChannel.blue);
    final (_, _, b) = despillPixel(0.2, 0.4, 0.9, blue);
    expect(b, closeTo(0.3, 1e-9));
    expect(const ChromaKey(color: 0xD02020).spill, SpillChannel.none);
  });

  test('finds a green screen around the subject', () {
    const w = 100, h = 160;
    final px = Uint8List(w * h * 4);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = (y * w + x) * 4;
        final subject = x > 30 && x < 70 && y > 40;
        // A slightly uneven screen.
        final c = subject ? [220, 170, 140] : [10, 170 + (x + y) % 20, 60];
        px.setAll(i, [...c, 255]);
      }
    }
    final found = detectKeyColor(px, w, h)!;
    expect((found >> 16) & 0xFF, 10);
    expect((found >> 8) & 0xFF, inInclusiveRange(170, 189));
    expect(found & 0xFF, 60);
  });

  test('finds nothing when the edges are not a screen', () {
    const w = 64, h = 64;
    final px = Uint8List(w * h * 4);
    for (var i = 0; i < w * h; i++) {
      px.setAll(i * 4, [200, 120, 90, 255]);
    }
    expect(detectKeyColor(px, w, h), isNull);
  });

  test('a clip keeps its key through JSON, and old clips have none', () {
    const clip = Clip(
      id: 'a',
      kind: ClipKind.video,
      startUs: 0,
      durationUs: usPerSecond,
      chromaKey: key,
    );
    expect(Clip.fromJson(clip.toJson()).chromaKey, key);
    final off = clip.copyWith(clearChromaKey: true).toJson();
    expect(off.containsKey('chromaKey'), isFalse);
    expect(Clip.fromJson(off).chromaKey, isNull);
  });
}
