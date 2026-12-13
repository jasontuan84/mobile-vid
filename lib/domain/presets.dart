/// Fixed choices a project can make: aspect ratio, fit mode, transitions.
library;

/// Common aspect ratios, with the platforms they suit.
enum AspectPreset {
  portrait9x16(9, 16, 'TikTok · Reels'),
  landscape16x9(16, 9, 'YouTube'),
  square1x1(1, 1, 'Square'),
  portrait4x5(4, 5, 'Instagram'),
  classic4x3(4, 3, 'Classic'),
  cinema21x9(21, 9, 'Cinema');

  const AspectPreset(this.width, this.height, this.platforms);

  final int width;
  final int height;
  final String platforms;

  String get label => '$width:$height';
  double get ratio => width / height;

  /// The output frame size for a resolution given by its short side
  /// (720 or 1080), rounded to even numbers as H.264 requires.
  ({int width, int height}) frameSize(int shortSide) {
    int even(double v) => (v / 2).round() * 2;
    if (width >= height) {
      return (width: even(shortSide * ratio), height: shortSide);
    }
    return (width: shortSide, height: even(shortSide / ratio));
  }

  /// The preset closest to a media's own width and height.
  static AspectPreset closestTo(int mediaWidth, int mediaHeight) {
    final r = mediaWidth / mediaHeight;
    return AspectPreset.values.reduce(
      (a, b) => (a.ratio - r).abs() <= (b.ratio - r).abs() ? a : b,
    );
  }
}

/// How media whose shape differs from the project frame is placed.
enum FitMode { fit, fill, blur }

/// Export resolution, named by the frame's short side.
enum ExportResolution {
  p720(720, 5000),
  p1080(1080, 8000);

  const ExportResolution(this.shortSide, this.videoKbps);

  final int shortSide;

  /// Target video bitrate.
  final int videoKbps;

  String get label => '${shortSide}p';
}

/// Transitions between two adjacent clips on the same channel. [xfade] is
/// the matching FFmpeg xfade transition used on export.
enum TransitionType {
  fade('Fade', 'fade'),
  dipBlack('Dip black', 'fadeblack'),
  dipWhite('Dip white', 'fadewhite'),
  slideLeft('Slide left', 'slideleft'),
  slideRight('Slide right', 'slideright'),
  pushUp('Push up', 'slideup'),
  wipe('Wipe', 'wipeleft'),
  zoomIn('Zoom in', 'zoomin'),
  blur('Blur', 'hblur'),
  circle('Circle', 'circleopen'),
  wipeRight('Wipe right', 'wiperight'),
  wipeUp('Wipe up', 'wipeup'),
  wipeDown('Wipe down', 'wipedown'),
  slideDown('Slide down', 'slidedown'),
  smoothLeft('Soft left', 'smoothleft'),
  smoothRight('Soft right', 'smoothright'),
  smoothUp('Soft up', 'smoothup'),
  smoothDown('Soft down', 'smoothdown'),
  circleClose('Iris', 'circleclose'),
  rectCrop('Box', 'rectcrop'),
  circleCrop('Spot', 'circlecrop'),
  radial('Clock', 'radial'),
  diagonal('Diagonal', 'diagbr'),
  slices('Blinds', 'hlslice'),
  bars('Bars', 'vdslice'),
  openHorizontal('Open', 'horzopen'),
  openVertical('Split', 'vertopen'),
  squeezeH('Squeeze', 'squeezeh'),
  squeezeV('Pinch', 'squeezev'),
  fadeGrays('Gray fade', 'fadegrays');

  const TransitionType(this.label, this.xfade);

  final String label;
  final String xfade;
}

const audioBitratesKbps = [96, 128, 192, 256, 320];
const frameRates = [24, 30, 60];

/// Video file extensions accepted on import.
const importVideoExtensions = ['mp4', 'mov', 'm4v', '3gp', 'mkv', 'webm'];

/// Photo file extensions accepted on import.
const importImageExtensions = [
  'jpg',
  'jpeg',
  'png',
  'webp',
  'heic',
  'heif',
  'gif',
  'bmp',
];

/// Audio file extensions accepted on import.
const importAudioExtensions = [
  'mp3',
  'aac',
  'm4a',
  'wav',
  'flac',
  'ogg',
  'opus',
  'aiff',
  'aif',
];

/// Audio formats every target platform's players decode natively; other
/// formats are converted to AAC (.m4a) on import.
const nativeAudioExtensions = ['mp3', 'aac', 'm4a', 'wav'];
