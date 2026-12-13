import 'dart:ui' as ui;

import '../../domain/presets.dart';

/// The preview's mask for transitions that only choose, pixel by pixel,
/// between the two clips (shaders/transition_mask.frag).
abstract final class TransitionMask {
  static ui.FragmentProgram? _program;
  static Future<void>? _loading;

  static Future<void> load() => _loading ??= () async {
    try {
      _program = await ui.FragmentProgram.fromAsset(
        'shaders/transition_mask.frag',
      );
    } on Object {
      _program = null;
    }
  }();

  /// The shader's number for [type], or null when [type] is not a mask.
  static int? id(TransitionType type) => switch (type) {
    TransitionType.circle => 0,
    TransitionType.circleClose => 1,
    TransitionType.wipeRight => 2,
    TransitionType.wipeUp => 3,
    TransitionType.wipeDown => 4,
    TransitionType.smoothLeft => 5,
    TransitionType.smoothRight => 6,
    TransitionType.smoothUp => 7,
    TransitionType.smoothDown => 8,
    TransitionType.radial => 9,
    TransitionType.diagonal => 10,
    TransitionType.slices => 11,
    TransitionType.bars => 12,
    TransitionType.openHorizontal => 13,
    TransitionType.openVertical => 14,
    _ => null,
  };

  /// The mask at [progress] 0–1 over [size]: opaque where the outgoing
  /// clip shows. Null until the shader is loaded or for other types.
  static ui.Shader? shader(TransitionType type, double progress, ui.Size size) {
    final program = _program, n = id(type);
    if (program == null || n == null) return null;
    return program.fragmentShader()
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, n.toDouble())
      ..setFloat(3, 1 - progress.clamp(0, 1));
  }
}
