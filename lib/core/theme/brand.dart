import 'package:material_ui/material_ui.dart';

/// Brand colors, taken from the app icon. The editor is always dark, as
/// video editors are, so colors in the video stay true.
abstract final class Brand {
  static const navy = Color(0xFF1E234D);
  static const background = Color(0xFF0F1222);
  static const timeline = Color(0xFF0B0E1B);
  static const surface = Color(0xFF171B30);
  static const surfaceHigh = Color(0xFF20253F);
  static const surfaceHighest = Color(0xFF2B3152);
  static const outline = Color(0xFF2E3454);
  static const outlineStrong = Color(0xFF3A4166);
  static const coral = Color(0xFFF07A68);
  static const onCoral = Color(0xFF2A0F0B);
  static const teal = Color(0xFF45C2AC);
  static const yellow = Color(0xFFF5C542);
  static const lavender = Color(0xFFB4A6F7);
  static const text = Color(0xFFECEEF7);
  static const textMuted = Color(0xFFA3A9C7);

  /// The cover channel, set apart from the timed channels.
  static const cover = Color(0xFFF2A7C3);

  /// Clip fills on the timeline, by channel kind.
  static const videoClip = Color(0xFF8E3E33);
  static const imageClip = Color(0xFF7A5E17);
  static const audioClip = Color(0xFF1F6B5D);
  static const textClip = Color(0xFF4C3F8F);

  static ThemeData editorTheme() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: coral,
          brightness: Brightness.dark,
        ).copyWith(
          primary: coral,
          onPrimary: onCoral,
          secondary: teal,
          onSecondary: const Color(0xFF06231D),
          tertiary: yellow,
          surface: background,
          onSurface: text,
          onSurfaceVariant: textMuted,
          surfaceContainerLowest: timeline,
          surfaceContainerLow: surface,
          surfaceContainer: surface,
          surfaceContainerHigh: surfaceHigh,
          surfaceContainerHighest: surfaceHighest,
          outline: outlineStrong,
          outlineVariant: outline,
        );
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      sliderTheme: const SliderThemeData(
        activeTrackColor: coral,
        thumbColor: Colors.white,
        inactiveTrackColor: outlineStrong,
      ),
    );
  }
}
