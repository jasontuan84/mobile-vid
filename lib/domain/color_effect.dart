/// Color effects as 4×5 color matrices, the format of Flutter's
/// `ColorFilter.matrix`. The same matrix drives the preview and the export,
/// so an exported video looks like the preview.
library;

/// A 4×5 color matrix in row-major order: for each of R, G, B, A the
/// coefficients of R, G, B, A and an offset in 0–255 units.
class ColorMatrix {
  const ColorMatrix(this.values);

  final List<double> values;

  static const identity = ColorMatrix([
    1, 0, 0, 0, 0, //
    0, 1, 0, 0, 0,
    0, 0, 1, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  static ColorMatrix saturation(double s) {
    const lr = 0.2126, lg = 0.7152, lb = 0.0722;
    final i = 1 - s;
    return ColorMatrix([
      lr * i + s, lg * i, lb * i, 0, 0, //
      lr * i, lg * i + s, lb * i, 0, 0,
      lr * i, lg * i, lb * i + s, 0, 0,
      0, 0, 0, 1, 0,
    ]);
  }

  static ColorMatrix contrast(double c) {
    final o = 128 * (1 - c);
    return ColorMatrix([
      c, 0, 0, 0, o, //
      0, c, 0, 0, o,
      0, 0, c, 0, o,
      0, 0, 0, 1, 0,
    ]);
  }

  static ColorMatrix brightness(double offset) =>
      channels(1, 1, 1, r: offset, g: offset, b: offset);

  /// Scales each channel and adds an offset to it.
  static ColorMatrix channels(
    double rs,
    double gs,
    double bs, {
    double r = 0,
    double g = 0,
    double b = 0,
  }) => ColorMatrix([
    rs, 0, 0, 0, r, //
    0, gs, 0, 0, g,
    0, 0, bs, 0, b,
    0, 0, 0, 1, 0,
  ]);

  static const sepia = ColorMatrix([
    0.393, 0.769, 0.189, 0, 0, //
    0.349, 0.686, 0.168, 0, 0,
    0.272, 0.534, 0.131, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  /// The matrix that applies [first], then this one.
  ColorMatrix after(ColorMatrix first) {
    final a = values, b = first.values;
    final out = List<double>.filled(20, 0);
    for (var row = 0; row < 4; row++) {
      for (var col = 0; col < 5; col++) {
        var sum = col == 4 ? a[row * 5 + 4] : 0.0;
        for (var k = 0; k < 4; k++) {
          sum += a[row * 5 + k] * b[k * 5 + col];
        }
        out[row * 5 + col] = sum;
      }
    }
    return ColorMatrix(out);
  }

  /// Applies matrices left to right: `chain([a, b])` applies a, then b.
  static ColorMatrix chain(List<ColorMatrix> steps) =>
      steps.fold(identity, (acc, m) => m.after(acc));

  /// Linear blend from identity (t = 0) to this matrix (t = 1).
  ColorMatrix withIntensity(double t) => ColorMatrix([
    for (var i = 0; i < 20; i++)
      identity.values[i] + (values[i] - identity.values[i]) * t,
  ]);

  /// Applies the matrix to one 0–255 RGB color. Used by tests.
  List<double> apply(double r, double g, double b) => [
    for (var row = 0; row < 3; row++)
      (values[row * 5] * r +
              values[row * 5 + 1] * g +
              values[row * 5 + 2] * b +
              values[row * 5 + 3] * 255 +
              values[row * 5 + 4])
          .clamp(0, 255)
          .toDouble(),
  ];
}

enum ColorEffect {
  none('None'),
  vivid('Vivid'),
  warm('Warm'),
  cool('Cool'),
  mono('Mono'),
  noir('Noir'),
  vintage('Vintage'),
  film('Film'),
  fade('Fade'),
  cinematic('Cinematic'),
  dreamy('Dreamy'),
  bright('Bright'),
  moody('Moody'),
  matte('Matte'),
  tealOrange('Teal & Orange'),
  golden('Golden'),
  rose('Rose'),
  lavender('Lavender'),
  mint('Mint'),
  ocean('Ocean'),
  sunset('Sunset'),
  forest('Forest'),
  desert('Desert'),
  frost('Frost'),
  silver('Silver'),
  sepia('Sepia'),
  crossProcess('Cross'),
  retro80s('Retro 80s'),
  pastel('Pastel'),
  punch('Punch'),
  analog('Analog');

  const ColorEffect(this.label);

  final String label;

  ColorMatrix get matrix => switch (this) {
    none => ColorMatrix.identity,
    vivid => ColorMatrix.chain([
      ColorMatrix.saturation(1.45),
      ColorMatrix.contrast(1.12),
    ]),
    warm => ColorMatrix.chain([
      ColorMatrix.channels(1.08, 1.0, 0.86, r: 8),
      ColorMatrix.saturation(1.1),
    ]),
    cool => ColorMatrix.chain([ColorMatrix.channels(0.9, 1.0, 1.1, b: 8)]),
    mono => ColorMatrix.saturation(0),
    noir => ColorMatrix.chain([
      ColorMatrix.saturation(0),
      ColorMatrix.contrast(1.5),
      ColorMatrix.brightness(-10),
    ]),
    vintage => ColorMatrix.chain([
      ColorMatrix.sepia.withIntensity(0.6),
      ColorMatrix.contrast(0.9),
      ColorMatrix.brightness(10),
    ]),
    film => ColorMatrix.chain([
      ColorMatrix.saturation(0.8),
      ColorMatrix.channels(0.95, 1.02, 0.95, r: 6, g: 10, b: 4),
      ColorMatrix.contrast(0.95),
    ]),
    fade => ColorMatrix.chain([
      ColorMatrix.contrast(0.78),
      ColorMatrix.brightness(18),
      ColorMatrix.saturation(0.85),
    ]),
    cinematic => ColorMatrix.chain([
      const ColorMatrix([
        1.12, 0, -0.05, 0, -6, //
        0, 1.02, 0, 0, 0,
        -0.08, 0.05, 1.08, 0, 10,
        0, 0, 0, 1, 0,
      ]),
      ColorMatrix.contrast(1.12),
      ColorMatrix.saturation(1.1),
    ]),
    dreamy => ColorMatrix.chain([
      ColorMatrix.brightness(20),
      ColorMatrix.saturation(0.75),
      ColorMatrix.contrast(0.85),
      ColorMatrix.channels(1, 1, 1, r: 6, b: 8),
    ]),
    bright => ColorMatrix.chain([
      ColorMatrix.brightness(22),
      ColorMatrix.contrast(1.05),
      ColorMatrix.saturation(1.1),
    ]),
    moody => ColorMatrix.chain([
      ColorMatrix.saturation(0.7),
      ColorMatrix.contrast(1.2),
      ColorMatrix.brightness(-18),
      ColorMatrix.channels(0.95, 1, 1.05),
    ]),
    matte => ColorMatrix.chain([
      ColorMatrix.contrast(0.8),
      ColorMatrix.brightness(12),
      ColorMatrix.saturation(0.9),
    ]),
    tealOrange => ColorMatrix.chain([
      const ColorMatrix([
        1.15, 0.05, -0.15, 0, 0, //
        -0.02, 1.02, 0, 0, 0,
        -0.15, 0.1, 1.12, 0, 6,
        0, 0, 0, 1, 0,
      ]),
      ColorMatrix.contrast(1.1),
    ]),
    golden => ColorMatrix.chain([
      ColorMatrix.channels(1.12, 1.04, 0.8, r: 12, g: 6),
      ColorMatrix.saturation(1.15),
    ]),
    rose => ColorMatrix.chain([
      ColorMatrix.channels(1.08, 0.94, 1.0, r: 14, b: 8),
      ColorMatrix.saturation(0.95),
    ]),
    lavender => ColorMatrix.chain([
      ColorMatrix.saturation(0.75),
      ColorMatrix.channels(1.02, 0.92, 1.1, r: 6, b: 16),
    ]),
    mint => ColorMatrix.chain([
      ColorMatrix.saturation(0.85),
      ColorMatrix.channels(0.92, 1.06, 1.0, g: 12, b: 6),
      ColorMatrix.brightness(6),
    ]),
    ocean => ColorMatrix.chain([
      ColorMatrix.channels(0.8, 1.0, 1.15, g: 4, b: 14),
      ColorMatrix.contrast(1.05),
    ]),
    sunset => ColorMatrix.chain([
      ColorMatrix.channels(1.18, 0.95, 0.78, r: 16),
      ColorMatrix.saturation(1.2),
      ColorMatrix.contrast(1.05),
    ]),
    forest => ColorMatrix.chain([
      ColorMatrix.channels(0.9, 1.1, 0.88, g: 6),
      ColorMatrix.saturation(1.1),
      ColorMatrix.contrast(1.05),
    ]),
    desert => ColorMatrix.chain([
      ColorMatrix.sepia.withIntensity(0.35),
      ColorMatrix.channels(1.08, 1.0, 0.9, r: 10),
      ColorMatrix.contrast(1.05),
    ]),
    frost => ColorMatrix.chain([
      ColorMatrix.saturation(0.6),
      ColorMatrix.channels(0.9, 1.0, 1.12, b: 16),
      ColorMatrix.brightness(10),
    ]),
    silver => ColorMatrix.chain([
      ColorMatrix.saturation(0),
      ColorMatrix.channels(0.96, 1.0, 1.06),
      ColorMatrix.contrast(1.15),
      ColorMatrix.brightness(8),
    ]),
    sepia => ColorMatrix.sepia,
    crossProcess => ColorMatrix.chain([
      const ColorMatrix([
        1.1, 0, 0, 0, -10, //
        0, 1.15, 0, 0, 0,
        0, 0, 0.75, 0, 30,
        0, 0, 0, 1, 0,
      ]),
      ColorMatrix.contrast(1.15),
      ColorMatrix.saturation(1.2),
    ]),
    retro80s => ColorMatrix.chain([
      ColorMatrix.channels(1.1, 0.9, 1.12, r: 14, b: 18),
      ColorMatrix.contrast(1.1),
      ColorMatrix.saturation(1.25),
    ]),
    pastel => ColorMatrix.chain([
      ColorMatrix.saturation(0.65),
      ColorMatrix.contrast(0.75),
      ColorMatrix.brightness(28),
    ]),
    punch => ColorMatrix.chain([
      ColorMatrix.saturation(1.7),
      ColorMatrix.contrast(1.25),
    ]),
    analog => ColorMatrix.chain([
      ColorMatrix.sepia.withIntensity(0.25),
      ColorMatrix.contrast(0.88),
      ColorMatrix.channels(1.0, 1.02, 0.94, g: 8, b: 14),
      ColorMatrix.saturation(0.9),
    ]),
  };

  ColorMatrix matrixAt(double intensity) => matrix.withIntensity(intensity);
}
