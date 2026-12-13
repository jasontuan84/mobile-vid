/// Chroma key: makes a backdrop color (a green or blue screen) see-through
/// and takes its tint off what remains.
///
/// The math follows FFmpeg's `chromakey` and `despill` filters, which the
/// export uses, so the preview shader can match them:
///
/// - Distance is measured on chroma only (U and V of full range BT.601),
///   so shadows on the screen key out as well as its bright parts. FFmpeg
///   averages it over the 3x3 pixels around each pixel.
/// - Below [ChromaKey.similarity] a pixel is cleared; over the next
///   [ChromaKey.blend] it fades in.
/// - Despill pulls the screen's channel down toward the mean of the other
///   two wherever it stands out, by [ChromaKey.despill].
library;

import 'dart:math' as math;
import 'dart:typed_data';

enum SpillChannel { none, green, blue }

class ChromaKey {
  const ChromaKey({
    this.color = 0x00B140,
    this.similarity = 0.12,
    this.blend = 0.08,
    this.despill = 0.5,
  });

  /// Backdrop color, 0xRRGGBB.
  final int color;

  /// 0.01–1: how close to [color] a pixel must be to clear.
  final double similarity;

  /// 0–1: width of the soft edge past [similarity].
  final double blend;

  /// 0–1: how much of the backdrop's tint to remove.
  final double despill;

  int get red => (color >> 16) & 0xFF;
  int get green => (color >> 8) & 0xFF;
  int get blue => color & 0xFF;

  /// The channel the backdrop tints with: its strongest of green and blue,
  /// or none for other colors.
  SpillChannel get spill {
    if (green >= red && green >= blue) return SpillChannel.green;
    if (blue > red && blue > green) return SpillChannel.blue;
    return SpillChannel.none;
  }

  ChromaKey copyWith({
    int? color,
    double? similarity,
    double? blend,
    double? despill,
  }) => ChromaKey(
    color: color ?? this.color,
    similarity: similarity ?? this.similarity,
    blend: blend ?? this.blend,
    despill: despill ?? this.despill,
  );

  Map<String, Object?> toJson() => {
    'color': color,
    'similarity': similarity,
    'blend': blend,
    'despill': despill,
  };

  static ChromaKey fromJson(Map<String, Object?> json) => ChromaKey(
    color: json['color'] as int? ?? 0x00B140,
    similarity: (json['similarity'] as num? ?? 0.12).toDouble(),
    blend: (json['blend'] as num? ?? 0.08).toDouble(),
    despill: (json['despill'] as num? ?? 0.5).toDouble(),
  );

  @override
  bool operator ==(Object other) =>
      other is ChromaKey &&
      other.color == color &&
      other.similarity == similarity &&
      other.blend == blend &&
      other.despill == despill;

  @override
  int get hashCode => Object.hash(color, similarity, blend, despill);

  /// Pure green and blue screens, and the classic studio shades.
  static const presetGreen = 0x00B140;
  static const presetBlue = 0x0047BB;

  // Slider scales. Similarity past 0.4 clears nearly everything, and a
  // soft edge past 0.3 washes the whole picture out.
  static const maxSimilarity = 0.4;
  static const maxBlend = 0.3;
}

/// Full range BT.601 chroma of 0–255 RGB, in 0–255 units.
(double u, double v) chromaOf(int r, int g, int b) => (
  -0.16874 * r - 0.33126 * g + 0.5 * b + 128,
  0.5 * r - 0.41869 * g - 0.08131 * b + 128,
);

/// How far a pixel's chroma is from the key's, 0–1, as FFmpeg measures it
/// for one pixel.
double chromaDistance(int r, int g, int b, ChromaKey key) {
  final (u, v) = chromaOf(r, g, b);
  final (ku, kv) = chromaOf(key.red, key.green, key.blue);
  final du = u - ku, dv = v - kv;
  return math.sqrt((du * du + dv * dv) / (255.0 * 255.0 * 2));
}

/// Opacity left after keying, 0–1, from the averaged [distance].
double keyAlpha(double distance, ChromaKey key) {
  if (key.blend > 0.0001) {
    return ((distance - key.similarity) / key.blend).clamp(0.0, 1.0);
  }
  return distance > key.similarity ? 1 : 0;
}

/// A pixel with the backdrop's tint pulled out, 0–1 channels.
(double, double, double) despillPixel(
  double r,
  double g,
  double b,
  ChromaKey key,
) {
  switch (key.spill) {
    case SpillChannel.none:
      return (r, g, b);
    case SpillChannel.green:
      final spill = math.max(g - (r * 0.5 + b * 0.5), 0.0);
      return (r, math.max(g - spill * key.despill, 0.0), b);
    case SpillChannel.blue:
      final spill = math.max(b - (r * 0.5 + g * 0.5), 0.0);
      return (r, g, math.max(b - spill * key.despill, 0.0));
  }
}

/// Guesses the backdrop from the outer band of a frame, where a screen
/// usually shows: the median of the clearly green or clearly blue pixels
/// there, whichever are more. Null when the edges have neither.
///
/// [rgba] holds [width] x [height] pixels, 4 bytes each.
int? detectKeyColor(Uint8List rgba, int width, int height) {
  final band = math.max(1, (math.min(width, height) * 0.08).round());
  final step = math.max(1, math.min(width, height) ~/ 160);
  final greens = <int>[], blues = <int>[];
  for (var y = 0; y < height; y += step) {
    for (var x = 0; x < width; x += step) {
      final edge =
          x < band || y < band || x >= width - band || y >= height - band;
      if (!edge) continue;
      final i = (y * width + x) * 4;
      if (rgba[i + 3] < 128) continue;
      final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
      if (g > r + 40 && g > b + 25) greens.add(r << 16 | g << 8 | b);
      if (b > r + 40 && b > g + 25) blues.add(r << 16 | g << 8 | b);
    }
  }
  final picked = greens.length >= blues.length ? greens : blues;
  // Too few to be a backdrop.
  if (picked.length < 12) return null;
  int median(int shift) {
    final values = [for (final c in picked) (c >> shift) & 0xFF]..sort();
    return values[values.length ~/ 2];
  }

  return median(16) << 16 | median(8) << 8 | median(0);
}

/// The FFmpeg filters for [key], to run on the clip's own pixels before it
/// is placed or color graded. Leaves the stream in RGBA.
List<String> chromaKeyFilters(ChromaKey key) {
  String f(double v) => v.toStringAsFixed(4);
  final hex = key.color.toRadixString(16).padLeft(6, '0');
  return [
    // Full range BT.601, so the key's chroma and the pixels' agree.
    'scale=out_range=full:out_color_matrix=bt601',
    'format=yuv444p',
    'chromakey=color=0x$hex:similarity=${f(math.max(0.01, key.similarity))}'
        ':blend=${f(key.blend)}',
    'format=rgba',
    if (key.spill != SpillChannel.none && key.despill > 0)
      'despill=type=${key.spill.name}:mix=0.5:expand=0:red=0'
          ':green=${key.spill == SpillChannel.green ? f(-key.despill) : '0'}'
          ':blue=${key.spill == SpillChannel.blue ? f(-key.despill) : '0'}'
          ':brightness=0:alpha=0',
  ];
}
