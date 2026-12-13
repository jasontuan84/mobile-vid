/// Effects that change the whole picture for a while, such as an old film
/// look. They live on effect channels and apply to every channel below
/// theirs. The preview draws them with a shader (`shaders/<name>.frag`) and
/// the export with FFmpeg filters (lib/media/export_builder.dart); the
/// numbers here are shared by both, so the two look alike.
library;

import 'color_effect.dart';

enum VisualEffect {
  oldFilm;

  /// The preview shader, listed under `flutter: shaders:` in pubspec.yaml.
  String get shaderAsset => switch (this) {
    oldFilm => 'shaders/old_film.frag',
  };
}

/// Old film at strength 0–1: sepia and a little less contrast, a flicker
/// in brightness, grain, darker corners and a thin scratch now and then.
abstract final class OldFilm {
  /// The color part, as for color effects: sepia, then less contrast.
  static ColorMatrix colorAt(double k) => ColorMatrix.chain([
    ColorMatrix.sepia.withIntensity(0.75 * k),
    ColorMatrix.contrast(1 - 0.1 * k),
  ]);

  /// Brightness swing, in 0–1 units, at full strength.
  static const flicker = 0.05;

  /// The two waves that make the flicker, in Hz, and their weights.
  static const flickerHz1 = 7.3, flickerHz2 = 13.7;
  static const flickerW1 = 0.6, flickerW2 = 0.4;

  /// Grain strength in FFmpeg `noise` units (0–100) at full strength.
  static const grain = 28;

  /// FFmpeg `vignette` angle at full strength; corners darken by
  /// cos(angle × distance / half diagonal)⁴.
  static const vignetteAngle = 0.7;

  /// The scratch can change this many times a second.
  static const scratchHz = 12;

  /// Share of those steps that show a scratch.
  static const scratchChance = 0.35;

  /// Scratch opacity at full strength.
  static const scratchAlpha = 0.35;

  /// Step n shows a scratch when fract(n × [chanceStep]) is under
  /// [scratchChance], at x = fract(n × [placeStep]) of the width. Plain
  /// multiples keep float32 (shader) and double (FFmpeg) in step.
  static const chanceStep = 0.7548777, placeStep = 0.618034;
}
