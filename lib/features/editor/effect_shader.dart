import 'dart:ui' as ui;

import '../../domain/visual_effect.dart';

/// The preview's visual effects: one GPU shader per effect, run over the
/// picture of every channel below the effect's.
///
/// Needs Impeller. Without it the preview shows no effect, while the
/// export still draws it.
abstract final class VisualEffectShaders {
  static final _programs = <VisualEffect, ui.FragmentProgram>{};
  static Future<void>? _loading;

  static Future<void> load() => _loading ??= () async {
    if (!ui.ImageFilter.isShaderFilterSupported) return;
    for (final e in VisualEffect.values) {
      try {
        _programs[e] = await ui.FragmentProgram.fromAsset(e.shaderAsset);
      } on Object {
        // This effect shows only in the export.
      }
    }
  }();

  /// The filter for [effect] at strength [intensity] and timeline time
  /// [seconds], or null until its shader is loaded.
  static ui.ImageFilter? filterFor(
    VisualEffect effect,
    double intensity,
    double seconds,
  ) {
    final program = _programs[effect];
    if (program == null) return null;
    final shader = program.fragmentShader()
      // 0 and 1 are the size, which the engine sets.
      ..setFloat(2, seconds)
      ..setFloat(3, intensity.clamp(0, 1));
    return ui.ImageFilter.shader(shader);
  }
}
