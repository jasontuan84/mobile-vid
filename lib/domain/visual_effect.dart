/// Effects that change the whole picture for a while. They live on effect
/// channels and apply to every channel below theirs.
///
/// Each effect is a recipe ([EffectSpec]) of a few shared steps. The
/// preview runs the steps in one shader (`shaders/visual_effect.frag`) and
/// draws particles with lib/media/effect_painters.dart; the export runs
/// the same steps as FFmpeg filters (lib/media/export_builder.dart) and
/// overlays particles drawn by the same painters. The formulas below are
/// the single description both follow.
///
/// Time is in seconds from the start of the effect clip.
library;

import 'color_effect.dart';

enum EffectCategory { retro, glitch, stylize, particles }

/// How the picture moves.
enum Shake {
  none,

  /// Two sine waves per axis: [shakeOffset].
  smooth,

  /// A new random offset at each step, or none: [shakeOffset].
  jitter,
}

/// Which half (or quarter) of the picture is reflected over the rest.
enum Mirror { none, horizontal, vertical, quad }

/// Particles drawn over the picture, repeating every [overlayLoopSeconds].
enum EffectOverlay {
  none,
  snow,
  rain,
  fireflies,
  bubbles,
  hearts,
  confetti,
  lightLeak,
}

/// A drawn overlay repeats after this many seconds, so the export draws
/// one loop and repeats it.
const overlayLoopSeconds = 4;

/// One effect's recipe at full strength. Steps run in this order: blur,
/// shake, mirror, pixelate, RGB split, color matrix, posterize, hue spin,
/// brightness (flicker and strobe), grain, vignette, scanlines, scratch,
/// overlay. Lengths are shares of the frame width (or height, for
/// scanlines), so the preview and every export size agree.
class EffectSpec {
  const EffectSpec({
    this.blur = 0,
    this.shake = Shake.none,
    this.shakeAmount = 0,
    this.shakeHz = 0,
    this.mirror = Mirror.none,
    this.pixel = 0,
    this.rgbSplit = 0,
    this.color,
    this.posterize = 0,
    this.hueSpin = 0,
    this.flicker = 0,
    this.strobe = 0,
    this.strobeHz = 0,
    this.grain = 0,
    this.vignette = 0,
    this.scanlines = 0,
    this.scanlineDark = 0,
    this.scratch = 0,
    this.overlay = EffectOverlay.none,
  });

  /// Gaussian blur sigma.
  final double blur;
  final Shake shake;

  /// Largest move; the picture is enlarged by twice this to hide edges.
  final double shakeAmount;
  final double shakeHz;
  final Mirror mirror;

  /// Block size.
  final double pixel;

  /// Red moves right and blue left by this much.
  final double rgbSplit;
  final ColorMatrix? color;

  /// Levels per channel; 0 is off.
  final int posterize;

  /// Hue turns per second.
  final double hueSpin;

  /// Brightness swing in 0–1 units: [brightnessAt].
  final double flicker;

  /// Brightness added in flashes, in 0–1 units.
  final double strobe;
  final double strobeHz;

  /// FFmpeg `noise` strength, 0–100.
  final int grain;

  /// FFmpeg `vignette` angle.
  final double vignette;

  /// Line spacing as a share of the frame height; 0 is off.
  final double scanlines;

  /// How much the lines darken, 0–1.
  final double scanlineDark;

  /// Scratch opacity; 0 is off.
  final double scratch;
  final EffectOverlay overlay;

  /// This recipe at strength [k] (0–1).
  EffectSpec at(double k) => EffectSpec(
    blur: blur * k,
    shake: shake,
    shakeAmount: shakeAmount * k,
    shakeHz: shakeHz,
    mirror: k > 0 ? mirror : Mirror.none,
    pixel: pixel * k,
    rgbSplit: rgbSplit * k,
    color: color?.withIntensity(k),
    // Fewer levels as the strength grows: 32 is close to none.
    posterize: posterize == 0 || k <= 0
        ? 0
        : (32 - (32 - posterize) * k).round(),
    hueSpin: hueSpin * k,
    flicker: flicker * k,
    strobe: strobe * k,
    strobeHz: strobeHz,
    grain: (grain * k).round(),
    vignette: vignette * k,
    scanlines: scanlines,
    scanlineDark: scanlineDark * k,
    scratch: scratch * k,
    overlay: overlay,
  );
}

/// Brightness shift at [t]: two sine waves of flicker plus strobe flashes
/// that light the first [strobeDuty] of each strobe period.
const flickerHz1 = 7.3, flickerHz2 = 13.7;
const flickerW1 = 0.6, flickerW2 = 0.4;
const strobeDuty = 0.2;

/// Shake offsets, −1 to 1 per axis, at [t].
///
/// Smooth: sx = 0.6 sin(2π f t) + 0.4 sin(2π 1.7 f t + 1.3),
///         sy = 0.6 sin(2π 1.3 f t + 0.7) + 0.4 sin(2π 2.1 f t + 2.1).
/// Jitter: step n = floor(f t); moved when fract(n × [chanceStep]) < 0.45,
///         sx = 2 fract(n × [placeStep]) − 1, sy = fract(n × 0.4142136) − 0.5.
///
/// The picture is scaled by z = 1 + 2a (a = shakeAmount) and the frame
/// cut from it at ((z − 1)/2 + a s) of its size, per axis.
const jitterChance = 0.45;
const jitterYStep = 0.4142136;

/// Old film's scratch: a thin light line that can move [scratchHz] times
/// a second; step n shows it when fract(n × [chanceStep]) is under
/// [scratchChance], at x = fract(n × [placeStep]) of the width. Plain
/// multiples keep float32 (shader) and double (FFmpeg) in step.
const scratchHz = 12;
const scratchChance = 0.35;
const chanceStep = 0.7548777, placeStep = 0.618034;

enum VisualEffect {
  // Retro.
  oldFilm(EffectCategory.retro),
  bwFilm(EffectCategory.retro),
  film8mm(EffectCategory.retro),
  vhs(EffectCategory.retro),
  retroTv(EffectCategory.retro),
  noir(EffectCategory.retro),
  instant(EffectCategory.retro),
  // Glitch.
  rgbSplit(EffectCategory.glitch),
  glitch(EffectCategory.glitch),
  shake(EffectCategory.glitch),
  earthquake(EffectCategory.glitch),
  pixelate(EffectCategory.glitch),
  eightBit(EffectCategory.glitch),
  // Stylize.
  invert(EffectCategory.stylize),
  popArt(EffectCategory.stylize),
  mirror(EffectCategory.stylize),
  mirrorVertical(EffectCategory.stylize),
  kaleidoscope(EffectCategory.stylize),
  cyberpunk(EffectCategory.stylize),
  nightVision(EffectCategory.stylize),
  disco(EffectCategory.stylize),
  strobe(EffectCategory.stylize),
  dreamy(EffectCategory.stylize),
  // Particles and light.
  snow(EffectCategory.particles),
  rain(EffectCategory.particles),
  fireflies(EffectCategory.particles),
  bubbles(EffectCategory.particles),
  hearts(EffectCategory.particles),
  confetti(EffectCategory.particles),
  lightLeak(EffectCategory.particles);

  const VisualEffect(this.category);

  final EffectCategory category;

  EffectSpec get spec => switch (this) {
    oldFilm => EffectSpec(
      color: ColorMatrix.chain([
        ColorMatrix.sepia.withIntensity(0.75),
        ColorMatrix.contrast(0.9),
      ]),
      flicker: 0.05,
      grain: 28,
      vignette: 0.7,
      scratch: 0.35,
    ),
    bwFilm => EffectSpec(
      color: ColorMatrix.chain([
        ColorMatrix.saturation(0),
        ColorMatrix.contrast(1.15),
      ]),
      flicker: 0.06,
      grain: 32,
      vignette: 0.6,
      scratch: 0.4,
    ),
    film8mm => EffectSpec(
      blur: 0.0015,
      color: ColorMatrix.chain([
        ColorMatrix.channels(1.1, 1.0, 0.8, r: 10),
        ColorMatrix.contrast(0.95),
        ColorMatrix.saturation(0.85),
      ]),
      flicker: 0.08,
      grain: 35,
      vignette: 0.95,
      shake: Shake.smooth,
      shakeAmount: 0.003,
      shakeHz: 2,
    ),
    vhs => EffectSpec(
      shake: Shake.jitter,
      shakeAmount: 0.004,
      shakeHz: 8,
      rgbSplit: 0.006,
      color: ColorMatrix.chain([
        ColorMatrix.saturation(1.25),
        ColorMatrix.channels(0.95, 1.0, 1.08),
      ]),
      grain: 20,
      scanlines: 0.006,
      scanlineDark: 0.25,
    ),
    retroTv => EffectSpec(
      blur: 0.001,
      color: ColorMatrix.chain([
        ColorMatrix.contrast(1.1),
        ColorMatrix.saturation(0.8),
      ]),
      flicker: 0.04,
      vignette: 0.8,
      scanlines: 0.005,
      scanlineDark: 0.4,
    ),
    noir => EffectSpec(
      color: ColorMatrix.chain([
        ColorMatrix.saturation(0),
        ColorMatrix.contrast(1.5),
        ColorMatrix.brightness(-10),
      ]),
      grain: 15,
      vignette: 0.9,
    ),
    instant => EffectSpec(
      color: ColorMatrix.chain([
        ColorMatrix.contrast(0.85),
        ColorMatrix.brightness(15),
        ColorMatrix.channels(1.05, 1.0, 0.9),
        ColorMatrix.saturation(0.9),
      ]),
      vignette: 0.35,
    ),
    rgbSplit => const EffectSpec(rgbSplit: 0.012),
    glitch => const EffectSpec(
      shake: Shake.jitter,
      shakeAmount: 0.02,
      shakeHz: 10,
      rgbSplit: 0.01,
      scanlines: 0.004,
      scanlineDark: 0.15,
    ),
    shake => const EffectSpec(
      shake: Shake.smooth,
      shakeAmount: 0.015,
      shakeHz: 3,
    ),
    earthquake => const EffectSpec(
      shake: Shake.smooth,
      shakeAmount: 0.035,
      shakeHz: 9,
    ),
    pixelate => const EffectSpec(pixel: 0.025),
    eightBit => EffectSpec(
      pixel: 0.012,
      posterize: 4,
      color: ColorMatrix.saturation(1.3),
    ),
    invert => const EffectSpec(
      color: ColorMatrix([
        -1, 0, 0, 0, 255, //
        0, -1, 0, 0, 255,
        0, 0, -1, 0, 255,
        0, 0, 0, 1, 0,
      ]),
    ),
    popArt => EffectSpec(
      posterize: 3,
      color: ColorMatrix.chain([
        ColorMatrix.saturation(1.6),
        ColorMatrix.contrast(1.2),
      ]),
    ),
    mirror => const EffectSpec(mirror: Mirror.horizontal),
    mirrorVertical => const EffectSpec(mirror: Mirror.vertical),
    kaleidoscope => const EffectSpec(mirror: Mirror.quad),
    cyberpunk => EffectSpec(
      color: ColorMatrix.chain([
        duotone((40, 0, 90), (0, 235, 255)),
        ColorMatrix.contrast(1.1),
      ]),
    ),
    nightVision => EffectSpec(
      color: ColorMatrix.chain([
        duotone((0, 20, 0), (140, 255, 120)),
        ColorMatrix.contrast(1.2),
      ]),
      grain: 30,
      vignette: 0.8,
      scanlines: 0.004,
      scanlineDark: 0.2,
    ),
    disco => EffectSpec(hueSpin: 1, color: ColorMatrix.saturation(1.3)),
    strobe => const EffectSpec(strobe: 0.35, strobeHz: 4),
    dreamy => EffectSpec(
      blur: 0.006,
      color: ColorMatrix.chain([
        ColorMatrix.brightness(20),
        ColorMatrix.contrast(0.85),
        ColorMatrix.saturation(0.8),
      ]),
    ),
    snow => EffectSpec(
      color: ColorMatrix.channels(0.96, 1.0, 1.05),
      overlay: EffectOverlay.snow,
    ),
    rain => EffectSpec(
      color: ColorMatrix.chain([
        ColorMatrix.channels(0.95, 1.0, 1.05),
        ColorMatrix.brightness(-12),
      ]),
      overlay: EffectOverlay.rain,
    ),
    fireflies => EffectSpec(
      color: ColorMatrix.brightness(-15),
      overlay: EffectOverlay.fireflies,
    ),
    bubbles => const EffectSpec(overlay: EffectOverlay.bubbles),
    hearts => const EffectSpec(overlay: EffectOverlay.hearts),
    confetti => const EffectSpec(overlay: EffectOverlay.confetti),
    lightLeak => const EffectSpec(overlay: EffectOverlay.lightLeak),
  };
}

/// Maps brightness to a blend from [dark] (black) to [light] (white).
ColorMatrix duotone((int, int, int) dark, (int, int, int) light) {
  const lr = 0.2126, lg = 0.7152, lb = 0.0722;
  final (r0, g0, b0) = dark;
  final (r1, g1, b1) = light;
  List<double> row(int c0, int c1) {
    final d = (c1 - c0) / 255;
    return [lr * d, lg * d, lb * d, 0, c0.toDouble()];
  }

  return ColorMatrix([
    ...row(r0, r1),
    ...row(g0, g1),
    ...row(b0, b1),
    0,
    0,
    0,
    1,
    0,
  ]);
}
