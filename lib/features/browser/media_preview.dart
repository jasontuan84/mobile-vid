import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../core/theme/brand.dart';
import '../../l10n/generated/app_localizations.dart';
import '../editor/widgets/format.dart';

/// A photo, zoomable with two fingers.
class ImagePreview extends StatelessWidget {
  const ImagePreview({super.key, required this.path});

  final String path;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.black,
    child: InteractiveViewer(
      maxScale: 5,
      child: Center(
        child: Image.file(
          File(path),
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const _Unavailable(),
        ),
      ),
    ),
  );
}

/// A video that plays on tap, with a scrubber and times under it.
class VideoPreview extends StatefulWidget {
  const VideoPreview({super.key, required this.controller});

  /// Owned by the caller, which also pauses it before other work.
  final VideoPlayerController controller;

  @override
  State<VideoPreview> createState() => _VideoPreviewState();
}

class _VideoPreviewState extends State<VideoPreview> {
  VideoPlayerController get _video => widget.controller;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _video.addListener(_changed);
    if (!_video.value.isInitialized) {
      // No autoplay: the play badge waits for a tap.
      _video.initialize().then(
        (_) {},
        onError: (Object e) {
          if (mounted) setState(() => _error = e);
        },
      );
    }
  }

  @override
  void dispose() {
    _video.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _toggle() {
    final v = _video.value;
    if (v.isPlaying) {
      _video.pause();
    } else {
      if (v.position >= v.duration) _video.seekTo(Duration.zero);
      _video.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _video.value;
    if (_error != null || v.hasError) return const _Unavailable();
    final durationUs = v.duration.inMicroseconds;
    final positionUs = v.position.inMicroseconds.clamp(0, durationUs);
    return ColoredBox(
      color: Colors.black,
      child: Column(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: v.isInitialized ? _toggle : null,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (v.isInitialized)
                    AspectRatio(
                      aspectRatio: v.aspectRatio,
                      child: VideoPlayer(_video),
                    )
                  else
                    const CircularProgressIndicator(),
                  AnimatedOpacity(
                    opacity: v.isInitialized && !v.isPlaying ? 1 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: const _PlayBadge(),
                  ),
                ],
              ),
            ),
          ),
          _Scrubber(
            positionUs: positionUs,
            durationUs: durationUs,
            onSeek: v.isInitialized
                ? (us) => _video.seekTo(Duration(microseconds: us))
                : null,
          ),
        ],
      ),
    );
  }
}

/// A sound with its waveform: tap or drag the wave to seek, the played part
/// lights up.
class AudioPreview extends StatefulWidget {
  const AudioPreview({
    super.key,
    required this.player,
    required this.path,
    required this.peaks,
  });

  /// Owned by the caller, which also pauses it before other work.
  final AudioPlayer player;
  final String path;

  /// Peak levels, [peaksPerSecond] a second; null while being read.
  final Float32List? peaks;

  @override
  State<AudioPreview> createState() => _AudioPreviewState();
}

class _AudioPreviewState extends State<AudioPreview> {
  AudioPlayer get _player => widget.player;
  final _subs = <StreamSubscription<Object?>>[];
  var _positionUs = 0;
  var _durationUs = 0;
  var _playing = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _subs
      ..add(
        _player.onPositionChanged.listen(
          (p) => setState(() => _positionUs = p.inMicroseconds),
        ),
      )
      ..add(
        _player.onDurationChanged.listen(
          (d) => setState(() => _durationUs = d.inMicroseconds),
        ),
      )
      ..add(
        _player.onPlayerStateChanged.listen(
          (s) => setState(() => _playing = s == PlayerState.playing),
        ),
      )
      ..add(
        _player.onPlayerComplete.listen(
          (_) => setState(() => _positionUs = _durationUs),
        ),
      );
    _start();
  }

  Future<void> _start() async {
    try {
      await _player.setReleaseMode(ReleaseMode.stop);
      await _player.setSource(DeviceFileSource(widget.path));
      final d = await _player.getDuration();
      if (!mounted) return;
      // No autoplay: it starts on a tap of the play button.
      if (d != null) setState(() => _durationUs = d.inMicroseconds);
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _player.pause();
    } else {
      if (_durationUs > 0 && _positionUs >= _durationUs) {
        await _player.seek(Duration.zero);
      }
      await _player.resume();
    }
  }

  void _seekTo(double fraction) {
    if (_durationUs <= 0) return;
    final us = (fraction.clamp(0.0, 1.0) * _durationUs).round();
    setState(() => _positionUs = us);
    _player.seek(Duration(microseconds: us));
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return const _Unavailable();
    final progress = _durationUs <= 0
        ? 0.0
        : (_positionUs / _durationUs).clamp(0.0, 1.0);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            // A teal glow over the page, in either mode.
            Color.alphaBlend(
              Brand.teal.withValues(alpha: 0.22),
              Brand.of(context).background,
            ),
            Brand.of(context).tint,
            Brand.of(context).background,
          ],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 48, 20, 8),
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _seekTo(d.localPosition.dx / box.maxWidth),
                  onHorizontalDragUpdate: (d) =>
                      _seekTo(d.localPosition.dx / box.maxWidth),
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _WavePainter(
                      rest: Brand.of(context).text.withValues(alpha: 0.22),
                      peaks: widget.peaks,
                      progress: progress,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                _Time(_positionUs),
                const Spacer(),
                IconButton.filled(
                  iconSize: 32,
                  style: IconButton.styleFrom(
                    backgroundColor: Brand.teal,
                    foregroundColor: const Color(0xFF06231D),
                    fixedSize: const Size(56, 56),
                  ),
                  onPressed: _toggle,
                  icon: Icon(
                    _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                ),
                const Spacer(),
                _Time(_durationUs),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Bars of the sound's peaks, played part in teal. Each bar is the
/// loudest peak in its slice of the sound.
class _WavePainter extends CustomPainter {
  _WavePainter({
    required this.peaks,
    required this.progress,
    required this.rest,
  });

  final Float32List? peaks;
  final double progress;

  /// Bars not played yet.
  final Color rest;

  static const _bar = 3.0, _gap = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final count = (size.width / (_bar + _gap)).floor();
    if (count <= 0) return;
    final played = Paint()..color = Brand.teal;
    final rest = Paint()..color = this.rest;
    final mid = size.height / 2;
    final p = peaks;
    var loudest = 0.0;
    if (p != null) {
      for (final v in p) {
        if (v > loudest) loudest = v;
      }
    }
    for (var i = 0; i < count; i++) {
      double level;
      if (p == null || p.isEmpty || loudest == 0) {
        // Waiting for the peaks: a calm placeholder wave.
        level = 0.08 + 0.05 * math.sin(i * 0.5).abs();
      } else {
        final from = (i * p.length / count).floor();
        final to = math.max(from + 1, ((i + 1) * p.length / count).floor());
        var sum = 0.0;
        for (var j = from; j < to && j < p.length; j++) {
          sum += p[j];
        }
        // The slice's average against the loudest peak, squared: mastered
        // songs peak loud everywhere, and averages show their shape.
        final avg = sum / (to - from) / loudest;
        level = math.max(0.05, math.pow(avg, 1.6).toDouble());
      }
      final h = level * size.height * 0.9;
      final x = i * (_bar + _gap);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, mid - h / 2, _bar, h),
          const Radius.circular(1.5),
        ),
        (i + 0.5) / count <= progress ? played : rest,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.peaks != peaks || old.progress != progress || old.rest != rest;
}

class _Scrubber extends StatelessWidget {
  const _Scrubber({
    required this.positionUs,
    required this.durationUs,
    required this.onSeek,
  });

  final int positionUs;
  final int durationUs;
  final ValueChanged<int>? onSeek;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
    child: Row(
      children: [
        _Time(positionUs),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: SliderComponentShape.noOverlay,
            ),
            child: Slider(
              value: positionUs.toDouble(),
              max: math.max(1, durationUs).toDouble(),
              onChanged: onSeek == null ? null : (v) => onSeek!(v.round()),
            ),
          ),
        ),
        _Time(durationUs),
      ],
    ),
  );
}

class _Time extends StatelessWidget {
  const _Time(this.us);

  final int us;

  @override
  Widget build(BuildContext context) => Text(
    formatClock(us),
    style: TextStyle(
      fontSize: 12,
      color: Brand.of(context).textMuted,
      fontFeatures: [FontFeature.tabularFigures()],
    ),
  );
}

class _PlayBadge extends StatelessWidget {
  const _PlayBadge();

  @override
  Widget build(BuildContext context) => Container(
    width: 64,
    height: 64,
    decoration: const BoxDecoration(
      color: Colors.black54,
      shape: BoxShape.circle,
    ),
    child: const Icon(Icons.play_arrow_rounded, size: 40, color: Colors.white),
  );
}

class _Unavailable extends StatelessWidget {
  const _Unavailable();

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Brand.of(context).background,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.block, color: Brand.of(context).textMuted, size: 36),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.of(context).previewUnavailable,
            style: TextStyle(color: Brand.of(context).textMuted),
          ),
        ],
      ),
    ),
  );
}
