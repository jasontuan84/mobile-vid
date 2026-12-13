import 'dart:ui' as ui;

import '../../domain/visual_effect.dart';

/// The preview's visual effects: one GPU shader (shaders/visual_effect.frag)
/// run over the picture of every channel below the effect's, after a blur
/// when the effect has one.
///
/// Needs Impeller. Without it the preview shows no pixel effect, while the
/// export still draws it.
abstract final class VisualEffectShaders {
  static ui.FragmentProgram? _program;
  static Future<void>? _loading;

  static const asset = 'shaders/visual_effect.frag';

  static Future<void> load() => _loading ??= () async {
    try {
      _program = await ui.FragmentProgram.fromAsset(asset);
    } on Object {
      // Effects show only in the export.
    }
  }();

  /// Whether [spec] changes pixels, so the shader must run.
  static bool needsShader(EffectSpec spec) =>
      spec.shake != Shake.none ||
      spec.mirror != Mirror.none ||
      spec.pixel > 0 ||
      spec.rgbSplit > 0 ||
      spec.color != null ||
      spec.posterize > 0 ||
      spec.hueSpin > 0 ||
      spec.flicker > 0 ||
      spec.strobe > 0 ||
      spec.grain > 0 ||
      spec.vignette > 0 ||
      spec.scanlineDark > 0 ||
      spec.scratch > 0;

  /// The filter for [spec] (already at its strength) at [seconds] into
  /// the effect, over a frame [frameWidth] wide; null when it changes
  /// nothing or the shader cannot run here.
  static ui.ImageFilter? filterFor(
    EffectSpec spec,
    double seconds,
    double frameWidth,
  ) {
    final blur = spec.blur * frameWidth;
    final ui.ImageFilter? blurFilter = blur > 0.05
        ? ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur)
        : null;
    final program = _program;
    if (program == null ||
        !ui.ImageFilter.isShaderFilterSupported ||
        !needsShader(spec)) {
      return blurFilter;
    }
    final shader = program.fragmentShader();
    setUniforms(shader, spec, seconds);
    final pixels = ui.ImageFilter.shader(shader);
    return blurFilter == null
        ? pixels
        : ui.ImageFilter.compose(outer: pixels, inner: blurFilter);
  }

  /// A shader for drawing by hand: tests bind the picture to sampler 0.
  static ui.FragmentShader? shaderFor(
    EffectSpec spec,
    double seconds,
    ui.Size size,
  ) {
    final program = _program;
    if (program == null) return null;
    final shader = program.fragmentShader()
      ..setFloat(0, size.width)
      ..setFloat(1, size.height);
    setUniforms(shader, spec, seconds);
    return shader;
  }

  /// Sets every uniform after the size, in the order the shader declares.
  static void setUniforms(
    ui.FragmentShader shader,
    EffectSpec spec,
    double seconds,
  ) {
    final m = spec.color?.values;
    final values = <double>[
      seconds,
      // Rows r, g, b: three coefficients, then the offset in 0–1 units
      // with the alpha column on an opaque pixel.
      for (final row in [0, 5, 10]) ...[
        m == null ? (row == 0 ? 1 : 0) : m[row],
        m == null ? (row == 5 ? 1 : 0) : m[row + 1],
        m == null ? (row == 10 ? 1 : 0) : m[row + 2],
        m == null ? 0 : m[row + 3] + m[row + 4] / 255,
      ],
      spec.shake.index.toDouble(),
      spec.shakeAmount,
      spec.shakeHz,
      0,
      spec.mirror.index.toDouble(),
      spec.pixel,
      spec.rgbSplit,
      spec.posterize.toDouble(),
      spec.flicker,
      spec.strobe,
      spec.strobeHz,
      spec.hueSpin,
      spec.grain.toDouble(),
      spec.vignette,
      spec.scanlines,
      spec.scanlineDark,
      spec.scratch,
    ];
    for (var i = 0; i < values.length; i++) {
      shader.setFloat(2 + i, values[i]);
    }
  }
}
