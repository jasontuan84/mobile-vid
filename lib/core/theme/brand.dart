import 'package:material_ui/material_ui.dart';

/// Brand colors, taken from the app icon.
///
/// The accents (coral, teal, yellow, lavender) and the clip fills read on
/// both light and dark, so they are constants. The neutrals behind and
/// around them follow the app's light or dark mode: read them with
/// [Brand.of].
abstract final class Brand {
  static const coral = Color(0xFFF07A68);
  static const onCoral = Color(0xFF2A0F0B);
  static const teal = Color(0xFF45C2AC);
  static const yellow = Color(0xFFF5C542);
  static const lavender = Color(0xFFB4A6F7);
  static const sky = Color(0xFF7DB8F2);

  /// The cover channel, set apart from the timed channels.
  static const cover = Color(0xFFF2A7C3);

  /// Clip fills on the timeline, by channel kind. Dark enough for white
  /// labels in either mode.
  static const videoClip = Color(0xFF8E3E33);
  static const imageClip = Color(0xFF7A5E17);
  static const audioClip = Color(0xFF1F6B5D);
  static const textClip = Color(0xFF4C3F8F);
  static const effectClip = Color(0xFF2E5A87);

  /// The neutrals for the current light or dark mode.
  static BrandPalette of(BuildContext context) =>
      Theme.of(context).extension<BrandPalette>() ??
      (Theme.of(context).brightness == Brightness.dark
          ? BrandPalette.dark
          : BrandPalette.light);

  /// The theme of the editor and media pages, in the app's current light
  /// or dark mode, as set in Settings.
  static ThemeData editorTheme(BuildContext context) =>
      themeFor(Theme.of(context).brightness);

  static ThemeData themeFor(Brightness brightness) {
    final p = brightness == Brightness.dark
        ? BrandPalette.dark
        : BrandPalette.light;
    final scheme =
        ColorScheme.fromSeed(seedColor: coral, brightness: brightness).copyWith(
          primary: coral,
          onPrimary: onCoral,
          secondary: teal,
          onSecondary: const Color(0xFF06231D),
          tertiary: yellow,
          surface: p.background,
          onSurface: p.text,
          onSurfaceVariant: p.textMuted,
          surfaceContainerLowest: p.timeline,
          surfaceContainerLow: p.surface,
          surfaceContainer: p.surface,
          surfaceContainerHigh: p.surfaceHigh,
          surfaceContainerHighest: p.surfaceHighest,
          outline: p.outlineStrong,
          outlineVariant: p.outline,
        );
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: p.background,
      extensions: [p],
      sliderTheme: SliderThemeData(
        activeTrackColor: coral,
        thumbColor: brightness == Brightness.dark ? Colors.white : coral,
        inactiveTrackColor: p.outlineStrong,
      ),
    );
  }
}

/// Backgrounds, lines and text of the editor and media pages, for light or
/// dark mode.
@immutable
class BrandPalette extends ThemeExtension<BrandPalette> {
  const BrandPalette({
    required this.background,
    required this.timeline,
    required this.surface,
    required this.surfaceHigh,
    required this.surfaceHighest,
    required this.outline,
    required this.outlineStrong,
    required this.text,
    required this.textMuted,
    required this.tint,
    required this.stage,
  });

  /// Page background.
  final Color background;

  /// Behind the timeline's channels, a step away from the page.
  final Color timeline;

  /// Sheets, cards and panels, then raised parts on them.
  final Color surface;
  final Color surfaceHigh;
  final Color surfaceHighest;

  /// Dividers, then borders and inactive tracks.
  final Color outline;
  final Color outlineStrong;

  final Color text;
  final Color textMuted;

  /// The icon's navy, or its light counterpart: for gradients and
  /// highlights that carry the brand.
  final Color tint;

  /// Around the video frame in the editor's preview.
  final Color stage;

  static const dark = BrandPalette(
    background: Color(0xFF0F1222),
    timeline: Color(0xFF0B0E1B),
    surface: Color(0xFF171B30),
    surfaceHigh: Color(0xFF20253F),
    surfaceHighest: Color(0xFF2B3152),
    outline: Color(0xFF2E3454),
    outlineStrong: Color(0xFF3A4166),
    text: Color(0xFFECEEF7),
    textMuted: Color(0xFFA3A9C7),
    tint: Color(0xFF1E234D),
    stage: Color(0xFF05060D),
  );

  static const light = BrandPalette(
    background: Color(0xFFF6F7FB),
    timeline: Color(0xFFECEEF5),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFEEF0F7),
    surfaceHighest: Color(0xFFE1E4F0),
    outline: Color(0xFFDDE0EB),
    outlineStrong: Color(0xFFC2C7D9),
    text: Color(0xFF171B30),
    textMuted: Color(0xFF5B6180),
    tint: Color(0xFFDDE2FA),
    stage: Color(0xFFDCDFEA),
  );

  @override
  BrandPalette copyWith({
    Color? background,
    Color? timeline,
    Color? surface,
    Color? surfaceHigh,
    Color? surfaceHighest,
    Color? outline,
    Color? outlineStrong,
    Color? text,
    Color? textMuted,
    Color? tint,
    Color? stage,
  }) => BrandPalette(
    background: background ?? this.background,
    timeline: timeline ?? this.timeline,
    surface: surface ?? this.surface,
    surfaceHigh: surfaceHigh ?? this.surfaceHigh,
    surfaceHighest: surfaceHighest ?? this.surfaceHighest,
    outline: outline ?? this.outline,
    outlineStrong: outlineStrong ?? this.outlineStrong,
    text: text ?? this.text,
    textMuted: textMuted ?? this.textMuted,
    tint: tint ?? this.tint,
    stage: stage ?? this.stage,
  );

  @override
  BrandPalette lerp(BrandPalette? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return BrandPalette(
      background: l(background, other.background),
      timeline: l(timeline, other.timeline),
      surface: l(surface, other.surface),
      surfaceHigh: l(surfaceHigh, other.surfaceHigh),
      surfaceHighest: l(surfaceHighest, other.surfaceHighest),
      outline: l(outline, other.outline),
      outlineStrong: l(outlineStrong, other.outlineStrong),
      text: l(text, other.text),
      textMuted: l(textMuted, other.textMuted),
      tint: l(tint, other.tint),
      stage: l(stage, other.stage),
    );
  }
}
